import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/analytics_service.dart';
import 'package:heliumapp/core/api_url.dart';
import 'package:heliumapp/core/dio_error_mapper.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/core/web_url.dart';
import 'package:heliumapp/data/models/auth/user_model.dart';
import 'package:heliumapp/data/models/base_model.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/data/models/importexport/shared_schedule_model.dart';
import 'package:heliumapp/data/models/planner/course_group_model.dart';
import 'package:heliumapp/data/models/planner/request/course_group_request_model.dart';
import 'package:heliumapp/data/models/planner/resource_group_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/core/views/base_page_screen_state.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_bloc.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_event.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_state.dart';
import 'package:heliumapp/presentation/features/courses/bloc/course_bloc.dart';
import 'package:heliumapp/presentation/features/resources/bloc/resource_bloc.dart';
import 'package:heliumapp/presentation/features/settings/import_summary.dart';
import 'package:heliumapp/presentation/features/settings/share_summary.dart';
import 'package:heliumapp/presentation/features/settings/widgets/share_summary_card.dart';
import 'package:heliumapp/presentation/ui/components/account_email_field.dart';
import 'package:heliumapp/presentation/ui/components/helium_dropdown.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/presentation/ui/feedback/empty_card.dart';
import 'package:heliumapp/presentation/ui/feedback/error_card.dart';
import 'package:heliumapp/presentation/ui/feedback/loading_indicator.dart';
import 'package:heliumapp/presentation/ui/layout/responsive_center_card.dart';
import 'package:heliumapp/presentation/ui/layout/unauthenticated_scaffold.dart';
import 'package:heliumapp/utils/app_assets.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/grade_helpers.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';
import 'package:logging/logging.dart';

final _log = Logger('presentation.settings');

/// Where a signed-in user previews a share link and copies what it shares into
/// their account.
class ShareScreen extends StatefulWidget {
  final String shareToken;

  const ShareScreen({super.key, required this.shareToken});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends BasePageScreenState<ShareScreen> {
  @override
  String get screenTitle => AppLocalizations.of(context).shareTitle;

  @override
  bool get isAuthenticatedScreen => false;

  UserModel? _user;
  SharedScheduleModel? _schedule;
  List<CourseGroupModel> _courseGroups = [];
  CourseGroupModel? _selectedCourseGroup;
  List<ResourceGroupModel> _resourceGroups = [];
  ResourceGroupModel? _selectedResourceGroup;
  bool _skipResources = false;
  bool _isUnavailable = false;
  bool _isPreviewOpenLogged = false;

  @override
  void initState() {
    super.initState();

    // The BLoC context is not ready until after initState
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _fetchScreenData();
    });
  }

  @override
  List<BlocListener<dynamic, dynamic>> buildListeners(BuildContext context) {
    return [
      BlocListener<AuthBloc, AuthState>(
        listenWhen: (_, current) => current is AuthLoggedOut,
        listener: (context, _) =>
            context.go(NextRoute.carry(AppRoute.signinScreen, '${AppRoute.shareScreen}/${widget.shareToken}')),
      ),
    ];
  }

  @override
  Widget buildScaffold(BuildContext context) {
    return UnauthenticatedScaffold(
      alignTopOnMobile: true,
      fillHeightOnMobile: _showsStatus,
      child: buildMainArea(context),
    );
  }

  bool get _showsStatus => _isUnavailable || screenError != null || _user == null || _schedule == null;

  @override
  Widget buildMainArea(BuildContext context) {
    return Column(
      children: [
        SizedBox(height: AppConstants.centerCardSectionGap - ResponsiveCenterCard.contentInsetOf(context)),

        Center(child: Image.asset(AppAssets.logoImagePath, height: 90.0)),

        const SizedBox(height: AppConstants.centerCardSectionGap),

        const Divider(height: 1),

        const SizedBox(height: AppConstants.centerCardSectionGap),

        if (_showsStatus && Responsive.isMobile(context))
          Expanded(
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: _buildState(context)),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppConstants.centerCardStateAreaMinHeight),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: _buildState(context)),
            ),
          ),
      ],
    );
  }

  List<Widget> _buildState(BuildContext context) {
    final user = _user;
    final schedule = _schedule;

    if (_isUnavailable) {
      return [
        EmptyCard(
          icon: Icons.link_off,
          title: AppLocalizations.of(context).shareUnavailableTitle,
          message: AppLocalizations.of(context).shareUnavailableMessage,
          expanded: false,
          action: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: HeliumElevatedButton(
              buttonText: MaterialLocalizations.of(context).closeButtonLabel,
              onPressed: _close,
            ),
          ),
        ),
      ];
    } else if (screenError != null) {
      return [
        ErrorCard(
          message: screenError!,
          source: 'share_screen',
          onReload: _fetchScreenData,
          onClose: _close,
          expanded: false,
          supportUrl: WebUrl.supportSharingUrl,
        ),
      ];
    } else if (user == null || schedule == null) {
      return [
        const LoadingIndicator(expanded: false),
        const SizedBox(height: AppConstants.centerCardSectionGap - AppConstants.containerContentInset),
      ];
    }
    return _buildPreview(context, user, schedule);
  }

  void _close() => context.go(AppRoute.plannerScreen);

  List<Widget> _buildPreview(BuildContext context, UserModel user, SharedScheduleModel schedule) {
    final l10n = AppLocalizations.of(context);

    return [
      Text(
        l10n.shareRequestMessage(schedule.sharesCourseGroup ? 'group' : 'class'),
        style: AppStyles.headingText(context),
        textAlign: TextAlign.center,
      ),

      const SizedBox(height: 16),

      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          children: [
            AccountEmailField(email: user.email, oauthProviders: user.oauthProviders),

            const SizedBox(height: 4),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: isSubmitting ? null : _switchAccount,
                  child: Text(
                    l10n.connectSwitchAccountButton,
                    style: AppStyles.standardBodyText(context).copyWith(color: context.colorScheme.primary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),

      const SizedBox(height: AppConstants.itemGap),

      SizedBox(
        width: double.infinity,
        child: ShareSummaryCard(summary: ShareSummary.fromShared(schedule)),
      ),

      if (!schedule.sharesCourseGroup) ...[
        const SizedBox(height: AppConstants.itemGap),
        _buildDestinationPicker(context, schedule.courses.first),
      ],

      if (schedule.numResources > 0) ...[
        const SizedBox(height: AppConstants.itemGap),
        _buildResourceGroupPicker(context),
      ],

      const SizedBox(height: AppConstants.centerCardSectionGap),

      HeliumElevatedButton(
        buttonText: l10n.importExportImportButton,
        icon: Icons.upload_outlined,
        isLoading: isSubmitting,
        enabled: !isSubmitting,
        onPressed: _import,
      ),

      const SizedBox(height: AppConstants.itemGap),

      Row(
        children: [
          Expanded(
            child: HeliumElevatedButton(
              buttonText: MaterialLocalizations.of(context).cancelButtonLabel,
              backgroundColor: context.colorScheme.outline,
              enabled: !isSubmitting,
              onPressed: () => context.go(AppRoute.plannerScreen),
            ),
          ),
          const SizedBox(width: AppConstants.itemGap),
          Expanded(
            child: HeliumElevatedButton(
              buttonText: l10n.shareLearnMoreButton,
              icon: Icons.menu_book_outlined,
              backgroundColor: context.colorScheme.outline,
              onPressed: () =>
                  UrlHelpers.launchWebUrl(WebUrl.supportSharingUrl, source: OutboundLinkSource.helpArticle),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _buildDestinationPicker(BuildContext context, SharedCourseModel course) {
    final l10n = AppLocalizations.of(context);
    final selected = _selectedCourseGroup;
    final gradeScale = course.gradeScale;
    final usesGroupGradeScale =
        selected != null && gradeScale != null && !GradeHelper.isCompatibleGradeScale(gradeScale, selected.gradeScale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildGroupPicker<CourseGroupModel>(
          label: l10n.shareCourseGroupLabel,
          createLabel: l10n.shareNewGroupOption,
          groups: _courseGroups,
          selected: selected,
          onChanged: (group) => setState(() => _selectedCourseGroup = group),
        ),
        if (usesGroupGradeScale) ...[
          const SizedBox(height: 8),
          Text(l10n.shareGroupGradeScaleMessage, style: AppStyles.smallSecondaryText(context)),
        ],
      ],
    );
  }

  Widget _buildResourceGroupPicker(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return _buildGroupPicker<ResourceGroupModel>(
      label: l10n.shareResourceGroupLabel,
      createLabel: l10n.shareCreateResourceGroupsOption,
      skipLabel: l10n.shareSkipResourcesOption,
      isSkipped: _skipResources,
      groups: _resourceGroups,
      selected: _selectedResourceGroup,
      onChanged: (group) => setState(() {
        _skipResources = false;
        _selectedResourceGroup = group;
      }),
      onSkip: () => setState(() {
        _skipResources = true;
        _selectedResourceGroup = null;
      }),
    );
  }

  Widget _buildGroupPicker<T extends BaseTitledModel>({
    required String label,
    required String createLabel,
    String? skipLabel,
    bool isSkipped = false,
    required List<T> groups,
    required T? selected,
    required ValueChanged<T?> onChanged,
    VoidCallback? onSkip,
  }) {
    final createItem = DropdownItemModel<T>(id: -1, label: createLabel, iconData: Icons.add);
    final skipItem = skipLabel == null
        ? null
        : DropdownItemModel<T>(id: -2, label: skipLabel, iconData: Icons.block_outlined);
    final items = [
      createItem,
      ?skipItem,
      for (final group in groups) DropdownItemModel<T>(id: group.id, value: group, label: group.title),
    ];
    return HeliumDropdown<T>(
      label: label,
      initialValue: isSkipped
          ? skipItem
          : selected == null
          ? createItem
          : items.firstWhere((item) => item.value == selected),
      items: items,
      onChanged: isSubmitting
          ? null
          : (item) {
              if (skipItem != null && item?.id == skipItem.id) {
                onSkip!();
              } else {
                onChanged(item?.value);
              }
            },
    );
  }

  Future<void> _fetchScreenData() async {
    setState(() {
      screenError = null;
      _isUnavailable = false;
      _schedule = null;
    });

    try {
      final results = await Future.wait([
        context.read<AuthBloc>().authRepository.getUser(),
        context.read<CourseBloc>().courseRepository.getCourseGroups(shownOnCalendar: true),
        context.read<ResourceBloc>().resourceRepository.getResourceGroups(),
        dioClient.dio.get(
          ApiUrl.importExportSharePreviewUrl(widget.shareToken),
          options: dioClient.cacheService.noCacheOptions(),
        ),
      ]);
      if (!mounted) return;

      final schedule = SharedScheduleModel.fromJson((results[3] as Response).data);
      setState(() {
        _user = results[0] as UserModel;
        _courseGroups = results[1] as List<CourseGroupModel>;
        _resourceGroups = results[2] as List<ResourceGroupModel>;
        _schedule = schedule;
      });
      _logPreviewOpen(schedule.scope);
    } on DioException catch (e, s) {
      final error = DioErrorMapper.map(e, s);
      if (!mounted) return;
      setState(() {
        if (error is NotFoundException) {
          _isUnavailable = true;
        } else {
          screenError = error.displayMessage;
        }
      });
    } on HeliumException catch (e) {
      _log.warning('Failed to load a share: ${e.runtimeType} code=${e.code}');
      if (!mounted) return;
      setState(() => screenError = e.displayMessage);
    }
  }

  void _logPreviewOpen(String scope) {
    if (_isPreviewOpenLogged) return;
    _isPreviewOpenLogged = true;
    unawaited(
      AnalyticsService().logEvent(
        name: AnalyticsEvent.sharePreviewOpen,
        parameters: {'category': AnalyticsCategory.featureInteraction.value, 'scope': scope},
      ),
    );
  }

  Future<void> _import() async {
    final schedule = _schedule!;
    setState(() => isSubmitting = true);

    int? createdCourseGroupId;
    try {
      int? courseGroupId;
      if (!schedule.sharesCourseGroup) {
        courseGroupId = _selectedCourseGroup?.id;
        if (courseGroupId == null) {
          createdCourseGroupId = await _createCourseGroupFor(schedule.courses.first);
          courseGroupId = createdCourseGroupId;
        }
      }

      final response = await dioClient.dio.post(
        ApiUrl.importExportShareImportUrl(widget.shareToken),
        queryParameters: {
          'course_group': ?courseGroupId,
          'resource_group': ?_selectedResourceGroup?.id,
          if (_skipResources) 'include_resources': 'false',
        },
      );
      if (!mounted) return;

      await dioClient.cacheService.invalidateAll();
      if (!mounted) return;

      context.read<AuthBloc>().add(RefreshScheduleDataEvent());
      unawaited(
        AnalyticsService().logEvent(
          name: AnalyticsEvent.shareImport,
          parameters: {'category': AnalyticsCategory.featureInteraction.value, 'scope': schedule.scope},
        ),
      );
      unawaited(AnalyticsService().setUserProperty(name: 'uses_sharing_import', value: 'true'));
      SnackBarHelper.show(
        context,
        ImportSummary.fromCounts(response.data as Map<String, dynamic>).message,
        seconds: 7,
        useRootMessenger: true,
      );
      context.go(AppRoute.coursesScreen);
    } on DioException catch (e, s) {
      final error = DioErrorMapper.map(e, s);
      if (!DioErrorMapper.mayStillFinish(e)) await _discardCourseGroup(createdCourseGroupId);
      _failImport(DioErrorMapper.clientErrorMessage(e), unavailable: error is NotFoundException);
    } on HeliumException catch (e) {
      _log.warning('Failed to import a share: ${e.runtimeType} code=${e.code}');
      await _discardCourseGroup(createdCourseGroupId);
      _failImport(e.displayMessage);
    }
  }

  Future<int> _createCourseGroupFor(SharedCourseModel course) async {
    final group = await context.read<CourseBloc>().courseRepository.createCourseGroup(
      CourseGroupRequestModel(
        title: course.title,
        startDate: course.startDate,
        endDate: course.endDate,
        shownOnCalendar: true,
        gradeScale: course.hasCustomGradeScale ? course.gradeScale : null,
        gradeScaleTemplate: course.gradeScaleTemplate,
      ),
    );
    return group.id;
  }

  Future<void> _discardCourseGroup(int? courseGroupId) async {
    if (courseGroupId == null || !mounted) return;
    try {
      await context.read<CourseBloc>().courseRepository.deleteCourseGroup(courseGroupId);
    } on HeliumException catch (e) {
      _log.warning('Failed to remove the group made for a share: ${e.runtimeType} code=${e.code}');
    }
  }

  void _failImport(String? message, {bool unavailable = false}) {
    if (!mounted) return;
    setState(() {
      isSubmitting = false;
      _isUnavailable = unavailable;
    });
    if (!unavailable) {
      SnackBarHelper.show(
        context,
        message ?? AppLocalizations.of(context).importExportFailedMessage,
        type: SnackType.error,
      );
    }
  }

  void _switchAccount() {
    setState(() {
      isSubmitting = true;
    });

    context.read<AuthBloc>().add(LogoutEvent());
  }
}
