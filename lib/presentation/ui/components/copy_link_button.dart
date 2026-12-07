import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';

/// A Copy Link button for [url], disabled while [url] is null.
class CopyLinkButton extends StatelessWidget {
  final String? url;
  final String copiedMessage;
  final Color? color;
  final bool enabled;

  const CopyLinkButton({super.key, required this.url, required this.copiedMessage, this.color, this.enabled = true});

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    return HeliumElevatedButton(
      onPressed: () => _copy(context, url!),
      icon: Icons.copy_outlined,
      buttonText: AppLocalizations.of(context).copyLinkButton,
      backgroundColor: color,
      enabled: enabled && url != null,
      fullWidth: false,
    );
  }

  void _copy(BuildContext context, String url) {
    Clipboard.setData(ClipboardData(text: url));
    SnackBarHelper.show(context, copiedMessage, copyable: false);
  }
}
