import 'package:flutter/foundation.dart';
import 'package:heliumapp/config/app_route.dart';

class WebUrl {
  WebUrl._();

  static const _baseUrl = 'https://www.heliumedu.com';
  static const _overrideAppHost = String.fromEnvironment('PROJECT_APP_HOST');

  static const homeUrl = '$_baseUrl/';
  static const statusUrl = 'https://status.heliumedu.com';
  static const apiUrl = 'https://api.heliumedu.com';
  static const apiDocsUrl = '$apiUrl/docs/';
  static const iosUrl = 'https://apps.apple.com/app/app-name/id6758323154';
  static const androidUrl = 'https://play.google.com/store/apps/details?id=com.heliumedu.heliumapp';
  static const patreonUrl = 'https://www.patreon.com/alexdlaird/membership';
  static const githubUrl = 'https://github.com/inertlabs';
  static const inertLabsUrl = 'https://www.inertlabs.io';
  static const termsUrl = '$_baseUrl/terms/';
  static const privacyUrl = '$_baseUrl/privacy/';
  static const supportPortalUrl = '$_baseUrl/support/';
  static const contactUrl = '$_baseUrl/contact/';
  static const supportWhereToStartUrl = '$_baseUrl/support/getting-started/where-to-start-with-helium/';
  static const supportExternalCalendarsUrl =
      '$_baseUrl/support/sync-and-integration/how-to-sync-google-apple-or-other-calendars-into-helium-using-external-calendars/';
  static const supportApiUrl = '$_baseUrl/support/sync-and-integration/using-the-helium-api/';
  static const supportConnectedAppsUrl = '$supportWhereToStartUrl#connect-your-ai-assistant';
  static const supportFeedsUrl =
      '$_baseUrl/support/sync-and-integration/how-to-sync-helium-out-to-google-apple-or-other-calendars-using-feeds/';
  static const supportImportExportUrl = '$_baseUrl/support/import-export-and-backup/importing-and-exporting-your-data/';
  static const supportSharingUrl = '$_baseUrl/support/classes/sharing-classes/';
  static const supportGradesDashboardUrl = '$_baseUrl/support/grades-and-progress/understanding-the-grades-dashboard/';
  static const supportSchedulesUrl = '$_baseUrl/support/classes/class-meeting-schedules/';

  static String get appBaseUrl {
    if (kIsWeb) return Uri.base.origin;
    if (_overrideAppHost.isNotEmpty) return _overrideAppHost;
    return 'https://app.heliumedu.com';
  }

  static String shareUrl(String shareToken) => '$appBaseUrl${AppRoute.shareScreen}/$shareToken';
}
