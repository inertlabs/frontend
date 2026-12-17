import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heliumapp/config/app_router.dart';
import 'package:heliumapp/config/locale_notifier.dart';
import 'package:heliumapp/config/pref_service.dart';
import 'package:heliumapp/core/analytics_service.dart';
import 'package:heliumapp/core/dio_client.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/core/log_service.dart';
import 'package:heliumapp/core/sentry_service.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/data/models/planner/category_model.dart';
import 'package:heliumapp/data/models/planner/course_group_model.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/data/models/planner/request/homework_request_model.dart';
import 'package:heliumapp/data/repositories/category_repository_impl.dart';
import 'package:heliumapp/data/repositories/course_repository_impl.dart';
import 'package:heliumapp/data/repositories/homework_repository_impl.dart';
import 'package:heliumapp/data/sources/category_remote_data_source.dart';
import 'package:heliumapp/data/sources/course_remote_data_source.dart';
import 'package:heliumapp/data/sources/homework_remote_data_source.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/color_helpers.dart';
import 'package:heliumapp/utils/date_time_helpers.dart';
import 'package:heliumapp/utils/planner_helper.dart';
import 'package:home_widget/home_widget.dart';
import 'package:logging/logging.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/standalone.dart' as tz;

final _log = Logger('core.agenda_widget');

/// Keeps the home and lock screen Agenda widget's snapshot current. The widget only draws what the app writes here;
/// it never calls the API itself.
class AgendaWidgetService {
  static const appGroupId = 'group.com.heliumedu.heliumapp';
  static const urlScheme = 'heliumwidget';
  static const snapshotKey = 'agenda_snapshot';
  static const snapshotVersion = 1;
  static const completeHost = 'complete';
  static const completeKeyParameter = 'key';
  static const _changedKey = 'agenda_widget_changed';
  static const _completionPendingSinceKey = 'completionPendingSince';
  static const _completionPendingFor = Duration(minutes: 5);
  static const _widgetSaveWaitLimit = Duration(seconds: 5);
  static const _widgetSaveCheckInterval = Duration(milliseconds: 250);
  static const iosName = 'HeliumAgendaWidget';
  static const _androidName = 'com.heliumedu.heliumapp.widget.AgendaWidgetReceiver';
  static const _refreshDelay = Duration(seconds: 2);
  static const _windowDays = 7;
  static const maxShownOverdue = 3;
  static const _maxAfterToday = 20;
  static const _nativeChannel = MethodChannel(AppConstants.nativeChannelName);

  Timer? _refreshTimer;
  bool _pendingRefreshFromServer = false;

  static final AgendaWidgetService _instance = AgendaWidgetService._internal();

  factory AgendaWidgetService() => _instance;

  AgendaWidgetService._internal();

  static bool get _isSupported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  Future<void> init() async {
    if (!_isSupported) return;

    await HomeWidget.setAppGroupId(appGroupId);
    final supportsInteractivity =
        Platform.isAndroid || await _nativeChannel.invokeMethod<bool>('supportsWidgetInteractivity') == true;
    if (supportsInteractivity) {
      await HomeWidget.registerInteractivityCallback(agendaWidgetInteraction);
    }
    await HomeWidget.saveWidgetData<bool>(_changedKey, false);
    DioClient().cacheService.addQuickResumeListener(_onResume);
    AppLifecycleListener(onHide: _refreshNowIfPending);
  }

  /// Refreshes the widget shortly; [fromServer] skips the app's cache, so changes made on another device show.
  void scheduleRefresh({bool fromServer = false}) {
    if (!_isSupported) return;

    _pendingRefreshFromServer = _pendingRefreshFromServer || fromServer;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(_refreshDelay, _runPendingRefresh);
  }

  Future<void> refresh({bool fromServer = false}) async {
    if (!_isSupported) return;

    final dioClient = DioClient();
    try {
      if (!await dioClient.isAuthenticated()) return;
      final changedBeforeFetch = await HomeWidget.getWidgetData<bool>(_changedKey) == true;
      fromServer = fromServer || changedBeforeFetch;

      final settings = await dioClient.getSettings(forceRefresh: fromServer);
      if (settings == null || settings.setupState != SetupState.complete) return;

      final now = DateTime.now();
      final today = HeliumDateTime.midnightIn(now, settings.timeZone);
      final courseRepository = CourseRepositoryImpl(remoteDataSource: CourseRemoteDataSourceImpl(dioClient: dioClient));
      final from = _overdueFrom(
        await courseRepository.getCourseGroups(shownOnCalendar: true, forceRefresh: fromServer),
        HeliumDateTime.addDays(today, -_windowDays),
        settings.timeZone,
      );
      final to = HeliumDateTime.addDays(today, _windowDays + 1);

      final results = await Future.wait([
        HomeworkRepositoryImpl(
          remoteDataSource: HomeworkRemoteDataSourceImpl(dioClient: dioClient),
        ).getHomeworks(from: from, to: to, shownOnCalendar: true, forceRefresh: fromServer),
        courseRepository.getCourses(shownOnCalendar: true, forceRefresh: fromServer),
        if (settings.colorByCategory)
          CategoryRepositoryImpl(
            remoteDataSource: CategoryRemoteDataSourceImpl(dioClient: dioClient),
          ).getCategories(shownOnCalendar: true, forceRefresh: fromServer),
      ]);

      final snapshot = buildSnapshot(
        homeworks: results[0] as List<HomeworkModel>,
        courses: results[1] as List<CourseModel>,
        categories: settings.colorByCategory ? results[2] as List<CategoryModel> : const [],
        settings: settings,
        now: now,
        overdueFrom: from,
      );
      if (!await dioClient.isAuthenticated()) return;
      keepPendingCompletions(snapshot, await _storedSnapshot(), DateTime.now());
      await _writeSnapshot(snapshot);
      if (!changedBeforeFetch && await HomeWidget.getWidgetData<bool>(_changedKey) == true) {
        scheduleRefresh(fromServer: true);
      }
      if ((await HomeWidget.getInstalledWidgets()).isNotEmpty) {
        unawaited(AnalyticsService().setUserProperty(name: 'uses_agenda_widget', value: 'true'));
      }
    } on HeliumException catch (e, s) {
      _log.warning('Agenda widget refresh failed', e, s);
    }
  }

  /// Signs the widget out.
  Future<void> clear() async {
    if (!_isSupported) return;

    _refreshTimer?.cancel();
    await _writeSnapshot({
      'version': snapshotVersion,
      'signedIn': false,
      'language': LocaleNotifier().displayedLanguage,
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'timeZone': 'UTC',
      'olderOverdueCount': 0,
      'days': const {},
      'items': const [],
    });
  }

  @visibleForTesting
  static Map<String, dynamic> buildSnapshot({
    required List<HomeworkModel> homeworks,
    required List<CourseModel> courses,
    required List<CategoryModel> categories,
    required UserSettingsModel settings,
    required DateTime now,
    required DateTime overdueFrom,
  }) {
    final timeZone = settings.timeZone;
    final agenda = PlannerHelper.agendaItems(
      homeworks: homeworks,
      timeZone: timeZone,
      now: now,
      overdueFrom: overdueFrom,
      daysAhead: _windowDays,
    );
    final today = HeliumDateTime.midnightIn(now, timeZone);
    final tomorrow = HeliumDateTime.addDays(today, 1);
    final overdue = <HomeworkModel>[];
    final dueToday = <HomeworkModel>[];
    final afterToday = <HomeworkModel>[];
    for (final item in agenda) {
      if (PlannerHelper.isOverdueByDay(completed: item.completed, start: item.start, today: today)) {
        overdue.add(item);
      } else if (item.start.isBefore(tomorrow)) {
        dueToday.add(item);
      } else {
        afterToday.add(item);
      }
    }
    final items = [...overdue, ...dueToday, ...afterToday.take(_maxAfterToday)];
    final coursesById = {for (final course in courses) course.id: course};
    final categoriesById = {for (final category in categories) category.id: category};

    return {
      'version': snapshotVersion,
      'signedIn': true,
      'language': LocaleNotifier().displayedLanguage,
      'generatedAt': now.toUtc().toIso8601String(),
      'timeZone': timeZone.name,
      'olderOverdueCount': 0,
      'days': _days(today, overdue.isEmpty ? today : HeliumDateTime.midnightIn(overdue.first.start, timeZone)),
      'items': [for (final item in items) _itemJson(item, coursesById, categoriesById, settings)],
    };
  }

  /// Waits, for a bounded time, while a check-off from the widget is still saving: [homeworkId]'s when given, otherwise
  /// any.
  Future<void> waitForWidgetSaves({int? homeworkId}) async {
    if (!_isSupported) return;

    final waitUntil = DateTime.now().add(_widgetSaveWaitLimit);
    while (DateTime.now().isBefore(waitUntil) &&
        hasPendingCompletion(await _storedSnapshot(), DateTime.now(), homeworkId: homeworkId)) {
      await Future<void>.delayed(_widgetSaveCheckInterval);
    }
  }

  /// Whether [stored] has a check-off the widget is still saving, for [homeworkId] when given.
  @visibleForTesting
  static bool hasPendingCompletion(Map<String, dynamic>? stored, DateTime now, {int? homeworkId}) =>
      _pendingCompletions(stored, now).any((item) => homeworkId == null || item['id'] == homeworkId);

  /// Whether [item] was checked off on the widget recently enough that its save still counts as pending. A tap
  /// whose save didn't start by then (the app was suspended) is stale.
  @visibleForTesting
  static bool isAwaitingSave(Map<String, dynamic> item, DateTime now) =>
      (item[_completionPendingSinceKey] as int? ?? 0) > now.subtract(_completionPendingFor).millisecondsSinceEpoch;

  /// Ends the pending check-off on [item] stamped [tapPendingSince], setting [completed] when given. A newer tap
  /// restamps the row, so a save finishing after it leaves the row to that tap. Returns whether it settled.
  @visibleForTesting
  static bool settleItem(Map<String, dynamic> item, {required int? tapPendingSince, bool? completed}) {
    if (item[_completionPendingSinceKey] != tapPendingSince) return false;
    item.remove(_completionPendingSinceKey);
    if (completed != null) item['completed'] = completed;
    return true;
  }

  /// Carries each check-off the widget is still saving from [stored] into [snapshot], so a refresh fetched before the
  /// save landed doesn't undo it, as the Planner keeps a pending checkbox over fetched data. A check-off whose save
  /// never settled stops counting after [_completionPendingFor].
  @visibleForTesting
  static void keepPendingCompletions(Map<String, dynamic> snapshot, Map<String, dynamic>? stored, DateTime now) {
    final pending = {for (final item in _pendingCompletions(stored, now)) item['key']: item};
    for (final item in (snapshot['items'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      final pendingItem = pending[item['key']];
      if (pendingItem == null) continue;
      item['completed'] = pendingItem['completed'];
      item[_completionPendingSinceKey] = pendingItem[_completionPendingSinceKey];
    }
  }

  static Iterable<Map<String, dynamic>> _pendingCompletions(Map<String, dynamic>? stored, DateTime now) {
    if (stored == null) return const [];

    return (stored['items'] as List<dynamic>).cast<Map<String, dynamic>>().where((item) => isAwaitingSave(item, now));
  }

  /// The start of the Todos window (the user's visible terms), or [overdueFrom] when that is earlier or there are
  /// none.
  static DateTime _overdueFrom(List<CourseGroupModel> courseGroups, DateTime overdueFrom, tz.Location timeZone) {
    final window = PlannerHelper.courseGroupDateWindow(courseGroups);
    if (window == null) return overdueFrom;
    final (windowFrom, _) = HeliumDateTime.dayRangeIn(window.from, window.to, timeZone);
    return windowFrom.isBefore(overdueFrom) ? windowFrom : overdueFrom;
  }

  /// Each day's names, formatted the way the app formats them, for the widgets to label by day without formatting
  /// dates themselves: from [oldestDay] (the oldest overdue day) through two weeks out, so a stale snapshot still
  /// names today.
  static Map<String, Map<String, String>> _days(DateTime today, DateTime oldestDay) => {
    for (
      var day = oldestDay;
      !day.isAfter(HeliumDateTime.addDays(today, _windowDays * 2));
      day = HeliumDateTime.addDays(day, 1)
    )
      HeliumDateTime.formatDateForApi(day): {
        'weekday': HeliumDateTime.formatDayName(day),
        'date': HeliumDateTime.formatDateForTodos(day),
      },
  };

  static Map<String, dynamic> _itemJson(
    HomeworkModel item,
    Map<int, CourseModel> coursesById,
    Map<int, CategoryModel> categoriesById,
    UserSettingsModel settings,
  ) {
    final localStart = tz.TZDateTime.from(item.start, settings.timeZone);
    final repeating = PlannerHelper.isRepeatingItem(item);
    final course = coursesById[item.course.id];

    return {
      'key': repeating ? 'homework:${item.id}:${item.start.toUtc().toIso8601String()}' : 'homework:${item.id}',
      'id': item.id,
      'courseGroupId': item.courseGroup,
      'courseId': item.course.id,
      'title': item.title,
      'start': item.start.toUtc().toIso8601String(),
      'end': item.end.toUtc().toIso8601String(),
      'allDay': item.allDay,
      'day': HeliumDateTime.formatDateForApi(localStart),
      'timeLabel': item.allDay
          ? LocaleNotifier().localizations.agendaWidgetAllDay
          : HeliumDateTime.formatTime(localStart),
      'className': course?.title,
      'color': HeliumColors.colorToHex(
        PlannerHelper.itemColor(item, settings, course: course, category: categoriesById[item.category.id]),
      ),
      'completed': item.completed,
      'repeating': repeating,
      'url': _itemUrl(item.id, occurrenceStart: repeating ? item.start : null),
    };
  }

  static String _itemUrl(int homeworkId, {DateTime? occurrenceStart}) =>
      '$urlScheme://open${reminderEntityRoute(homeworkId: homeworkId, occurrenceStart: occurrenceStart)!}';

  void _refreshNowIfPending() {
    if (_refreshTimer?.isActive != true) return;
    _refreshTimer!.cancel();
    _runPendingRefresh();
  }

  void _runPendingRefresh() {
    final fromServer = _pendingRefreshFromServer;
    _pendingRefreshFromServer = false;
    unawaited(refresh(fromServer: fromServer));
  }

  Future<void> _onResume() async {
    scheduleRefresh(fromServer: true);
    await waitForWidgetSaves();
    if (await HomeWidget.getWidgetData<bool>(_changedKey) != true) return;

    await HomeWidget.saveWidgetData<bool>(_changedKey, false);
    await DioClient().cacheService.reloadAfterExternalChange();
  }
}

final _widgetTaps = <String, int>{};
final _completingOccurrences = <String>{};

/// Saves a widget checkbox tap from a background engine, the way the Planner's own checkbox does: the widget has
/// already drawn and stored the new state, so rapid taps on one assignment settle into a single save of the latest
/// state, and a failed save puts the box back unless a newer tap followed. A tap that reaches the app only after its
/// check-off went stale is dropped, and the row takes the server's state, or for a repeating occurrence goes back
/// unchecked. Completing a repeating occurrence makes it its own assignment, which the row then stands for.
@pragma('vm:entry-point')
Future<void> agendaWidgetInteraction(Uri? uri) async {
  if (uri == null || uri.host != AgendaWidgetService.completeHost) return;

  final key = uri.queryParameters[AgendaWidgetService.completeKeyParameter];
  if (key == null) return;

  WidgetsFlutterBinding.ensureInitialized();
  LogService().init();
  await SentryService().runInBackground(() => _completeFromWidget(key));
}

Future<void> _completeFromWidget(String key) async {
  tz_data.initializeTimeZones();
  await HomeWidget.setAppGroupId(AgendaWidgetService.appGroupId);
  await PrefService().init();
  if (!await DioClient().isAuthenticated()) return;

  final tap = _widgetTaps.update(key, (taps) => taps + 1, ifAbsent: () => 1);
  await Future<void>.delayed(AppConstants.completionToggleDebounce);
  if (_widgetTaps[key] != tap) return;

  final latest = await _storedItem(key);
  if (latest == null) return;
  final pendingSince = latest[AgendaWidgetService._completionPendingSinceKey] as int?;
  if (!AgendaWidgetService.isAwaitingSave(latest, DateTime.now())) {
    if (_widgetTaps[key] == tap) _widgetTaps.remove(key);
    if (pendingSince != null) await _settleStaleItem(key, latest, pendingSince);
    return;
  }
  final latestCompleted = latest['completed'] as bool;
  final repeating = latest['repeating'] == true;
  if (repeating && (!latestCompleted || !_completingOccurrences.add(key))) {
    _widgetTaps.remove(key);
    return;
  }
  try {
    final saved = await _saveCompletion(latest, latestCompleted);
    if (repeating) {
      await _settleOccurrence(key, saved);
    } else {
      await _settleStoredItem(key, tapPendingSince: pendingSince);
    }
  } on HeliumException catch (e, s) {
    _log.warning('Widget completion of homework ${latest['id']} failed', e, s);
    await _settleStoredItem(key, tapPendingSince: pendingSince, completed: !latestCompleted);
  } finally {
    if (repeating) _completingOccurrences.remove(key);
    if (_widgetTaps[key] == tap) _widgetTaps.remove(key);
  }
}

Future<HomeworkModel> _saveCompletion(Map<String, dynamic> item, bool completed) async {
  final occurrenceStart = item['repeating'] == true ? DateTime.parse(item['start'] as String) : null;
  final repository = HomeworkRepositoryImpl(remoteDataSource: HomeworkRemoteDataSourceImpl(dioClient: DioClient()));
  final saved = await repository.updateHomework(
    groupId: item['courseGroupId'] as int,
    courseId: item['courseId'] as int,
    homeworkId: item['id'] as int,
    request: HomeworkRequestModel(completed: completed),
    occurrenceStart: occurrenceStart,
    onlyThisOccurrence: occurrenceStart != null,
  );
  await HomeWidget.saveWidgetData<bool>(AgendaWidgetService._changedKey, true);
  _log.info('Homework ${item['id']} completion set to $completed from the widget');
  return saved;
}

Future<void> _settleStoredItem(String key, {required int? tapPendingSince, bool? completed}) async {
  final snapshot = await _storedSnapshot();
  final item = snapshot == null ? null : _snapshotItem(snapshot, key);
  if (item == null) return;
  if (!AgendaWidgetService.settleItem(item, tapPendingSince: tapPendingSince, completed: completed)) return;
  await _writeSnapshot(snapshot!);
}

Future<void> _settleOccurrence(String key, HomeworkModel occurrenceCompletion) async {
  final snapshot = await _storedSnapshot();
  final item = snapshot == null ? null : _snapshotItem(snapshot, key);
  if (item == null) return;
  item.remove(AgendaWidgetService._completionPendingSinceKey);
  replaceOccurrenceInSnapshot(snapshot!, key, occurrenceCompletion);
  await _writeSnapshot(snapshot);
}

Future<void> _settleStaleItem(String key, Map<String, dynamic> item, int pendingSince) async {
  _log.info('Dropped a stale widget tap on homework ${item['id']}');
  final bool completed;
  if (item['repeating'] == true) {
    completed = false;
  } else {
    try {
      final repository = HomeworkRepositoryImpl(remoteDataSource: HomeworkRemoteDataSourceImpl(dioClient: DioClient()));
      completed = (await repository.getHomework(id: item['id'] as int, forceRefresh: true)).completed;
    } on HeliumException catch (e, s) {
      _log.warning('Fetching homework ${item['id']} after a stale widget tap failed', e, s);
      return;
    }
  }
  await _settleStoredItem(key, tapPendingSince: pendingSince, completed: completed);
}

/// Points the row for the occurrence at [key] in [snapshot] to [homework], the assignment completing it split off.
@visibleForTesting
void replaceOccurrenceInSnapshot(Map<String, dynamic> snapshot, String key, HomeworkModel homework) {
  _snapshotItem(snapshot, key)?.addAll({
    'key': 'homework:${homework.id}',
    'id': homework.id,
    'completed': homework.completed,
    'repeating': false,
    'url': AgendaWidgetService._itemUrl(homework.id),
  });
}

Future<Map<String, dynamic>?> _storedSnapshot() async {
  final snapshotJson = await HomeWidget.getWidgetData<String>(AgendaWidgetService.snapshotKey);
  return snapshotJson == null ? null : jsonDecode(snapshotJson) as Map<String, dynamic>;
}

Future<Map<String, dynamic>?> _storedItem(String key) async {
  final snapshot = await _storedSnapshot();
  return snapshot == null ? null : _snapshotItem(snapshot, key);
}

Map<String, dynamic>? _snapshotItem(Map<String, dynamic> snapshot, String key) {
  for (final item in (snapshot['items'] as List<dynamic>).cast<Map<String, dynamic>>()) {
    if (item['key'] == key) return item;
  }
  return null;
}

Future<void> _writeSnapshot(Map<String, dynamic> snapshot) async {
  await HomeWidget.saveWidgetData<String>(AgendaWidgetService.snapshotKey, jsonEncode(snapshot));
  await HomeWidget.updateWidget(
    iOSName: AgendaWidgetService.iosName,
    qualifiedAndroidName: AgendaWidgetService._androidName,
  );
}
