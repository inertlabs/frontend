import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:heliumapp/config/build_config.dart';
import 'package:logging/logging.dart';

final _log = Logger('analytics');

class AnalyticsService {
  FirebaseAnalytics? _analytics;

  bool _isStaff = false;

  bool get isEnabled =>
      !kDebugMode && !kProfileMode && !BuildConfig.isScreenshotBuild && !_isStaff && Firebase.apps.isNotEmpty;

  bool _isInitialized = false;

  static final AnalyticsService _instance = AnalyticsService._internal();

  factory AnalyticsService() => _instance;

  AnalyticsService._internal();

  FirebaseAnalytics get analytics {
    _analytics ??= kIsWeb
        ? FirebaseAnalytics.instanceFor(
            app: Firebase.app(),
            webOptions: {
              'config': {'send_page_view': false},
            },
          )
        : FirebaseAnalytics.instance;
    return _analytics!;
  }

  Future<void> init() async {
    if (_isInitialized || !isEnabled) return;

    await analytics.setAnalyticsCollectionEnabled(true);
    _isInitialized = true;
    _log.info('Analytics initialized successfully');
  }

  Future<void> logScreenView({required String screenName}) async {
    if (!isEnabled) return;
    try {
      await analytics.logScreenView(screenName: screenName);
    } catch (e) {
      _log.warning('Failed to log screen view: $screenName', e);
    }
  }

  /// Logs a view of [route], a route template such as `/share/:shareToken`, never a resolved location.
  Future<void> logRouteView(String route) async {
    if (kIsWeb) {
      await logEvent(name: 'page_view', parameters: {'page_location': '${Uri.base.origin}$route', 'page_path': route});
    } else {
      await logScreenView(screenName: route);
    }
  }

  Future<void> logEvent({required String name, Map<String, Object>? parameters}) async {
    if (!isEnabled) return;
    try {
      await analytics.logEvent(name: name, parameters: parameters);
    } catch (e) {
      _log.warning('Failed to log event: $name', e);
    }
  }

  Future<void> logLogin({String? loginMethod}) async {
    if (!isEnabled) return;
    try {
      await analytics.logLogin(loginMethod: loginMethod);
    } catch (e) {
      _log.warning('Failed to log login event', e);
    }
  }

  Future<void> logSignUp({String signUpMethod = 'email'}) async {
    if (!isEnabled) return;
    try {
      await analytics.logSignUp(signUpMethod: signUpMethod);
    } catch (e) {
      _log.warning('Failed to log sign up event', e);
    }
  }

  Future<void> setUserId(String? userId) async {
    if (!isEnabled) return;
    try {
      await analytics.setUserId(id: userId);
    } catch (e) {
      _log.warning('Failed to set user ID', e);
    }
  }

  Future<void> setUserProperty({required String name, required String? value}) async {
    if (!isEnabled) return;
    try {
      await analytics.setUserProperty(name: name, value: value);
    } catch (e) {
      _log.warning('Failed to set user property: $name', e);
    }
  }

  bool get isInitialized => _isInitialized;

  Future<void> setStaffStatus(String email) async {
    final lowerEmail = email.toLowerCase();
    if (lowerEmail.endsWith('@heliumedu.com') || lowerEmail.endsWith('@heliumedu.dev')) {
      _isStaff = true;
      try {
        await analytics.setAnalyticsCollectionEnabled(false);
        _log.info('Analytics disabled for staff user');
      } catch (e) {
        _log.warning('Failed to disable analytics collection', e);
      }
    }
  }
}
