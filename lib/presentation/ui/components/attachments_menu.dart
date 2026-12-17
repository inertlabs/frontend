import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/data/models/planner/attachment_model.dart';
import 'package:heliumapp/domain/repositories/attachment_repository.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/planner/bloc/attachment_bloc.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/dialogs/helium_menu.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/attachment_helpers.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';
import 'package:heliumapp/utils/storage_helpers.dart';

/// Opens [groups] as a list of attachments to download, anchored to
/// [anchorContext] on larger screens or as a bottom sheet on phones.
Future<void> showAttachmentsMenu(
  BuildContext context, {
  required BuildContext anchorContext,
  required List<AttachmentGroup> groups,
}) {
  return showHeliumMenu(
    context: context,
    anchorContext: anchorContext,
    builder: (_, _) => AttachmentsMenuContent(groups: groups),
  );
}

/// Saves attachments to the device, reporting the outcome the same way
/// wherever a download starts.
class AttachmentDownloads {
  AttachmentDownloads._();

  /// Downloads [attachment] from a freshly fetched link, since the link it was
  /// listed with may have expired.
  static Future<void> download(BuildContext context, AttachmentModel attachment) async {
    final repository = context.read<AttachmentBloc>().attachmentRepository;
    final AttachmentModel? latest;
    try {
      latest = await fetchLatest(repository, attachment);
    } on HeliumException catch (e) {
      if (context.mounted) {
        SnackBarHelper.show(context, e.message, type: SnackType.error);
      }
      return;
    }
    if (!context.mounted) return;
    if (latest == null) {
      SnackBarHelper.show(
        context,
        AppLocalizations.of(context).attachmentDeletedElsewhereMessage(attachment.title),
        type: SnackType.error,
      );
      return;
    }

    final result = await HeliumStorage.downloadFile(latest.attachment, latest.title);
    if (!context.mounted || result.cancelled) return;

    if (result.saved) {
      SnackBarHelper.show(context, AppLocalizations.of(context).attachmentDownloadedMessage(latest.title));
    } else {
      SnackBarHelper.show(context, result.errorMessage!, type: SnackType.error);
    }
  }

  /// [attachment] as the server has it now, with a fresh link, or null when it
  /// has been deleted since it was listed.
  static Future<AttachmentModel?> fetchLatest(AttachmentRepository repository, AttachmentModel attachment) async {
    final attachments = await repository.getAttachments(
      courseId: attachment.course,
      eventId: attachment.event,
      homeworkId: attachment.homework,
      resourceId: attachment.resource,
      forceRefresh: true,
    );
    return attachments.firstWhereOrNull((a) => a.id == attachment.id);
  }
}

@visibleForTesting
class AttachmentsMenuContent extends StatefulWidget {
  final List<AttachmentGroup> groups;

  const AttachmentsMenuContent({super.key, required this.groups});

  @override
  State<AttachmentsMenuContent> createState() => _AttachmentsMenuContentState();
}

class _AttachmentsMenuContentState extends State<AttachmentsMenuContent> {
  final Set<int> _downloading = {};

  Future<void> _download(AttachmentModel attachment) async {
    setState(() => _downloading.add(attachment.id));
    await AttachmentDownloads.download(context, attachment);
    if (!mounted) return;
    setState(() => _downloading.remove(attachment.id));
  }

  @override
  Widget build(BuildContext context) {
    return HeliumMenuContent(
      width: HeliumMenuContent.listWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          HeliumMenuTitle(title: AppLocalizations.of(context).attachmentsMenuTitle),
          if (widget.groups.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).attachmentsMenuEmptyMessage,
              style: AppStyles.standardBodyTextLight(context),
            ),
          ],
          for (final group in widget.groups) ...[
            if (group.heading case final heading?)
              HeliumMenuSectionHeader(title: heading.title, icon: heading.icon, iconColor: heading.iconColor)
            else
              const SizedBox(height: 8),
            for (final attachment in group.attachments) _buildAttachmentRow(context, attachment),
          ],
        ],
      ),
    );
  }

  Widget _buildAttachmentRow(BuildContext context, AttachmentModel attachment) {
    final isDownloading = _downloading.contains(attachment.id);
    return HeliumMenuItemRow(
      icon: Icons.insert_drive_file_outlined,
      title: attachment.title,
      onTap: isDownloading ? null : () => _download(attachment),
      action: HeliumIconButton(
        onPressed: () => _download(attachment),
        enabled: !isDownloading,
        icon: Icons.download_outlined,
        showTooltip: false,
        label: AppLocalizations.of(context).commonDownloadLabel,
        color: context.semanticColors.success,
      ),
    );
  }
}

/// A paperclip button with the attachment count that opens the attachments,
/// passing its own context as the menu's anchor.
class AttachmentsButton extends StatelessWidget {
  final int count;
  final void Function(BuildContext anchorContext) onPressed;

  const AttachmentsButton({super.key, required this.count, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (anchorContext) => HeliumIconButton(
        onPressed: () => onPressed(anchorContext),
        icon: Icons.attachment,
        count: count,
        label: AppLocalizations.of(context).attachmentsShowTooltip,
        color: context.semanticColors.success,
      ),
    );
  }
}
