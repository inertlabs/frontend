import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:heliumapp/data/models/planner/resource_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_text.dart';
import 'package:heliumapp/presentation/ui/components/hover_tap_target.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/data/models/planner/event_model.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/data/models/planner/planner_item_base_model.dart';
import 'package:heliumapp/utils/planner_helper.dart';

/// Row of meta indicators (linked note, resources, attachments, reminders) for
/// a [PlannerItemBaseModel]; shared by the planner tooltip and todos grid.
class PlannerItemMetaRow extends StatelessWidget {
  final PlannerItemBaseModel plannerItem;
  final UserSettingsModel userSettings;
  final TextStyle countTextStyle;
  final double iconSize;
  final double groupGap;
  final double leadingInset;
  final VoidCallback? onOpenInNotebook;

  final int pulledThroughAttachmentCount;

  final void Function(BuildContext anchorContext)? onOpenAttachments;

  final List<ResourceModel> resources;

  /// Cap on rendered entries; null renders all. Defaults to 3 for the todos
  /// grid's fixed-width cell; the planner tooltip passes null.
  final int? maxEntries;

  final bool showReminders;
  final bool showRecurrence;

  const PlannerItemMetaRow({
    super.key,
    required this.plannerItem,
    required this.userSettings,
    required this.countTextStyle,
    this.iconSize = 14,
    this.groupGap = 12,
    this.leadingInset = 0,
    this.onOpenInNotebook,
    this.pulledThroughAttachmentCount = 0,
    this.onOpenAttachments,
    this.resources = const [],
    this.maxEntries = 3,
    this.showReminders = true,
    this.showRecurrence = true,
  });

  static bool hasAny(
    PlannerItemBaseModel plannerItem, {
    int pulledThroughAttachmentCount = 0,
    int resourceCount = 0,
    bool includeReminders = true,
    bool includeRecurrence = true,
  }) {
    if (_linkedNoteId(plannerItem) != null) return true;
    if (includeRecurrence && PlannerHelper.isRepeatingItem(plannerItem)) return true;
    if (plannerItem is HomeworkModel && resourceCount > 0) return true;
    if (plannerItem.attachments.isNotEmpty) return true;
    if (pulledThroughAttachmentCount > 0) return true;
    if (includeReminders && plannerItem.reminders.isNotEmpty) return true;
    return false;
  }

  static int attachmentCountOf(PlannerItemBaseModel plannerItem, int pulledThroughAttachmentCount) =>
      plannerItem.attachments.length + pulledThroughAttachmentCount;

  static int resourceCountOf(PlannerItemBaseModel plannerItem, List<ResourceModel> resources) =>
      plannerItem is HomeworkModel ? resources.length : 0;

  static int? _linkedNoteId(PlannerItemBaseModel plannerItem) {
    if (plannerItem is HomeworkModel && plannerItem.notes.isNotEmpty) {
      return plannerItem.notes.first.id;
    }
    if (plannerItem is EventModel && plannerItem.notes.isNotEmpty) {
      return plannerItem.notes.first.id;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final item = plannerItem;
    final entries = <_MetaEntry>[];

    if (_linkedNoteId(item) != null) {
      entries.add(
        _MetaEntry.iconOnly(
          icon: Icons.library_books_outlined,
          color: context.colorScheme.primary,
          action: onOpenInNotebook == null
              ? null
              : (onTap: (_) => onOpenInNotebook!(), tooltip: AppLocalizations.of(context).notesOpenInNotebookButton),
        ),
      );
    }

    if (showRecurrence && PlannerHelper.isRepeatingItem(item)) {
      entries.add(_MetaEntry.iconOnly(icon: Icons.repeat, color: context.colorScheme.primary.withValues(alpha: 0.9)));
    }

    final attachmentCount = attachmentCountOf(item, pulledThroughAttachmentCount);
    if (attachmentCount > 0) {
      entries.add(
        _MetaEntry.count(
          icon: Icons.attachment,
          count: attachmentCount,
          color: context.semanticColors.success.withValues(alpha: 0.9),
          action: onOpenAttachments == null
              ? null
              : (onTap: onOpenAttachments!, tooltip: AppLocalizations.of(context).attachmentsShowTooltip),
        ),
      );
    }

    final resourceCount = resourceCountOf(item, resources);
    if (resourceCount > 0) {
      entries.add(
        _MetaEntry.count(
          icon: Icons.book_outlined,
          count: resourceCount,
          color: userSettings.resourceColor.withValues(alpha: 0.9),
        ),
      );
    }

    if (showReminders && item.reminders.isNotEmpty) {
      entries.add(
        _MetaEntry.count(
          icon: Icons.notifications_outlined,
          count: item.reminders.length,
          color: context.colorScheme.primary.withValues(alpha: 0.9),
        ),
      );
    }

    final visible = maxEntries == null ? entries : entries.take(maxEntries!).toList();
    final sizes = [for (final entry in visible) _visualSizeOf(context, entry)];
    final overhangs = [
      for (var i = 0; i < visible.length; i++)
        visible[i].action == null ? 0.0 : HoverTapTarget.overhangOf(context, sizes[i].width),
    ];

    final children = <Widget>[];
    for (var i = 0; i < visible.length; i++) {
      final spaceBefore = i == 0 ? leadingInset : math.max(groupGap, overhangs[i - 1] + overhangs[i]);
      final spacer = spaceBefore - overhangs[i] - (i == 0 ? 0 : overhangs[i - 1]);
      if (spacer > 0) children.add(SizedBox(width: spacer));
      final verticalOverhang = visible[i].action == null ? 0.0 : HoverTapTarget.overhangOf(context, sizes[i].height);
      children.add(
        _buildEntry(
          visible[i],
          hitPadding: EdgeInsets.fromLTRB(overhangs[i], verticalOverhang, overhangs[i], verticalOverhang),
        ),
      );
    }

    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }

  Size _visualSizeOf(BuildContext context, _MetaEntry entry) {
    if (entry.count == null) return Size.square(iconSize);
    final countSize = HeliumText.measure(
      '${entry.count}',
      countTextStyle,
      MediaQuery.textScalerOf(context),
      textDirection: Directionality.of(context),
    );
    return Size(iconSize + 4 + countSize.width, math.max(iconSize, countSize.height));
  }

  Widget _buildEntry(_MetaEntry entry, {required EdgeInsets hitPadding}) {
    final iconWidget = Icon(entry.icon, size: iconSize, color: entry.color);
    final visual = entry.count == null
        ? iconWidget
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              iconWidget,
              const SizedBox(width: 4),
              Text('${entry.count}', style: countTextStyle.copyWith(color: entry.color)),
            ],
          );

    final action = entry.action;
    if (action == null) return visual;

    return HoverTapTarget(
      onTap: action.onTap,
      color: entry.color,
      tooltip: action.tooltip,
      hitPadding: hitPadding,
      child: visual,
    );
  }
}

typedef _MetaAction = ({void Function(BuildContext anchorContext) onTap, String tooltip});

class _MetaEntry {
  final IconData icon;
  final int? count;
  final Color color;
  final _MetaAction? action;

  _MetaEntry.count({required this.icon, required int this.count, required this.color, this.action});

  _MetaEntry.iconOnly({required this.icon, required this.color, this.action}) : count = null;
}
