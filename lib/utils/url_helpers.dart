import 'dart:async';
import 'package:flutter/services.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/locale_notifier.dart';
import 'package:heliumapp/core/analytics_service.dart';
import 'package:heliumapp/core/web_url.dart';
import 'package:heliumapp/utils/platform_behavior.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';
import 'package:url_launcher/url_launcher.dart';

class UrlHelpers {
  /// Launches [url] only if its scheme is http or https.
  ///
  /// Silently no-ops for any other scheme (e.g. javascript:, file://) to
  /// prevent user-supplied or API-supplied URLs from triggering unintended
  /// platform behaviour.
  static Future<void> launchWebUrl(String url, {OutboundLinkSource? source, bool sameTabOnWeb = false}) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) return;
    if (source != null) _logOpen(source);
    try {
      await launchUrl(uri, mode: PlatformBehavior.webLinkLaunchMode, webOnlyWindowName: sameTabOnWeb ? '_self' : null);
    } on PlatformException {
      final context = rootScaffoldMessengerKey.currentContext;
      if (context != null && context.mounted) {
        SnackBarHelper.show(context, LocaleNotifier().localizations.urlOpenLinkFailedMessage, type: SnackType.error);
      }
    }
  }

  static Future<void> launchMailUrl(String email, {OutboundLinkSource? source}) async {
    final uri = Uri(scheme: 'mailto', path: email);
    if (source != null) _logOpen(source);
    try {
      await launchUrl(uri);
    } on PlatformException {
      final context = rootScaffoldMessengerKey.currentContext;
      if (context != null && context.mounted) {
        SnackBarHelper.show(context, LocaleNotifier().localizations.urlOpenEmailFailedMessage, type: SnackType.error);
      }
    }
  }

  static Future<void> launchStoreListing() =>
      launchWebUrl(Responsive.isIOSPlatform() ? WebUrl.iosUrl : WebUrl.androidUrl);

  static void _logOpen(OutboundLinkSource source) {
    unawaited(
      AnalyticsService().logEvent(
        name: AnalyticsEvent.outboundLink,
        parameters: {'category': AnalyticsCategory.featureInteraction.value, 'source': source.name},
      ),
    );
  }
}
