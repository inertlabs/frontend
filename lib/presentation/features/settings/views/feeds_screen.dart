import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/api_url.dart';
import 'package:heliumapp/core/web_url.dart';
import 'package:heliumapp/data/models/auth/private_feed_model.dart';
import 'package:heliumapp/data/models/auth/user_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_bloc.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_event.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_state.dart';
import 'package:heliumapp/presentation/ui/components/copy_link_button.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/layout/helium_full_screen_scroll_view.dart';
import 'package:heliumapp/presentation/ui/feedback/confirm_action_dialog.dart';
import 'package:heliumapp/presentation/ui/feedback/info_container.dart';
import 'package:heliumapp/presentation/ui/feedback/warning_container.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';

class FeedsScreen extends StatefulWidget {
  final UserModel user;

  const FeedsScreen({super.key, required this.user});

  @override
  State<FeedsScreen> createState() => _FeedsScreenState();
}

class _FeedsScreenState extends State<FeedsScreen> {
  bool _isUpdating = false;
  bool _isRotating = false;

  PrivateFeedModel? get _feedUrls {
    final slug = widget.user.settings.privateSlug;
    return slug != null
        ? PrivateFeedModel(
            eventsPrivateUrl: '${ApiUrl.baseUrl}/feed/private/$slug/events.ics',
            homeworkPrivateUrl: '${ApiUrl.baseUrl}/feed/private/$slug/homework.ics',
            courseSchedulesPrivateUrl: '${ApiUrl.baseUrl}/feed/private/$slug/courseschedules.ics',
            allPrivateUrl: '${ApiUrl.baseUrl}/feed/private/$slug/all.ics',
          )
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final feedUrls = _feedUrls;
    final isEnabled = feedUrls != null;

    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is! AuthProfileFetched && state is! AuthError) return;
        final wasRotating = _isRotating;
        setState(() {
          _isUpdating = false;
          _isRotating = false;
        });
        if (state is AuthError) {
          SnackBarHelper.show(context, state.message!, type: SnackType.error);
        } else if (wasRotating) {
          SnackBarHelper.show(context, AppLocalizations.of(context).commonRotatedMessage);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InfoContainer(
              text: AppLocalizations.of(context).feedsInfo,
              trailing: HeliumIconButton(
                icon: Icons.menu_book_outlined,
                backgroundColor: context.colorScheme.onSurfaceVariant,
                label: AppLocalizations.of(context).settingsLearnMoreLabel,
                onPressed: () =>
                    UrlHelpers.launchWebUrl(WebUrl.supportFeedsUrl, source: OutboundLinkSource.helpArticle),
              ),
            ),
          ),
          Expanded(
            child: HeliumFullScreenScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WarningContainer(
                    text: AppLocalizations.of(context).feedsSecretWarning,
                    icon: Icons.privacy_tip_outlined,
                  ),

                  const SizedBox(height: AppConstants.itemGap),

                  Align(alignment: AlignmentDirectional.centerEnd, child: _buildFeedsSwitch(isEnabled)),

                  const SizedBox(height: AppConstants.itemGap),

                  _buildFeedCard(
                    context: context,
                    icon: Icons.calendar_month_outlined,
                    color: context.colorScheme.primary,
                    url: feedUrls?.allPrivateUrl,
                    label: AppLocalizations.of(context).feedsEverythingLabel,
                  ),

                  _buildFeedCard(
                    context: context,
                    icon: AppConstants.assignmentIcon,
                    color: PlannerTypeColors.homework,
                    url: feedUrls?.homeworkPrivateUrl,
                    label: AppLocalizations.of(context).feedsAssignmentsLabel,
                  ),

                  _buildFeedCard(
                    context: context,
                    icon: AppConstants.courseScheduleIcon,
                    color: PlannerTypeColors.classSchedules,
                    url: feedUrls?.courseSchedulesPrivateUrl,
                    label: AppLocalizations.of(context).feedsClassSchedulesLabel,
                  ),

                  _buildFeedCard(
                    context: context,
                    icon: AppConstants.eventIcon,
                    color: widget.user.settings.eventsColor,
                    url: feedUrls?.eventsPrivateUrl,
                    label: AppLocalizations.of(context).feedsEventsLabel,
                  ),

                  HeliumElevatedButton(
                    icon: Icons.autorenew,
                    buttonText: AppLocalizations.of(context).securityRotateButton,
                    isLoading: _isRotating,
                    enabled: isEnabled && !_isUpdating,
                    onPressed: _rotateFeeds,
                  ),

                  const SizedBox(height: AppConstants.pageBottomInset),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedsSwitch(bool isEnabled) {
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(AppLocalizations.of(context).feedsEnabledLabel, style: AppStyles.formLabel(context)),
          const SizedBox(width: 4),
          Switch.adaptive(
            value: isEnabled,
            activeTrackColor: context.colorScheme.primary,
            onChanged: _isUpdating || _isRotating ? null : _setFeedsEnabled,
          ),
        ],
      ),
    );
  }

  Widget _buildFeedCard({
    required BuildContext context,
    required IconData icon,
    required Color color,
    required String? url,
    required String label,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.containerContentInset),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12.0),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Icon(
                icon,
                color: color,
                size: Responsive.getIconSize(context, mobile: 24, tablet: 26, desktop: 28),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: AppStyles.featureText(
                  context,
                ).copyWith(fontSize: Responsive.getFontSize(context, slimMobile: 15, mobile: 18, desktop: 19)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            CopyLinkButton(
              url: url,
              copiedMessage: AppLocalizations.of(context).feedsLinkCopiedMessage,
              color: color,
              enabled: !_isUpdating && !_isRotating,
            ),
          ],
        ),
      ),
    );
  }

  void _setFeedsEnabled(bool enabled) {
    setState(() => _isUpdating = true);
    context.read<AuthBloc>().add(enabled ? EnablePrivateFeedsEvent() : DisablePrivateFeedsEvent());
  }

  Future<void> _rotateFeeds() async {
    final confirmed = await showConfirmActionDialog(
      context: context,
      title: AppLocalizations.of(context).feedsRotateTitle,
      message: AppLocalizations.of(context).feedsRotateMessage,
      actionText: AppLocalizations.of(context).securityRotateButton,
      cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      icon: Icons.warning_amber,
    );
    if (!confirmed || !mounted) return;
    setState(() => _isRotating = true);
    context.read<AuthBloc>().add(RotatePrivateFeedsEvent());
  }
}
