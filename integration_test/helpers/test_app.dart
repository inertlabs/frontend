import 'dart:convert';
import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heliumapp/config/app_providers.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_router.dart';
import 'package:heliumapp/config/pref_service.dart';
import 'package:heliumapp/core/dio_client.dart';
import 'package:heliumapp/core/log_formatter.dart';
import 'package:heliumapp/core/log_service.dart';
import 'package:heliumapp/core/whats_new_service.dart';
import 'package:heliumapp/helium_app.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:web/web.dart' as web;

import 'test_config.dart';

final _log = Logger('test_app_helper');

bool _initialized = false;
bool _loggingInitialized = false;
String _currentTestDisplayName = '';
bool _currentTestSkipped = false;
String? _currentTestSkipReason;

// Suite tracking
String _currentSuiteName = '';
bool _currentSuiteRanTest = false;

/// Log level for integration tests.
/// - info: Only test names and pass/fail results (default)
/// - fine: For debugging tests - prints/logs from test files will be present
/// - finer: For debugging the app - app-level logger logs are let through
enum TestLogLevel { info, fine, finer }

/// Current log level for integration tests.
TestLogLevel _testLogLevel = TestLogLevel.info;

/// Port for the real-time logging server (must match driver).
const _logServerPort = 4445;

/// Get the current test log level.
TestLogLevel get testLogLevel => _testLogLevel;

/// Requests a screenshot from the driver process.
/// The driver uses FlutterDriver.screenshot() (ChromeDriver-level capture),
/// which avoids browser canvas security restrictions entirely.
Future<void> takeScreenshot(String name) async {
  await _sendLog(<String, dynamic>{'type': 'screenshot', 'name': name});
}

/// Presses [keys] on the browser's keyboard one at a time, so the app receives them as a student's typing rather than
/// a set value.
Future<void> pressKeys(WidgetTester tester, String keys) =>
    _sendBrowserInput(tester, <String, dynamic>{'type': 'keys', 'keys': keys});

/// Holds [keys] down together, then releases them (a shortcut such as select-all), as real browser key presses.
Future<void> pressChord(WidgetTester tester, List<String> keys) =>
    _sendBrowserInput(tester, <String, dynamic>{'type': 'chord', 'keys': keys});

const _backspaceKey = '\uE003';

String get _selectAllModifierKey => switch (defaultTargetPlatform) {
  TargetPlatform.macOS || TargetPlatform.iOS => '\uE03D',
  _ => '\uE009',
};

Future<void> _sendBrowserInput(WidgetTester tester, Map<String, dynamic> input) async {
  final response = await http.post(
    Uri.parse('http://localhost:$_logServerPort/log'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode(input),
  );
  expect(response.statusCode, 200, reason: 'The driver should send ${input['type']} input to the browser');
  await tester.pumpAndSettle();
}

/// Send a log message to the driver's log server for real-time output.
Future<void> _sendLog(Map<String, dynamic> data) async {
  try {
    final response = await http.post(
      Uri.parse('http://localhost:$_logServerPort/log'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    );
    if (response.statusCode != 200) {
      // ignore: avoid_print
      print('Warning: Log server returned ${response.statusCode}');
    }
  } catch (e) {
    // ignore: avoid_print
    print('Warning: Could not reach log server: $e');
  }
}

SemanticsNode? _shownSemanticsOf(Element element) {
  if (element is! RenderObjectElement) return null;
  final node = element.renderObject.debugSemantics;
  return node != null && node.attached ? node : null;
}

/// Start a test suite. Call this in setUpAll().
Future<void> startSuite(String name) async {
  // End previous suite if any
  if (_currentSuiteName.isNotEmpty) {
    await endSuite();
  }
  _currentSuiteName = name;
  _currentSuiteRanTest = false;
  _currentTestDisplayName = '';
  await _sendLog(<String, dynamic>{'type': 'suiteStart', 'suite': name});
}

/// End the current test suite. Called automatically when a new suite starts,
/// or can be called explicitly in tearDownAll().
Future<void> endSuite() async {
  if (_currentSuiteName.isEmpty) return;
  final suite = _currentSuiteName;
  _currentSuiteName = '';
  if (!_currentSuiteRanTest) {
    reportTestException(
      FlutterErrorDetails(exception: TestFailure('No test ran in "$suite": its setUpAll failed')),
      '$suite setup',
    );
  }
  await _sendLog(<String, dynamic>{'type': 'suiteEnd', 'suite': suite});
}

/// Initialize logging for integration tests.
/// Safe to call multiple times - only sets up the listener once.
void initializeTestLogging({required String environment, required String apiHost}) {
  if (_loggingInitialized) return;
  _loggingInitialized = true;

  // Parse log level from environment
  const logLevelStr = String.fromEnvironment('INTEGRATION_LOG_LEVEL', defaultValue: 'info');
  _testLogLevel = switch (logLevelStr) {
    'finer' => TestLogLevel.finer,
    'fine' => TestLogLevel.fine,
    _ => TestLogLevel.info,
  };

  // Initialize app logging (LOG_LEVEL can be set via dart-define)
  // Must be called before reading Logger.root.level below
  LogService().init();

  // Send init info to driver
  // Only include appLogLevel when finer is enabled (showing app logs)
  _sendLog(<String, dynamic>{
    'type': 'init',
    'environment': environment,
    'apiHost': apiHost,
    'logLevel': _testLogLevel.name,
    if (_testLogLevel == TestLogLevel.finer) 'appLogLevel': Logger.root.level.name.toLowerCase(),
  });

  // Hook into the test framework's exception reporter to capture test failures
  final originalReporter = reportTestException;
  reportTestException = (FlutterErrorDetails details, String testDescription) {
    // Use our tracked display name which includes the group prefix
    final displayName = _currentTestDisplayName.isNotEmpty ? _currentTestDisplayName : testDescription;

    // Send failure log to driver
    _sendLog(<String, dynamic>{
      'type': 'testFail',
      'test': displayName,
      'error': details.exceptionAsString(),
      'stack': details.stack?.toString() ?? '',
    });

    // Call original reporter to maintain framework behavior
    originalReporter(details, testDescription);
  };

  // Configure log forwarding to driver based on integration log level
  // Note: App log level is controlled by LOG_LEVEL env var via LogService
  Logger.root.onRecord.listen((record) {
    // Only show TEST/APP prefix when app logs are enabled (finer level)
    final includePrefix = _testLogLevel == TestLogLevel.finer;
    final formatted = LogFormatter.format(record, includeSourcePrefix: includePrefix);
    final loggerName = record.loggerName;

    // Determine if this is a test logger (integration test files and helpers)
    final isTestLogger = loggerName.endsWith('_test') || loggerName.endsWith('_helper');

    // Send to driver for terminal output based on log level:
    // - info: no logs sent
    // - fine: only test logs (for debugging tests themselves)
    // - finer: all logs including app logs (for debugging the app)
    final shouldSendToDriver = switch (_testLogLevel) {
      TestLogLevel.info => false,
      TestLogLevel.fine => isTestLogger,
      TestLogLevel.finer => true,
    };

    if (shouldSendToDriver) {
      _sendLog(<String, dynamic>{'type': 'log', 'message': formatted});
    }

    // Always print to browser console for DevTools debugging
    // ignore: avoid_print
    print(formatted);
  });
}

/// Mark the current test as skipped with a reason.
/// Call this and then return early from the test.
void skipTest(String reason) {
  _currentTestSkipped = true;
  _currentTestSkipReason = reason;
  markTestSkipped(reason);
}

/// Wrapper around testWidgets that reports test results to the driver.
/// - At info level: reports test name and pass/fail only
/// - At fine level: also includes logs from test files (for debugging tests)
/// - At finer level: also includes app-level logs (for debugging the app)
///
/// Note: Test failures are reported via reportTestException hook in initializeTestLogging.
@isTest
void namedTestWidgets(String description, Future<void> Function(WidgetTester) callback) {
  testWidgets(description, (tester) async {
    // Reset skip state for this test
    _currentTestSkipped = false;
    _currentTestSkipReason = null;

    // Store for use by reportTestException hook
    _currentTestDisplayName = description;
    _currentSuiteRanTest = true;

    // Report test start
    await _sendLog(<String, dynamic>{'type': 'testStart', 'test': description});

    // Tests find controls the way assistive tech does, through the semantics tree
    final semantics = tester.ensureSemantics();
    try {
      // Run the test callback - failures are handled by reportTestException hook
      await callback(tester);
    } finally {
      semantics.dispose();
    }

    // Check if the test was skipped
    if (_currentTestSkipped) {
      await _sendLog(<String, dynamic>{'type': 'testSkip', 'test': description, 'reason': _currentTestSkipReason});
    } else {
      // If we get here and not skipped, the test passed
      await _sendLog(<String, dynamic>{'type': 'testPass', 'test': description});
    }
  });
}

Future<void> initializeTestApp(WidgetTester tester) async {
  if (!_initialized) {
    GoogleFonts.config.allowRuntimeFetching = false;
    tz.initializeTimeZones();

    // Analytics is disabled via ANALYTICS_ENABLED=false dart-define
    await PrefService().init();
    initializeRouter();
    _initialized = true;
  }

  // Clear any stored auth state between tests
  await DioClient().clearStorage();

  await tester.pumpWidget(const AppProviders(child: HeliumApp()));

  // Wait for the app to settle
  await tester.pumpAndSettle();
}

/// Types [text] into [field] the way a student does: a real tap to focus it, select-all and Backspace to clear
/// anything already there, then real browser key presses. Fails unless the field then shows [text], so a key the app
/// swallows fails here rather than further on.
Future<void> typeInto(WidgetTester tester, Finder field, String text) async {
  await tester.pumpAndSettle();
  await tester.tap(field);
  await tester.pumpAndSettle();

  // The field's name may sit above its EditableText (a labeled field) or inside it (a hint-named one)
  final below = find.descendant(of: field, matching: find.byType(EditableText));
  final editable = tester.state<EditableTextState>(
    below.evaluate().isNotEmpty ? below : find.ancestor(of: field, matching: find.byType(EditableText)),
  );

  if (editable.textEditingValue.text.isNotEmpty) {
    await pressChord(tester, [_selectAllModifierKey, 'a']);
    await pressKeys(tester, _backspaceKey);
  }
  if (text.isNotEmpty) await pressKeys(tester, text);

  expect(editable.textEditingValue.text, text, reason: 'The field should show what was typed');
}

/// Helper to tap a button by text
Future<void> tapButtonByText(WidgetTester tester, String buttonText) async {
  final button = find.text(buttonText);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Finds the control a student names by [name]: its visible text, or the written name of a control with none.
Finder byName(Pattern name) => find.byElementPredicate((element) {
  final label = _shownSemanticsOf(element)?.label;
  return label != null && (name is RegExp ? name.hasMatch(label) : label == name);
}, description: 'control named "$name"');

/// Finds the button a student names by [name], and not a title or row that reads the same.
Finder buttonNamed(String name) => find.byElementPredicate((element) {
  final data = _shownSemanticsOf(element)?.getSemanticsData();
  return data != null && data.label == name && data.flagsCollection.isButton;
}, description: 'button named "$name"');

/// Finds the checkbox a student names by [name], and not a title or row that reads the same.
Finder checkboxNamed(String name) => find.byElementPredicate((element) {
  final data = _shownSemanticsOf(element)?.getSemanticsData();
  return data != null && data.label == name && data.flagsCollection.isChecked != CheckedState.none;
}, description: 'checkbox named "$name"');

/// Finds the control showing [value] to assistive tech, such as a filled field whose only visible text is its value.
Finder byValue(Pattern value) => find.byElementPredicate((element) {
  final shown = _shownSemanticsOf(element)?.getSemanticsData().value;
  return shown != null && (value is RegExp ? value.hasMatch(shown) : shown == value);
}, description: 'control showing "$value"');

/// Whether a control [finder] finds reads as selected or checked to assistive tech, judged on the node its name merges
/// into, which carries the control's state.
bool isSelectedOrChecked(WidgetTester tester, Finder finder) => List.generate(finder.evaluate().length, (index) {
  final flags = tester.getSemantics(finder.at(index)).getSemanticsData().flagsCollection;
  return flags.isSelected == Tristate.isTrue || flags.isChecked == CheckedState.isTrue;
}).any((selected) => selected);

/// Finds a navigation tab by its visible title.
Finder navigationTab(String title) => byName(RegExp('^$title\n'));

/// Closes the open menu, sheet or dropdown the way a student does: by tapping outside it.
Future<void> dismissOverlay(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}

/// Helper to wait until navigation reaches a specific route.
/// [routePath] - The route path to wait for (e.g., '/planner')
/// [browserTitle] - Optional browser title to also verify
/// [timeout] - How long to wait before giving up
/// Returns true if the route was reached, false if timeout.
Future<bool> waitForRoute(
  WidgetTester tester,
  String routePath, {
  String? browserTitle,
  Duration timeout = const Duration(seconds: 30),
}) async {
  final startTime = DateTime.now();
  final endTime = startTime.add(timeout);

  while (DateTime.now().isBefore(endTime)) {
    await tester.pump(const Duration(milliseconds: 100));

    // Check current route using GoRouter
    final currentPath = router.routerDelegate.currentConfiguration.uri.path;
    if (currentPath == routePath || currentPath.startsWith('$routePath/')) {
      // Also verify browser title if provided
      if (browserTitle != null && !getBrowserTitle().contains(browserTitle)) {
        continue;
      }
      await tester.pumpAndSettle();
      if (testLogLevel != TestLogLevel.info) {
        final ms = DateTime.now().difference(startTime).inMilliseconds;
        _log.info('waitForRoute "$routePath": ${ms}ms');
      }
      return true;
    }
  }
  final ms = DateTime.now().difference(startTime).inMilliseconds;
  if (testLogLevel != TestLogLevel.info) {
    _log.info('waitForRoute "$routePath": timed out after ${ms}ms');
  }
  await takeScreenshot('waitForRoute_timeout_${ms}ms');
  return false;
}

/// Helper to wait for a widget to appear with timeout
Future<bool> waitForWidget(WidgetTester tester, Finder finder, {Duration timeout = const Duration(seconds: 10)}) async {
  final startTime = DateTime.now();
  final endTime = startTime.add(timeout);
  while (DateTime.now().isBefore(endTime)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) {
      if (testLogLevel != TestLogLevel.info) {
        final ms = DateTime.now().difference(startTime).inMilliseconds;
        _log.info('waitForWidget took ${ms}ms');
      }
      return true;
    }
  }
  final ms = DateTime.now().difference(startTime).inMilliseconds;
  if (testLogLevel != TestLogLevel.info) {
    _log.info('waitForWidget "$finder": timed out after ${ms}ms');
  }
  await takeScreenshot('waitForWidget_timeout_${ms}ms');
  return false;
}

/// Helper to scroll until a widget becomes visible.
/// Useful for finding elements that may be off-screen in a scrollable area.
/// [finder] - The widget to find
/// [delta] - Scroll amount per step (positive = down, negative = up). Default 200.
/// [scrollableFinder] - Optional finder for the scrollable. Defaults to last Scrollable.
/// [maxScrolls] - Maximum scroll attempts before giving up. Default 50.
Future<void> scrollUntilVisible(
  WidgetTester tester,
  Finder finder, {
  double delta = 200.0,
  Finder? scrollableFinder,
  int maxScrolls = 50,
}) async {
  await tester.pumpAndSettle();

  final scrollable = scrollableFinder ?? find.byType(Scrollable).last;

  await tester.scrollUntilVisible(finder, delta, scrollable: scrollable, maxScrolls: maxScrolls);
  // Ensure widget is fully visible, not just partially
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

/// Helper to wait for a widget to disappear with timeout.
/// Returns true if the widget disappeared, false if timeout was reached.
Future<bool> waitForWidgetToDisappear(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final startTime = DateTime.now();
  final endTime = startTime.add(timeout);
  while (DateTime.now().isBefore(endTime)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isEmpty) {
      if (testLogLevel != TestLogLevel.info) {
        final ms = DateTime.now().difference(startTime).inMilliseconds;
        _log.info('waitForWidgetToDisappear took ${ms}ms');
      }
      return true;
    }
  }
  final ms = DateTime.now().difference(startTime).inMilliseconds;
  if (testLogLevel != TestLogLevel.info) {
    _log.info('waitForWidgetToDisappear "$finder": timed out after ${ms}ms');
  }
  await takeScreenshot('waitForWidgetToDisappear_timeout_${ms}ms');
  return false;
}

/// Helper to ensure we're on the login screen.
/// On web, URL persists between tests, so we may start on any screen.
/// After initializeTestApp clears storage, authenticated routes redirect to login.
Future<void> ensureOnLoginScreen(WidgetTester tester) async {
  // Wait for the app to settle and redirect to login if needed
  await tester.pumpAndSettle(const Duration(seconds: 2));

  final emailFieldFinder = byName('Email');
  final signInButton = byName('Sign In');
  if (signInButton.evaluate().isNotEmpty && emailFieldFinder.evaluate().isNotEmpty) {
    return;
  }

  // Wait for redirect to login (authenticated routes should redirect after storage cleared)
  _log.info('Waiting for redirect to login screen ...');
  final found = await waitForWidget(tester, signInButton, timeout: const Duration(seconds: 10));

  if (!found) {
    _log.warning('Login screen not found within timeout');
  }

  await tester.pumpAndSettle();
}

/// Waits up to [timeout] for [marker], taps [dismissControl], and waits for
/// [marker] to disappear. Returns whether the overlay was present at all.
Future<bool> _dismissOverlay(
  WidgetTester tester, {
  required String name,
  required Finder marker,
  required Finder dismissControl,
  required Duration timeout,
}) async {
  final appeared = await waitForWidget(tester, marker, timeout: timeout);
  if (!appeared) {
    return false;
  }

  _log.info('Dismissing $name ...');
  await tester.tap(dismissControl);
  await tester.pumpAndSettle();

  final closed = await waitForWidgetToDisappear(tester, marker, timeout: const Duration(seconds: 5));
  if (!closed) {
    _log.warning('$name did not close within timeout');
  }

  return true;
}

/// Dismisses the "Getting Started" dialog if present.
/// This dialog appears on first login and after browser hard refresh.
/// Returns true if the dialog was found and dismissed, false otherwise.
Future<bool> dismissGettingStartedDialog(WidgetTester tester, {Duration timeout = const Duration(seconds: 5)}) =>
    _dismissOverlay(
      tester,
      name: 'Getting Started dialog',
      marker: find.text('Welcome to Helium!'),
      dismissControl: byName("I'll explore first"),
      timeout: timeout,
    );

/// Dismisses the "What's New" dialog if present.
/// This dialog appears once after the Getting Started dialog (stored in prefs).
/// Returns true if the dialog was found and dismissed, false otherwise.
Future<bool> dismissWhatsNewDialog(WidgetTester tester, {Duration timeout = const Duration(seconds: 5)}) =>
    _dismissOverlay(
      tester,
      name: "What's New dialog",
      marker: find.text("What's New?"),
      dismissControl: byName('Dive In!'),
      timeout: timeout,
    );

/// Closes the open page dialog via its header's Close button and waits until the app is back on [shellPath] with
/// [shellTitle] in the browser title.
Future<void> closePageDialog(WidgetTester tester, {required String shellPath, required String shellTitle}) async {
  final headerClose = byName('Close');
  final wasOpen = await _dismissOverlay(
    tester,
    name: 'page dialog',
    marker: headerClose,
    dismissControl: headerClose,
    timeout: TestConfig().apiTimeout,
  );
  expect(wasOpen, isTrue, reason: 'A page dialog should be open before closing it');

  final backOnShell = await waitForRoute(tester, shellPath, browserTitle: shellTitle, timeout: TestConfig().apiTimeout);
  expect(backOnShell, isTrue, reason: 'Closing the dialog should return to $shellPath');
}

/// Helper to log in and navigate to planner, handling dialogs.
/// Returns true if planner was reached and is ready for interaction.
Future<bool> loginAndNavigateToPlanner(WidgetTester tester, String email, String password) async {
  // Ensure we're on the login screen
  await ensureOnLoginScreen(tester);
  // Sign-in returns to the page the last test ended on when it opened from there, so open it afresh
  router.go(AppRoute.signupScreen);
  await tester.pumpAndSettle();
  router.go(AppRoute.signinScreen);
  await tester.pumpAndSettle();

  await typeInto(tester, byName('Email'), email);
  await typeInto(tester, byName('Password'), password);

  // Retry once: post-signup /auth/token/ throttling can swallow the first
  // submit on CI; the form retains the entered credentials across the error.
  final signInButton = byName('Sign In');
  bool reachedPlanner = false;
  for (var attempt = 1; attempt <= 2 && !reachedPlanner; attempt++) {
    if (attempt > 1) {
      _log.info('First login attempt did not reach planner; retrying ...');
      await Future.delayed(const Duration(seconds: 5));
      if (signInButton.evaluate().isEmpty) {
        break;
      }
    }
    _log.info('Submitting login (attempt $attempt) ...');
    await tester.tap(signInButton);

    reachedPlanner = await waitForRoute(
      tester,
      AppRoute.plannerScreen,
      browserTitle: 'Planner',
      timeout: TestConfig().apiTimeout,
    );
  }

  if (!reachedPlanner) {
    _log.warning('Failed to reach planner after login');
    return false;
  }

  // The app shows each dialog only when the server says it's due, so wait for one only then
  final settings = await DioClient().getSettings(forceRefresh: true);
  await tester.pump();
  if (settings == null || settings.gettingStartedDue || find.text('Welcome to Helium!').evaluate().isNotEmpty) {
    await dismissGettingStartedDialog(tester);
  }

  if (settings == null) {
    if (await dismissWhatsNewDialog(tester)) {
      throw Exception("What's New dialog should not appear: a new account skips it, and the test account has seen it");
    }
  } else {
    final seen = settings.whatsNewVersionSeen;
    expect(
      seen >= WhatsNewService.currentWhatsNewVersion || WhatsNewService.unseenItems(seen).isEmpty,
      isTrue,
      reason: "What's New should not be due: a new account skips it, and the test account has seen it",
    );
  }

  // Extra settle to ensure navigation shell is fully rendered
  await tester.pumpAndSettle();
  _log.info('Successfully navigated to planner');

  return true;
}

/// Opens the planner filter sheet, taps Clear All, and dismisses it.
/// Safe to call even when no filters are active.
Future<void> clearPlannerFilters(WidgetTester tester) async {
  final clearAllButton = byName('Clear All');
  await tester.tap(find.byTooltip('Filters'));
  final filterOpened = await waitForWidget(tester, clearAllButton, timeout: const Duration(seconds: 5));
  if (!filterOpened) return;
  await tester.tap(clearAllButton);
  await tester.pumpAndSettle();
  await dismissOverlay(tester);
}

/// Navigates the month-view calendar from the device's current month to the
/// month of [target].
Future<void> navigateCalendarToMonth(WidgetTester tester, DateTime target) async {
  final deviceNow = DateTime.now();

  final monthDiff = (target.year * 12 + target.month) - (deviceNow.year * 12 + deviceNow.month);

  if (monthDiff < 0) {
    for (var i = 0; i < -monthDiff; i++) {
      await tester.tap(byName('Previous'));
      await tester.pumpAndSettle();
    }
  } else if (monthDiff > 0) {
    for (var i = 0; i < monthDiff; i++) {
      await tester.tap(byName('Next'));
      await tester.pumpAndSettle();
    }
  }
}

/// Get the current browser document title.
String getBrowserTitle() {
  return web.document.title;
}

/// Wait for the browser title to contain the expected page name.
/// Returns true if the title matched within the timeout, false otherwise.
/// Use this when the title may update asynchronously (e.g., after navigation
/// or when a screen resolves its title dynamically).
Future<bool> waitForBrowserTitle(
  WidgetTester tester,
  String expectedPageName, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final startTime = DateTime.now();
  final endTime = startTime.add(timeout);
  while (DateTime.now().isBefore(endTime)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (getBrowserTitle().contains(expectedPageName)) {
      if (testLogLevel != TestLogLevel.info) {
        final ms = DateTime.now().difference(startTime).inMilliseconds;
        _log.info('waitForBrowserTitle "$expectedPageName": ${ms}ms');
      }
      return true;
    }
  }
  if (testLogLevel != TestLogLevel.info) {
    final ms = DateTime.now().difference(startTime).inMilliseconds;
    _log.info('waitForBrowserTitle "$expectedPageName": timed out after ${ms}ms');
  }
  return false;
}

/// Verify the browser title contains the expected page name.
/// The app uses format: "PageName | Helium"
void expectBrowserTitle(String expectedPageName) {
  final title = getBrowserTitle();
  expect(
    title.contains(expectedPageName),
    isTrue,
    reason: 'Browser title should contain "$expectedPageName", but was "$title"',
  );
}

/// Verify the browser title matches exactly.
void expectBrowserTitleExact(String expectedTitle) {
  final title = getBrowserTitle();
  expect(title, equals(expectedTitle), reason: 'Browser title should be "$expectedTitle", but was "$title"');
}

/// Assert we're on the Planner screen.
/// Verifies: the Today button, Filters and Search on desktop, and the add button are shown.
/// [isMobile] - when true, expects the icon-only Today button and no Filters or Search controls.
void expectOnPlannerScreen({bool isMobile = false}) {
  expect(byName('Today'), findsOneWidget, reason: 'Planner: Today button should be shown');
  if (isMobile) {
    // On mobile, today button is icon-only (no text label)
    expect(find.text('Today'), findsNothing, reason: 'Planner: Today button should not show text label on mobile');
  } else {
    // On desktop, today button shows text label and filter/search are visible
    expect(find.text('Today'), findsOneWidget, reason: 'Planner: Today button should show text label on desktop');
    expect(find.byTooltip('Filters'), findsOneWidget, reason: 'Planner: Filters should be shown on desktop');
    expect(byName('Search ...'), findsOneWidget, reason: 'Planner: Search should be shown on desktop');
  }
  expect(byName('Add'), findsWidgets, reason: 'Planner: add button should be shown');
  expect(find.text('Planner'), findsNWidgets(2), reason: 'Planner: Title or menu button not found');
  expectBrowserTitle('Planner');
}

/// Assert we're on the Classes screen and verify the group dropdown lists
/// the expected number of course groups.
Future<void> expectOnClassesScreen(WidgetTester tester) async {
  expect(byName('Add'), findsWidgets, reason: 'Classes: add button should be shown');
  expect(byName('Edit'), findsNWidgets(4), reason: "Classes: the term's and each of the 3 classes' Edit buttons");
  expect(find.text('Fall Semester'), findsOneWidget, reason: 'Classes: Fall Semester group should be shown');
  expect(
    find.text('Creative Writing ✍️'),
    findsOneWidget,
    reason: 'Classes: Creative Writing ✍️ course should be shown',
  );
  expect(
    find.text('Fundamentals of Programming 💻'),
    findsOneWidget,
    reason: 'Classes: Fundamentals of Programming 💻 course should be shown',
  );
  expect(
    find.text('Intro to Psychology 🧠'),
    findsOneWidget,
    reason: 'Classes: Intro to Psychology 🧠 course should be shown',
  );
  expect(find.text('Classes'), findsNWidgets(2), reason: 'Classes: Title or menu button not found');
  expectBrowserTitle('Classes');

  await expectGroupDropdownGroups(
    tester,
    expectedGroupTitles: const ['Fall Semester'],
    // The editable Classes dropdown adds an "Add term" create row.
    extraItems: 1,
    screen: 'Classes',
  );
}

/// Assert we're on the Resources screen and verify the full group/resource
/// structure. Resources are organized by [GroupDropdown]; only one group's
/// resources are visible at a time, so this helper cycles through groups.
Future<void> expectOnResourcesScreen(WidgetTester tester) async {
  expect(byName('Add'), findsWidgets, reason: 'Resources: add button should be shown');
  expect(byName('Edit'), findsNWidgets(2), reason: "Resources: the group's and its 1 resource's Edit buttons");
  expect(
    find.text('Digital Tools'),
    findsOneWidget,
    reason: 'Resources: Digital Tools group should be selected initially',
  );
  expect(
    find.text('Google Workspace (Docs, Drive)'),
    findsOneWidget,
    reason: 'Resources: Google Workspace (Docs, Drive) resource should be shown',
  );
  expect(find.text('Resources'), findsNWidgets(2), reason: 'Resources: Title or menu button not found');
  expectBrowserTitle('Resources');

  await tester.tap(byName('Digital Tools'));
  await tester.pumpAndSettle();
  // Open dropdown shows each group twice (selectedItemBuilder behind the
  // overlay + the overlay item itself), so guard with findsWidgets.
  for (final groupTitle in ['Digital Tools', 'Supplies', 'Textbooks']) {
    expect(find.text(groupTitle), findsWidgets, reason: 'Resources: dropdown should list "$groupTitle" group');
  }

  await tester.tap(find.text('Supplies').last);
  await tester.pumpAndSettle();
  expect(byName('Edit'), findsNWidgets(2), reason: "Resources: Supplies group's and its 1 resource's Edit buttons");

  await tester.tap(byName('Supplies'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Textbooks').last);
  await tester.pumpAndSettle();
  expect(byName('Edit'), findsNWidgets(4), reason: "Resources: Textbooks group's and its 3 resources' Edit buttons");
}

/// Assert we're on the Grades screen.
/// Verifies: "Grade Trend" text shown, FAB NOT shown, 4 summary widgets at top,
/// "28" below "Pending Impact", 3 course grade cards.
Future<void> expectOnGradesScreen(WidgetTester tester) async {
  expect(byName('Add'), findsNothing, reason: 'Grades: add button should NOT be shown');
  expect(
    find.text('Overall Grade'),
    findsNWidgets(2),
    reason: 'Grades: Overall Grade should be shown in summary, and as series in trend graph',
  );
  expect(find.text('below 70%'), findsOneWidget, reason: 'Grades: At-Risk Classes should flag the one class below 70%');
  expect(find.text('Pending Impact'), findsOneWidget, reason: 'Grades: Pending Impact summary should be shown');
  final pendingImpact = byName(RegExp(r'^Pending Impact\n\d+\n'));
  expect(pendingImpact, findsOneWidget, reason: 'Grades: Pending Impact should show a numeric value');
  final value = int.parse(tester.getSemantics(pendingImpact).label.split('\n')[1]);
  expect(value > 0, isTrue, reason: 'Grades: Pending Impact should be greater than 0');
  expect(find.text('Grade Trend'), findsOneWidget, reason: 'Grades: Grade Trend text should be shown');
  for (final summary in ['Overall Grade', 'Progress vs. Pace', 'At-Risk Classes', 'Pending Impact']) {
    expect(byName(RegExp('^$summary\n')), findsWidgets, reason: 'Grades: $summary summary card should be shown');
  }
  expect(
    find.byTooltip('Letter grade and grade point'),
    findsNWidgets(3),
    reason: "Grades: Should show 3 class grade cards, each with its class's grade",
  );
  expect(
    find.text('Creative Writing ✍️'),
    findsNWidgets(2),
    reason: 'Grades: Creative Writing ✍️ grade card should be shown, and time series filter',
  );
  expect(
    find.text('Fundamentals of Programming 💻'),
    findsNWidgets(2),
    reason: 'Grades: Fundamentals of Programming 💻 grade card should be shown, and time series filter',
  );
  expect(
    find.text('Intro to Psychology 🧠'),
    findsNWidgets(2),
    reason: 'Grades: Intro to Psychology 🧠 grade card should be shown, and time series filter',
  );
  expect(find.text('Grades'), findsNWidgets(2), reason: 'Grades: Title or menu button not found');
  expectBrowserTitle('Grades');

  await expectGroupDropdownGroups(
    tester,
    expectedGroupTitles: const ['Fall Semester'],
    // Read-only dropdown — no "Add term" create row.
    extraItems: 0,
    screen: 'Grades',
  );
}

/// Open the page's [GroupDropdown<CourseGroupModel>], assert it lists each
/// of [expectedGroupTitles], and verify the total dropdown item count
/// equals `expectedGroupTitles.length + extraItems` ([extraItems] is `1`
/// for editable dropdowns that append an "Add term" create row, `0` otherwise).
Future<void> expectGroupDropdownGroups(
  WidgetTester tester, {
  required List<String> expectedGroupTitles,
  required int extraItems,
  required String screen,
}) async {
  await tester.tap(byName(RegExp('^${expectedGroupTitles.first}\n')));
  await tester.pumpAndSettle();

  for (final title in expectedGroupTitles) {
    expect(find.text(title), findsWidgets, reason: '$screen: dropdown should list "$title" group');
  }
  expect(
    find.text('Add term'),
    extraItems > 0 ? findsOneWidget : findsNothing,
    reason: '$screen: dropdown should ${extraItems > 0 ? '' : 'not '}offer the "Add term" create row',
  );

  // Close the menu so subsequent assertions aren't run against the overlay.
  await dismissOverlay(tester);
}

/// Assert we're on the Settings screen/dialog.
/// Verifies: volunteer_activism icon, "Keep Helium Free" text, and "Security & API" row.
/// [isDialog] should be true for both desktop (overlay dialog) and mobile (full-screen dialog).
/// Dialog mode shows close (X) button; non-dialog mode shows back arrow.
void expectOnSettingsScreen({required bool isDialog}) {
  expect(find.text('Keep Helium Free'), findsOneWidget, reason: 'Settings: "Keep Helium Free" text should be shown');
  expect(find.text('Security & API'), findsOneWidget, reason: 'Settings: "Security & API" row should be shown');
  // Browser title updates to Settings in both dialog and screen mode
  expectBrowserTitle('Settings');
  if (isDialog) {
    expect(byName('Close'), findsOneWidget, reason: 'Settings dialog: close button should be shown');
    expect(byName('Back'), findsNothing, reason: 'Settings dialog: back button should not be shown');
  } else {
    // Screen mode: "Settings" title in page header, back button, no close button
    expect(
      find.text('Settings'),
      findsOneWidget,
      reason: 'Settings screen: Settings title should be shown in page header',
    );
    expect(byName('Back'), findsOneWidget, reason: 'Settings screen: back button should be shown');
    expect(byName('Close'), findsNothing, reason: 'Settings screen: dialog close button should not be shown');
  }
}

/// Assert we're on the Login screen.
/// Verifies: browser title is "Login".
void expectOnLoginScreen() {
  expect(find.text('Sign In'), findsOneWidget, reason: 'Login: Sign In button should be shown');
  expect(byName('Email'), findsOneWidget, reason: 'Login: Email field should be shown');
  expect(byName('Password'), findsOneWidget, reason: 'Login: Password field should be shown');
  expectBrowserTitle('Sign In');
}

/// Finds a calendar item by its title, told apart from a same-titled item in another class by its tooltip.
Finder calendarItemNamed(String title, {required String courseTitle}) => find.byElementPredicate((element) {
  final data = _shownSemanticsOf(element)?.getSemanticsData();
  return data != null && data.label == title && data.tooltip.contains(courseTitle);
}, description: 'calendar item "$title" in "$courseTitle"');

/// SfCalendar also lays out the months either side of the one shown, and a
/// busy month view scrolls, so an item can be in the tree but off screen.
/// Returns the copy in the shown month, scrolled into view.
Future<Finder> scrollShownCopyIntoView(WidgetTester tester, Finder finder) async {
  final viewWidth = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  for (var index = 0; index < finder.evaluate().length; index++) {
    final candidate = finder.at(index);
    final centerX = tester.getCenter(candidate).dx;
    if (centerX >= 0 && centerX <= viewWidth) {
      await tester.ensureVisible(candidate);
      await tester.pumpAndSettle();
      return candidate;
    }
  }
  fail('No copy of $finder is in the shown month');
}
