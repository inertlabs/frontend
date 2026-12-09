import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/web_url.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/url_helpers.dart';

/// Links for someone who lands on a signed-out web page without knowing what
/// Helium is: the main website, help, service status, the API and the legal
/// pages.
class UnauthenticatedFooter extends StatelessWidget {
  const UnauthenticatedFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = AppStyles.smallSecondaryText(context).copyWith(
      color: context.colorScheme.onSurface.withValues(
        alpha: AppStyles.increasedContrastAlpha(AppStyles.mutedTextAlpha),
      ),
    );
    final links = [
      (l10n.footerAboutLink, WebUrl.homeUrl),
      (l10n.footerSupportLink, WebUrl.supportPortalUrl),
      (l10n.footerStatusLink, WebUrl.statusUrl),
      (l10n.footerApiLink, WebUrl.apiDocsUrl),
      (l10n.footerTermsLink, WebUrl.termsUrl),
      (l10n.footerPrivacyLink, WebUrl.privacyUrl),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.pageEdgeInset,
        vertical: AppConstants.containerContentInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            children: [for (final (label, url) in links) _buildLink(label, url, style)],
          ),
          _buildLink('© ${DateTime.now().year} ${AppConstants.legalName}', WebUrl.inertLabsUrl, style),
        ],
      ),
    );
  }

  Widget _buildLink(String label, String url, TextStyle style) {
    return TextButton(
      onPressed: () => UrlHelpers.launchWebUrl(url),
      child: Text(label, style: style),
    );
  }
}
