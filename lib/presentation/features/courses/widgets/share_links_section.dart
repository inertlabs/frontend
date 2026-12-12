import 'dart:async';

import 'package:collection/collection.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/analytics_service.dart';
import 'package:heliumapp/core/api_url.dart';
import 'package:heliumapp/core/dio_client.dart';
import 'package:heliumapp/core/dio_error_mapper.dart';
import 'package:heliumapp/core/web_url.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/data/models/planner/category_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/settings/share_scope.dart';
import 'package:heliumapp/presentation/features/settings/share_summary.dart';
import 'package:heliumapp/presentation/features/settings/widgets/share_summary_card.dart';
import 'package:heliumapp/presentation/ui/components/copy_link_button.dart';
import 'package:heliumapp/presentation/ui/components/helium_dropdown.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/feedback/confirm_action_dialog.dart';
import 'package:heliumapp/presentation/ui/feedback/info_container.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';

typedef _ShareLink = ({String shareToken, bool shareEnabled});

class ShareLinksSection extends StatefulWidget {
  final ShareableSchedule? schedule;
  final List<CategoryModel> categories;
  final ShareScope initialScope;
  final VoidCallback? onSharingChanged;

  const ShareLinksSection({
    super.key,
    required this.schedule,
    required this.categories,
    required this.initialScope,
    this.onSharingChanged,
  });

  @override
  State<ShareLinksSection> createState() => _ShareLinksSectionState();
}

class _ShareLinksSectionState extends State<ShareLinksSection> {
  final DioClient _dioClient = DioClient();

  final Map<ShareScope, _ShareLink> _changedShareLinks = {};
  late ShareScope _scope;
  bool _isUpdating = false;
  bool _isRotating = false;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = widget.schedule?.pickerItems ?? const <DropdownItemModel<ShareScope>>[];
    final shareLink = _shareLinkFor(_scope);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoContainer(
          text: l10n.shareInfo,
          trailing: HeliumIconButton(
            icon: Icons.menu_book_outlined,
            backgroundColor: context.colorScheme.onSurfaceVariant,
            label: l10n.settingsLearnMoreLabel,
            onPressed: () => UrlHelpers.launchWebUrl(WebUrl.supportSharingUrl, source: OutboundLinkSource.helpArticle),
          ),
        ),
        const SizedBox(height: AppConstants.itemGap),
        HeliumDropdown<ShareScope>(
          label: l10n.shareScopeLabel,
          initialValue: items.firstWhereOrNull((item) => !item.isDivider && item.value == _scope),
          items: items,
          onChanged: items.isEmpty ? null : (item) => setState(() => _scope = item?.value ?? _scope),
        ),
        if (widget.schedule case final schedule?) ...[
          const SizedBox(height: AppConstants.itemGap),
          ShareSummaryCard(
            summary: ShareSummary.fromSchedule(schedule, widget.categories, _scope),
            trailing: _buildSharingSwitch(context, shareLink),
          ),
        ],
        const SizedBox(height: AppConstants.itemGap),
        _buildShareLink(context, shareLink, shareLink?.shareEnabled ?? false),
      ],
    );
  }

  Widget _buildSharingSwitch(BuildContext context, _ShareLink? shareLink) {
    final isReady = shareLink != null;

    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: 8),
          Text(AppLocalizations.of(context).shareEnabledLabel, style: AppStyles.formLabel(context)),
          const SizedBox(width: 4),
          Switch.adaptive(
            value: shareLink?.shareEnabled ?? false,
            activeTrackColor: context.colorScheme.primary,
            onChanged: !isReady || _isUpdating || _isRotating ? null : (enabled) => _setSharing(_scope, enabled),
          ),
        ],
      ),
    );
  }

  Widget _buildShareLink(BuildContext context, _ShareLink? shareLink, bool isShared) {
    final enabled = isShared && !_isUpdating && !_isRotating;

    return Row(
      spacing: AppConstants.itemGap,
      children: [
        Expanded(
          child: CopyLinkButton(
            url: shareLink == null ? null : WebUrl.shareUrl(shareLink.shareToken),
            copiedMessage: AppLocalizations.of(context).shareLinkCopiedMessage,
            enabled: enabled,
          ),
        ),
        Expanded(
          child: HeliumElevatedButton(
            onPressed: () => _rotate(_scope),
            icon: Icons.autorenew,
            buttonText: AppLocalizations.of(context).securityRotateButton,
            isLoading: _isRotating,
            enabled: enabled,
          ),
        ),
      ],
    );
  }

  _ShareLink? _shareLinkFor(ShareScope scope) {
    if (_changedShareLinks[scope] case final changed?) return changed;
    final schedule = widget.schedule;
    if (scope.courseGroupId case final courseGroupId?) {
      final group = schedule?.courseGroups.firstWhereOrNull((group) => group.id == courseGroupId);
      return group == null ? null : (shareToken: group.shareToken, shareEnabled: group.shareEnabled);
    }
    final course = schedule?.courses.firstWhereOrNull((course) => course.id == scope.courseId);
    return course == null ? null : (shareToken: course.shareToken, shareEnabled: course.shareEnabled);
  }

  String _detailUrl(ShareScope scope) => switch (scope.courseGroupId) {
    final courseGroupId? => ApiUrl.plannerCourseGroupsDetailsUrl(courseGroupId),
    null => ApiUrl.plannerCourseGroupsCoursesDetailsUrl(_courseGroupOf(scope), scope.courseId!),
  };

  String _rotateUrl(ShareScope scope) => switch (scope.courseGroupId) {
    final courseGroupId? => ApiUrl.plannerCourseGroupsRotateShareTokenUrl(courseGroupId),
    null => ApiUrl.plannerCourseGroupsCoursesRotateShareTokenUrl(_courseGroupOf(scope), scope.courseId!),
  };

  int _courseGroupOf(ShareScope scope) =>
      widget.schedule!.courses.firstWhere((course) => course.id == scope.courseId).courseGroup;

  Future<void> _setSharing(ShareScope scope, bool enabled) async {
    setState(() => _isUpdating = true);
    try {
      final response = await _dioClient.dio.patch(_detailUrl(scope), data: {'share_enabled': enabled});
      await _dioClient.cacheService.invalidateAll();
      if (!mounted) return;
      _replaceShareLink(scope, response.data['share_token'], response.data['share_enabled']);
      widget.onSharingChanged?.call();
      if (enabled) {
        unawaited(
          AnalyticsService().logEvent(
            name: AnalyticsEvent.shareLinkEnable,
            parameters: {
              'category': AnalyticsCategory.featureInteraction.value,
              'scope': scope.queryParameters.keys.single,
            },
          ),
        );
        unawaited(AnalyticsService().setUserProperty(name: 'uses_sharing', value: 'true'));
      }
    } on DioException catch (e, s) {
      DioErrorMapper.map(e, s);
      if (!mounted) return;
      _showError(e, AppLocalizations.of(context).shareFailedMessage);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _rotate(ShareScope scope) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmActionDialog(
      context: context,
      title: l10n.shareRotateTitle,
      message: l10n.shareRotateMessage,
      actionText: l10n.securityRotateButton,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      icon: Icons.warning_amber,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isRotating = true);
    try {
      final response = await _dioClient.dio.post(_rotateUrl(scope));
      await _dioClient.cacheService.invalidateAll();
      if (!mounted) return;
      _replaceShareLink(scope, response.data['share_token'], _shareLinkFor(scope)!.shareEnabled);
      SnackBarHelper.show(context, l10n.commonRotatedMessage);
    } on DioException catch (e, s) {
      DioErrorMapper.map(e, s);
      if (!mounted) return;
      _showError(e, AppLocalizations.of(context).shareFailedMessage);
    } finally {
      if (mounted) setState(() => _isRotating = false);
    }
  }

  void _replaceShareLink(ShareScope scope, String shareToken, bool shareEnabled) {
    setState(() => _changedShareLinks[scope] = (shareToken: shareToken, shareEnabled: shareEnabled));
  }

  void _showError(DioException e, String fallback) {
    SnackBarHelper.show(context, DioErrorMapper.clientErrorMessage(e) ?? fallback, type: SnackType.error);
  }
}
