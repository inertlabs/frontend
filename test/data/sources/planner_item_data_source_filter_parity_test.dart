import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/id_or_entity.dart';
import 'package:heliumapp/data/models/planner/course_schedule_event_model.dart';
import 'package:heliumapp/data/models/planner/planner_item_base_model.dart';
import 'package:heliumapp/data/sources/planner_item_data_source.dart';
import 'package:heliumapp/domain/repositories/course_schedule_event_repository.dart';
import 'package:heliumapp/domain/repositories/event_repository.dart';
import 'package:heliumapp/domain/repositories/external_calendar_repository.dart';
import 'package:heliumapp/domain/repositories/homework_repository.dart';
import 'package:heliumapp/utils/planner_helper.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest_all.dart' as tz;

import '../../mocks/mock_models.dart';

class MockEventRepository extends Mock implements EventRepository {}

class MockHomeworkRepository extends Mock implements HomeworkRepository {}

class MockCourseScheduleRepository extends Mock implements CourseScheduleRepository {}

class MockExternalCalendarRepository extends Mock implements ExternalCalendarRepository {}

final _loadedFrom = DateTime(2024, 1, 1);
final _loadedTo = DateTime(2027, 12, 31);
const _asyncDebounce = Duration(milliseconds: 16);

void main() {
  late PlannerItemDataSource dataSource;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    tz.initializeTimeZones();
  });

  setUp(() async {
    PlannerItemDataSource.filterDebounceDuration = Duration.zero;

    final homeworkRepository = MockHomeworkRepository();
    final eventRepository = MockEventRepository();
    final courseScheduleRepository = MockCourseScheduleRepository();
    final externalCalendarRepository = MockExternalCalendarRepository();
    when(
      () => homeworkRepository.getHomeworks(
        from: any(named: 'from'),
        to: any(named: 'to'),
        shownOnCalendar: any(named: 'shownOnCalendar'),
      ),
    ).thenAnswer((_) async => []);
    when(
      () => eventRepository.getEvents(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => []);
    when(
      () => courseScheduleRepository.getCourseScheduleEvents(
        courses: any(named: 'courses'),
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => []);
    when(
      () => externalCalendarRepository.getExternalCalendarEvents(
        from: any(named: 'from'),
        to: any(named: 'to'),
        shownOnCalendar: any(named: 'shownOnCalendar'),
      ),
    ).thenAnswer((_) async => []);

    dataSource = PlannerItemDataSource(
      eventRepository: eventRepository,
      homeworkRepository: homeworkRepository,
      courseScheduleRepository: courseScheduleRepository,
      externalCalendarRepository: externalCalendarRepository,
      userSettings: MockModels.createUserSettings(timeZone: 'America/Los_Angeles'),
      todosItemsPerPage: 10,
    );
    await dataSource.handleLoadMore(_loadedFrom, _loadedTo);
    _addMixedItems(dataSource);
  });

  tearDown(() {
    PlannerItemDataSource.filterDebounceDuration = _asyncDebounce;
  });

  Future<List<PlannerItemBaseModel>> shownByBackgroundPass() async {
    PlannerItemDataSource.filterDebounceDuration = _asyncDebounce;
    dataSource.appointments!.clear();
    await dataSource.handleLoadMore(_loadedFrom, _loadedTo);
    return dataSource.appointments!.cast<PlannerItemBaseModel>().toList();
  }

  List<PlannerItemBaseModel> shownByMainThreadPass() => dataSource.appointments!.cast<PlannerItemBaseModel>().toList();

  const allEventsAndExternal = ['Study group', 'Lab meeting', 'Shift', 'Lab club'];
  const everything = [
    'Daily quiz',
    'Problem set 1',
    'Problem set 2',
    'Midterm',
    'Essay',
    'Study group',
    'Class 1',
    'Class 2',
    'Lab meeting',
    'Shift',
    'Lab club',
    'Lab report',
    'Reading set',
  ];
  List<String> everythingExcept(Set<String> hidden) => everything.where((title) => !hidden.contains(title)).toList();
  final incomplete = everythingExcept({'Problem set 2', 'Midterm'});

  final scenarios = <String, (void Function(PlannerItemDataSource), List<String>)>{
    'no filters': ((_) {}, everything),
    'one class': (
      (source) => source.setSelectedCourses({1: true, 2: false}),
      everythingExcept({'Daily quiz', 'Essay', 'Class 2', 'Reading set'}),
    ),
    'one category': (
      (source) => source.setFilterCategories(['Exams']),
      everythingExcept({'Daily quiz', 'Problem set 1', 'Problem set 2', 'Essay', 'Reading set'}),
    ),
    'complete': (
      (source) => source.setFilterStatuses({PlannerFilterStatus.complete.value}),
      everythingExcept({'Daily quiz', 'Problem set 1', 'Essay', 'Lab report', 'Reading set'}),
    ),
    'incomplete': ((source) => source.setFilterStatuses({PlannerFilterStatus.incomplete.value}), incomplete),
    'overdue': (
      (source) => source.setFilterStatuses({PlannerFilterStatus.overdue.value}),
      everythingExcept({'Problem set 2', 'Midterm', 'Lab report', 'Reading set'}),
    ),
    'graded or ungraded': (
      (source) => source.setFilterStatuses({PlannerFilterStatus.graded.value, PlannerFilterStatus.ungraded.value}),
      everything,
    ),
    'graded': (
      (source) => source.setFilterStatuses({PlannerFilterStatus.graded.value}),
      everythingExcept({'Daily quiz', 'Problem set 1', 'Problem set 2', 'Essay', 'Lab report', 'Reading set'}),
    ),
    'search': ((source) => source.setSearchQuery('lab'), ['Lab meeting', 'Lab club', 'Lab report']),
    'assignments and class schedules': (
      (source) => source.setFilterTypes([PlannerFilterType.assignments.value, PlannerFilterType.classSchedules.value]),
      everythingExcept(allEventsAndExternal.toSet()),
    ),
    'events and external calendars': (
      (source) => source.setFilterTypes([PlannerFilterType.events.value, PlannerFilterType.externalCalendars.value]),
      allEventsAndExternal,
    ),
    'one external calendar': ((source) => source.setSelectedExternalCalendarIds({2}), everythingExcept({'Shift'})),
    'completion toggled under a status filter': (
      (source) {
        source.setFilterStatuses({PlannerFilterStatus.incomplete.value});
        source.setCompletedOverride(1, true);
      },
      incomplete,
    ),
    'an embedded category missing from the category list': (
      (source) {
        source.addPlannerItem(
          MockModels.createHomework(
            id: 8,
            title: 'Field notes',
            courseId: 1,
            categoryId: 9,
            start: DateTime.now().toUtc().add(const Duration(hours: 30)),
            end: DateTime.now().toUtc().add(const Duration(hours: 31)),
          ).copyWith(
            category: IdOrEntity(id: 9, entity: MockModels.createCategory(id: 9, title: 'Labs', course: 1)),
          ),
        );
        source.setFilterCategories(['Labs']);
      },
      ['Study group', 'Class 1', 'Class 2', 'Lab meeting', 'Shift', 'Lab club', 'Field notes'],
    ),
    'a calendar filter with an event whose calendar id is not a number': (
      (source) {
        source.addPlannerItem(
          MockModels.createExternalCalendarEvent(
            id: 3,
            title: 'Unknown calendar',
            ownerId: 'abc',
            start: DateTime.now().toUtc().add(const Duration(hours: 9)),
            end: DateTime.now().toUtc().add(const Duration(hours: 10)),
          ),
        );
        source.setSelectedExternalCalendarIds({1, 2});
      },
      everything,
    ),
    'an assignment dragged to a later time': (
      (source) {
        final dragTo = DateTime.now().toUtc().add(const Duration(hours: 30));
        source.setTimeOverride(
          source.allHomeworks.firstWhere((homework) => homework.id == 1),
          dragTo.toIso8601String(),
          dragTo.add(const Duration(hours: 1)).toIso8601String(),
        );
      },
      [
        ...everythingExcept({'Problem set 1', 'Reading set'}),
        'Problem set 1',
        'Reading set',
      ],
    ),
    'class, category, status and search together': (
      (source) {
        source.setSelectedCourses({1: true});
        source.setFilterCategories(['Homework']);
        source.setFilterStatuses({PlannerFilterStatus.incomplete.value});
        source.setSearchQuery('set');
      },
      ['Problem set 1'],
    ),
  };

  final passes = <String, Future<List<PlannerItemBaseModel>> Function()>{
    'main_thread': () async => shownByMainThreadPass(),
    'background': shownByBackgroundPass,
  };

  for (final MapEntry(key: passName, value: shownByPass) in passes.entries) {
    group('$passName filter pass', () {
      for (final MapEntry(key: name, value: (applyFilters, expectedTitles)) in scenarios.entries) {
        test('test_${name.replaceAll(' ', '_').replaceAll(',', '')}_shows_the_expected_items_in_order', () async {
          // GIVEN
          applyFilters(dataSource);

          // WHEN
          final shown = await shownByPass();

          // THEN
          expect(shown.map((item) => item.title), orderedEquals(expectedTitles));
        });
      }
    });
  }
}

void _addMixedItems(PlannerItemDataSource dataSource) {
  final now = DateTime.now().toUtc();
  DateTime hoursFromNow(int hours) => now.add(Duration(hours: hours));

  dataSource.courses = [
    MockModels.createCourse(id: 1, title: 'Biology'),
    MockModels.createCourse(id: 2, title: 'History'),
  ];
  dataSource.categoriesMap = {
    1: MockModels.createCategory(id: 1, title: 'Homework', course: 1),
    2: MockModels.createCategory(id: 2, title: 'Exams', course: 1),
    3: MockModels.createCategory(id: 3, title: 'Homework', course: 2),
  };

  final homeworks = [
    MockModels.createHomework(
      id: 1,
      title: 'Problem set 1',
      courseId: 1,
      categoryId: 1,
      start: hoursFromNow(-50),
      end: hoursFromNow(-49),
    ),
    MockModels.createHomework(
      id: 2,
      title: 'Problem set 2',
      courseId: 1,
      categoryId: 1,
      completed: true,
      start: hoursFromNow(-30),
      end: hoursFromNow(-29),
    ),
    MockModels.createHomework(
      id: 3,
      title: 'Midterm',
      courseId: 1,
      categoryId: 2,
      currentGrade: '88/100',
      completed: true,
      start: hoursFromNow(-20),
      end: hoursFromNow(-19),
    ),
    MockModels.createHomework(
      id: 4,
      title: 'Lab report',
      courseId: 1,
      categoryId: 2,
      start: hoursFromNow(20),
      end: hoursFromNow(21),
    ),
    MockModels.createHomework(
      id: 5,
      title: 'Essay',
      courseId: 2,
      categoryId: 3,
      start: hoursFromNow(-10),
      end: hoursFromNow(-9),
    ),
    MockModels.createHomework(
      id: 6,
      title: 'Reading set',
      courseId: 2,
      categoryId: 3,
      start: hoursFromNow(40),
      end: hoursFromNow(41),
    ),
    MockModels.createHomework(
      id: 7,
      title: 'Daily quiz',
      courseId: 2,
      categoryId: 3,
      start: hoursFromNow(-74),
      end: hoursFromNow(-73),
      recurrenceRule: 'FREQ=DAILY;COUNT=5',
    ),
  ];
  for (final homework in homeworks) {
    dataSource.addPlannerItem(homework);
  }

  dataSource.addPlannerItem(
    MockModels.createEvent(id: 1, title: 'Lab meeting', start: hoursFromNow(5), end: hoursFromNow(6)),
  );
  dataSource.addPlannerItem(
    MockModels.createEvent(id: 2, title: 'Study group', start: hoursFromNow(-5), end: hoursFromNow(-4)),
  );

  for (final (id, courseId, hours) in [(1, '1', 2), (2, '2', 3)]) {
    dataSource.addPlannerItem(
      CourseScheduleEventModel(
        id: id,
        title: 'Class $courseId',
        allDay: false,
        showEndTime: true,
        start: hoursFromNow(hours),
        end: hoursFromNow(hours + 1),
        priority: 50,
        url: null,
        comments: '',
        attachments: [],
        reminders: [],
        ownerId: courseId,
        color: const Color(0xFFFF5722),
        exceptionDates: const [],
      ),
    );
  }

  dataSource.addPlannerItem(
    MockModels.createExternalCalendarEvent(
      id: 1,
      title: 'Shift',
      ownerId: '1',
      start: hoursFromNow(8),
      end: hoursFromNow(9),
    ),
  );
  dataSource.addPlannerItem(
    MockModels.createExternalCalendarEvent(
      id: 2,
      title: 'Lab club',
      ownerId: '2',
      start: hoursFromNow(11),
      end: hoursFromNow(12),
    ),
  );
}
