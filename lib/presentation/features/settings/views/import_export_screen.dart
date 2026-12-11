import 'dart:async';
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:collection/collection.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:heliumapp/config/analytics_event.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/analytics_service.dart';
import 'package:heliumapp/core/api_url.dart';
import 'package:heliumapp/core/dio_client.dart';
import 'package:heliumapp/core/dio_error_mapper.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/core/web_url.dart';
import 'package:heliumapp/data/models/auth/user_settings_model.dart';
import 'package:heliumapp/data/models/dropdown_item_model.dart';
import 'package:heliumapp/data/models/planner/course_group_model.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_bloc.dart';
import 'package:heliumapp/presentation/features/auth/bloc/auth_event.dart';
import 'package:heliumapp/presentation/features/courses/bloc/course_bloc.dart';
import 'package:heliumapp/presentation/features/settings/import_summary.dart';
import 'package:heliumapp/presentation/features/settings/share_scope.dart';
import 'package:heliumapp/presentation/features/shared/bloc/info/info_bloc.dart';
import 'package:heliumapp/presentation/features/shared/bloc/info/info_state.dart';
import 'package:heliumapp/presentation/ui/components/helium_dropdown.dart';
import 'package:heliumapp/presentation/ui/components/helium_elevated_button.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/feedback/info_container.dart';
import 'package:heliumapp/presentation/ui/layout/helium_full_screen_scroll_view.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/responsive_helpers.dart';
import 'package:heliumapp/utils/snack_bar_helpers.dart';
import 'package:heliumapp/utils/storage_helpers.dart';
import 'package:heliumapp/utils/url_helpers.dart';
import 'package:logging/logging.dart';

final _log = Logger('presentation.settings');

class ImportExportScreen extends StatefulWidget {
  final UserSettingsModel userSettings;
  final void Function(String route)? onNavigateRequested;
  final VoidCallback? onActionStarted;
  final VoidCallback? onCompleted;
  final VoidCallback? onFailed;

  const ImportExportScreen({
    super.key,
    required this.userSettings,
    this.onNavigateRequested,
    this.onActionStarted,
    this.onCompleted,
    this.onFailed,
  });

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  final DioClient _dioClient = DioClient();

  String? _selectedFileName;
  Uint8List? _selectedFileBytes;
  String? _importedFileName;
  bool _isImporting = false;
  bool _isExporting = false;
  _ExportFormat _exportFormat = _ExportFormat.heliumFile;
  ShareScope? _exportScope;
  ShareableSchedule? _shareableSchedule;
  bool _isImportingExample = false;

  // Populated only while a file is selected — the target picker's options.
  List<CourseGroupModel> _courseGroups = [];
  List<CourseModel> _courses = [];
  _ImportTarget? _selectedTarget;
  bool _isLoadingTargets = false;

  bool get _selectedIsIcs => _isIcsFileName(_importedFileName);

  @override
  Widget build(BuildContext context) {
    return HeliumFullScreenScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InfoContainer(
              text: AppLocalizations.of(context).importExportInfo,
              trailing: HeliumIconButton(
                icon: Icons.menu_book_outlined,
                backgroundColor: context.colorScheme.onSurfaceVariant,
                label: AppLocalizations.of(context).settingsLearnMoreLabel,
                onPressed: () =>
                    UrlHelpers.launchWebUrl(WebUrl.supportImportExportUrl, source: OutboundLinkSource.helpArticle),
              ),
            ),
          ),
          _buildImportSection(context),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          _buildExportSection(context),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          _buildExampleScheduleSection(context),
          const SizedBox(height: AppConstants.pageBottomInset),
        ],
      ),
    );
  }

  Widget _buildImportSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context).importExportImportTitle, style: AppStyles.featureText(context)),
        const SizedBox(height: 8),
        Text(
          AppLocalizations.of(context).importExportImportDescription,
          style: AppStyles.standardBodyTextLight(context),
        ),
        const SizedBox(height: AppConstants.itemGap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  decoration: BoxDecoration(
                    color: context.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(10.0),
                    border: Border.all(color: context.colorScheme.outline.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.insert_drive_file_outlined,
                        color: context.colorScheme.onSurface.withValues(alpha: 0.5),
                        size: Responsive.getIconSize(context, mobile: 18, tablet: 20, desktop: 22),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _selectedFileName ?? AppLocalizations.of(context).importExportNoFileSelectedLabel,
                          style: AppStyles.standardBodyTextLight(context).copyWith(
                            color: _selectedFileName != null
                                ? context.colorScheme.onSurface
                                : context.colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppConstants.itemGap),
              HeliumElevatedButton(
                onPressed: _openFileChooser,
                buttonText: AppLocalizations.of(context).importExportChooseButton,
                icon: Icons.folder_open_outlined,
                fullWidth: false,
              ),
            ],
          ),
        ),
        if (_selectedFileBytes != null) _buildTargetPicker(context),
        const SizedBox(height: AppConstants.itemGap),
        HeliumElevatedButton(
          onPressed: _importData,
          buttonText: AppLocalizations.of(context).importExportImportButton,
          icon: Icons.upload_outlined,
          isLoading: _isImporting,
          enabled: _selectedFileBytes != null && !_isImporting && !_isLoadingTargets && _selectedTarget != null,
        ),
      ],
    );
  }

  Widget _buildTargetPicker(BuildContext context) {
    final items = _buildTargetItems(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      // The same field while loading (disabled, a spinner for its arrow), so the
      // layout doesn't shift when the destinations arrive.
      child: HeliumDropdown<_ImportTarget>(
        key: ValueKey((_selectedFileName, _isLoadingTargets)),
        label: AppLocalizations.of(context).importExportDestinationLabel,
        hint: AppLocalizations.of(context).importExportDestinationHint,
        isLoading: _isLoadingTargets,
        initialValue: items.firstWhereOrNull((item) => !item.isDivider && item.value == _selectedTarget),
        items: items,
        onChanged: _isLoadingTargets
            ? null
            : (item) {
                final target = item?.value;
                if (target == null) return;
                setState(() => _selectedTarget = target);
              },
      ),
    );
  }

  List<DropdownItemModel<_ImportTarget>> _buildTargetItems(BuildContext context) {
    if (!_selectedIsIcs) return _buildCourseGroupTargetItems(context);

    final items = <DropdownItemModel<_ImportTarget>>[];

    for (var i = 0; i < _courseGroups.length; i++) {
      final group = _courseGroups[i];
      if (i > 0) items.add(DropdownItemModel(id: items.length, isDivider: true));
      items.add(
        DropdownItemModel(
          id: items.length,
          value: _ImportTarget(_TargetKind.header, group.id),
          label: group.title,
          isHeader: true,
        ),
      );
      items.add(
        DropdownItemModel(
          id: items.length,
          value: _ImportTarget(_TargetKind.newCourse, group.id),
          label: AppLocalizations.of(context).importExportCreateClassOption,
          iconData: Icons.add,
          isIndented: true,
        ),
      );
      for (final course in _courses.where((c) => c.courseGroup == group.id)) {
        items.add(
          DropdownItemModel(
            id: items.length,
            value: _ImportTarget(_TargetKind.existingCourse, course.id),
            label: course.title,
            isIndented: true,
          ),
        );
      }
    }

    // Offset "Import as Events" from the class groups above.
    if (_courseGroups.isNotEmpty) items.add(DropdownItemModel(id: items.length, isDivider: true));

    items.add(
      DropdownItemModel(
        id: items.length,
        value: const _ImportTarget(_TargetKind.events),
        label: AppLocalizations.of(context).importExportImportAsEventsOption,
        iconData: AppConstants.eventIcon,
      ),
    );

    return items;
  }

  List<DropdownItemModel<_ImportTarget>> _buildCourseGroupTargetItems(BuildContext context) {
    final items = <DropdownItemModel<_ImportTarget>>[
      DropdownItemModel(
        id: 0,
        value: const _ImportTarget(_TargetKind.newCourseGroups),
        label: AppLocalizations.of(context).importExportCreateCourseGroupsOption,
        iconData: Icons.add,
      ),
    ];

    if (_courseGroups.isNotEmpty) items.add(DropdownItemModel(id: items.length, isDivider: true));

    for (final group in _courseGroups) {
      items.add(
        DropdownItemModel(
          id: items.length,
          value: _ImportTarget(_TargetKind.existingCourseGroup, group.id),
          label: group.title,
        ),
      );
    }

    return items;
  }

  Widget _buildExportSection(BuildContext context) {
    final scopeItems = _shareableSchedule?.pickerItems ?? const <DropdownItemModel<ShareScope>>[];
    final exportItems = _buildExportItems(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context).importExportExportTitle, style: AppStyles.featureText(context)),
        const SizedBox(height: 8),
        Text(
          AppLocalizations.of(context).importExportExportDescription,
          style: AppStyles.standardBodyTextLight(context),
        ),
        const SizedBox(height: AppConstants.itemGap),
        HeliumDropdown<_ExportFormat>(
          label: AppLocalizations.of(context).importExportExportAsLabel,
          initialValue: exportItems.firstWhereOrNull((item) => item.value == _exportFormat),
          items: exportItems,
          onChanged: (item) {
            final format = item?.value;
            if (format == null) return;
            setState(() => _exportFormat = format);
            if (format == _ExportFormat.sharedFile && _shareableSchedule == null) {
              unawaited(_loadShareableSchedule());
            }
          },
        ),
        if (_exportFormat == _ExportFormat.sharedFile) ...[
          const SizedBox(height: AppConstants.itemGap),
          HeliumDropdown<ShareScope>(
            label: AppLocalizations.of(context).shareScopeLabel,
            initialValue: scopeItems.firstWhereOrNull((item) => !item.isDivider && item.value == _exportScope),
            items: scopeItems,
            onChanged: scopeItems.isEmpty ? null : (item) => setState(() => _exportScope = item?.value ?? _exportScope),
          ),
        ],
        const SizedBox(height: AppConstants.itemGap),
        HeliumElevatedButton(
          onPressed: _exportData,
          buttonText: AppLocalizations.of(context).importExportExportButton,
          icon: Icons.download_outlined,
          isLoading: _isExporting,
          enabled: !_isExporting && (_exportFormat != _ExportFormat.sharedFile || _exportScope != null),
        ),
      ],
    );
  }

  List<DropdownItemModel<_ExportFormat>> _buildExportItems(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return [
      DropdownItemModel(id: 0, value: _ExportFormat.heliumFile, label: l10n.importExportHeliumFileOption),
      DropdownItemModel(id: 1, value: _ExportFormat.sharedFile, label: l10n.importExportSharedFileOption),
      DropdownItemModel(id: 2, label: l10n.importExportCalendarHeader, isHeader: true),
      DropdownItemModel(
        id: 3,
        value: _ExportFormat.everything,
        label: l10n.importExportCalendarEverythingOption,
        isIndented: true,
      ),
      DropdownItemModel(
        id: 4,
        value: _ExportFormat.assignments,
        label: l10n.importExportCalendarAssignmentsOption,
        isIndented: true,
      ),
      DropdownItemModel(
        id: 5,
        value: _ExportFormat.classSchedules,
        label: l10n.importExportCalendarClassSchedulesOption,
        isIndented: true,
      ),
      DropdownItemModel(
        id: 6,
        value: _ExportFormat.events,
        label: l10n.importExportCalendarEventsOption,
        isIndented: true,
      ),
    ];
  }

  Widget _buildExampleScheduleSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context).importExportExampleTitle, style: AppStyles.featureText(context)),
        const SizedBox(height: 8),
        Text(
          AppLocalizations.of(context).importExportExampleDescription,
          style: AppStyles.standardBodyTextLight(context),
        ),
        const SizedBox(height: AppConstants.itemGap),
        HeliumElevatedButton(
          onPressed: _importExampleSchedule,
          buttonText: AppLocalizations.of(context).importExportReimportExampleButton,
          icon: Icons.restore_outlined,
          isLoading: _isImportingExample,
          enabled: !_isImportingExample && !widget.userSettings.showGettingStarted,
        ),
      ],
    );
  }

  Future<void> _openFileChooser() async {
    // BasePageScreenState gates render on InfoLoaded, so this read is safe.
    final info = (context.read<InfoBloc>().state as InfoLoaded).info;
    final result = await HeliumStorage.pickFiles(
      maxUploadSize: info.maxUploadSize,
      allowMultiple: false,
      allowedExtensions: info.importFileTypes,
    );

    if (!mounted) return;

    for (final error in result.errors) {
      SnackBarHelper.show(context, error.displayMessage, type: SnackType.error);
    }

    if (result.cancelled || result.files.isEmpty) return;

    final file = result.files.first;
    final isArchive = file.name.toLowerCase().endsWith('.zip');
    final importedFileName = isArchive ? _archivedFileName(file.bytes) : file.name;
    final isIcs = _isIcsFileName(importedFileName);
    final contentError = isArchive
        ? null
        : isIcs
        ? _validateIcsFile(file.bytes)
        : _validateJsonFile(file.bytes);
    if (contentError != null) {
      SnackBarHelper.show(context, contentError, type: SnackType.error);
      return;
    }

    setState(() {
      _selectedFileName = file.name;
      _selectedFileBytes = file.bytes;
      _importedFileName = importedFileName;
      // A JSON file imports its own groups unless another destination is chosen.
      _selectedTarget = isIcs ? null : const _ImportTarget(_TargetKind.newCourseGroups);
      _courseGroups = [];
      _courses = [];
    });

    await _loadImportTargets();
  }

  bool _isIcsFileName(String? name) => name?.toLowerCase().endsWith('.ics') ?? false;

  String? _archivedFileName(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      return null;
    }
    final names = archive.files
        .where((entry) => entry.isFile)
        .map((entry) => entry.name)
        .where((name) => !name.startsWith('__MACOSX/') && !name.split('/').last.startsWith('._'))
        .toList();
    return names.length == 1 ? names.single : null;
  }

  String? _validateJsonFile(Uint8List bytes) {
    final Object? decoded;
    try {
      var text = utf8.decode(bytes);
      if (text.isNotEmpty && text.codeUnitAt(0) == 0xFEFF) {
        text = text.substring(1);
      }
      decoded = jsonDecode(text);
    } catch (_) {
      return AppLocalizations.of(context).importExportInvalidJsonError;
    }
    if (decoded is! Map) {
      return AppLocalizations.of(context).importExportInvalidHeliumFileError;
    }
    return null;
  }

  String? _validateIcsFile(Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    if (!text.contains('BEGIN:VCALENDAR')) {
      return AppLocalizations.of(context).importExportInvalidCalendarError;
    }
    return null;
  }

  Future<void> _loadShareableSchedule() async {
    if (!mounted) return;
    try {
      final schedule = await ShareableSchedule.load(context);
      if (!mounted) return;
      setState(() {
        _shareableSchedule = schedule;
        _exportScope ??= schedule.pickerItems.firstWhereOrNull((item) => !item.isDivider)?.value;
      });
    } on HeliumException catch (e) {
      _log.warning('Failed to load shareable classes: ${e.runtimeType} code=${e.code}');
      if (!mounted) return;
      SnackBarHelper.show(
        context,
        AppLocalizations.of(context).importExportLoadClassesFailedMessage,
        type: SnackType.error,
        onReload: _loadShareableSchedule,
      );
    }
  }

  Future<void> _loadImportTargets() async {
    if (!mounted) return;
    setState(() {
      _isLoadingTargets = true;
    });

    try {
      final repository = context.read<CourseBloc>().courseRepository;
      final groups = await repository.getCourseGroups(shownOnCalendar: true);
      // Only an `.ics` destination can be a class.
      final courses = _selectedIsIcs ? await repository.getCourses(shownOnCalendar: true) : <CourseModel>[];

      if (!mounted) return;

      setState(() {
        _courseGroups = groups;
        _courses = courses;
        // With no class groups to import into, Events is the only `.ics` destination.
        if (_selectedIsIcs) {
          _selectedTarget = _courseGroups.isEmpty ? const _ImportTarget(_TargetKind.events) : null;
        }
        _isLoadingTargets = false;
      });
    } on HeliumException catch (e) {
      _log.warning('Failed to load import targets: ${e.runtimeType} code=${e.code}');
      _failImportTargetsLoad();
    } catch (e) {
      _log.severe('Failed to load import targets.', e);
      _failImportTargetsLoad();
    }
  }

  void _failImportTargetsLoad() {
    if (!mounted) return;
    setState(() {
      _isLoadingTargets = false;
    });
    SnackBarHelper.show(
      context,
      AppLocalizations.of(context).importExportLoadClassesFailedMessage,
      type: SnackType.error,
      onReload: _loadImportTargets,
    );
  }

  Future<void> _importData() async {
    if (_selectedFileBytes == null || _selectedFileName == null) return;
    final isIcs = _selectedIsIcs;
    final target = _selectedTarget;
    if (target == null) return;

    setState(() {
      _isImporting = true;
    });
    widget.onActionStarted?.call();

    try {
      final formMap = <String, dynamic>{
        'file[]': MultipartFile.fromBytes(_selectedFileBytes!, filename: _selectedFileName!),
      };
      if (isIcs) {
        formMap.addAll(_targetFields(target));
      }

      final response = await _dioClient.dio.post(
        isIcs ? ApiUrl.importExportImportIcsUrl : ApiUrl.importExportImportUrl,
        data: FormData.fromMap(formMap),
        queryParameters: target.kind == _TargetKind.existingCourseGroup ? {'course_group': target.id} : null,
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final summary = ImportSummary.fromCounts(response.data as Map<String, dynamic>);

        // The API answers 200 with zero counts when it recognized nothing.
        if (summary.importedNothing) {
          SnackBarHelper.show(
            context,
            AppLocalizations.of(context).importExportNothingToImportMessage,
            type: SnackType.error,
          );
          return;
        }

        await _dioClient.cacheService.invalidateAll();

        if (mounted) {
          context.read<AuthBloc>().add(RefreshScheduleDataEvent());
          unawaited(
            AnalyticsService().logEvent(
              name: AnalyticsEvent.importComplete,
              parameters: {'category': AnalyticsCategory.featureInteraction.value},
            ),
          );
          SnackBarHelper.show(context, summary.message, seconds: 7, useRootMessenger: true);
          widget.onNavigateRequested?.call(AppRoute.coursesScreen);
        }
      } else {
        SnackBarHelper.show(context, AppLocalizations.of(context).importExportFailedMessage, type: SnackType.error);
      }
    } on DioException catch (e, s) {
      DioErrorMapper.map(e, s);
      if (mounted) {
        SnackBarHelper.show(
          context,
          DioErrorMapper.clientErrorMessage(e) ?? AppLocalizations.of(context).importExportFileFailedMessage,
          type: SnackType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
        });
        widget.onCompleted?.call();
      }
    }
  }

  Map<String, dynamic> _targetFields(_ImportTarget target) {
    switch (target.kind) {
      case _TargetKind.newCourse:
        return {'target_type': 'new_course', 'course_group': target.id};
      case _TargetKind.existingCourse:
        return {'target_type': 'course', 'course': target.id};
      case _TargetKind.events:
      case _TargetKind.header:
        return {'target_type': 'events'};
      case _TargetKind.newCourseGroups:
      case _TargetKind.existingCourseGroup:
        return {};
    }
  }

  Future<void> _exportData() async {
    setState(() {
      _isExporting = true;
    });
    widget.onActionStarted?.call();

    final format = _exportFormat;
    final calendar = format.calendar;
    final isShared = format == _ExportFormat.sharedFile;
    try {
      final response = await _dioClient.dio.get<Uint8List>(
        isShared
            ? ApiUrl.importExportExportSharedUrl
            : calendar == null
            ? ApiUrl.importExportExportUrl
            : ApiUrl.importExportExportIcsUrl,
        queryParameters: isShared
            ? _exportScope!.queryParameters
            : calendar == null
            ? null
            : {'calendar': calendar},
        options: _dioClient.cacheService.noCacheOptions().copyWith(responseType: ResponseType.bytes),
      );

      if (!mounted) return;

      if (response.statusCode == 200 && response.data != null) {
        unawaited(
          AnalyticsService().logEvent(
            name: AnalyticsEvent.exportTrigger,
            parameters: {'category': AnalyticsCategory.featureInteraction.value, 'format': format.name},
          ),
        );
        final contentDisposition = response.headers.value('content-disposition');
        String filename = isShared
            ? 'Helium_shared.json'
            : calendar == null
            ? 'Helium_backup.json'
            : 'Helium.ics';
        if (contentDisposition != null) {
          final match = RegExp(r'filename=(.+)').firstMatch(contentDisposition);
          if (match != null) {
            filename = match.group(1)!;
          }
        }

        final result = await HeliumStorage.downloadBytes(response.data!, filename);

        if (mounted && !result.cancelled) {
          if (result.saved) {
            SnackBarHelper.show(context, AppLocalizations.of(context).importExportDownloadedMessage(filename));
          } else {
            SnackBarHelper.show(
              context,
              result.errorMessage ?? AppLocalizations.of(context).importExportNothingExportedMessage,
              type: SnackType.error,
            );
          }
        }
      } else {
        SnackBarHelper.show(
          context,
          AppLocalizations.of(context).importExportExportFailedMessage,
          type: SnackType.error,
        );
      }
    } on DioException catch (e, s) {
      DioErrorMapper.map(e, s);
      if (mounted) {
        SnackBarHelper.show(
          context,
          AppLocalizations.of(context).importExportExportFailedMessage,
          type: SnackType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
        widget.onCompleted?.call();
      }
    }
  }

  Future<void> _importExampleSchedule() async {
    setState(() {
      _isImportingExample = true;
    });
    widget.onActionStarted?.call();

    try {
      final response = await _dioClient.dio.post(ApiUrl.importExportExampleScheduleUrl);

      if (!mounted) return;

      if (response.statusCode == 204) {
        await _dioClient.cacheService.invalidateAll();
        // Warm the settings cache so the router's auth-redirect read is a hit,
        // not a post-redirect cold fetch that stalls the outgoing screen.
        await _dioClient.getSettings(forceRefresh: true);
        if (!mounted) return;
        if (mounted) {
          unawaited(
            AnalyticsService().logEvent(
              name: AnalyticsEvent.exampleScheduleImport,
              parameters: {'category': AnalyticsCategory.onboarding.value},
            ),
          );
          unawaited(AnalyticsService().setUserProperty(name: 'onboarding_complete', value: 'false'));
          context.read<AuthBloc>().add(FetchProfileEvent());
          context.read<AuthBloc>().add(RefreshScheduleDataEvent());
          SnackBarHelper.show(
            context,
            AppLocalizations.of(context).importExportExampleImportedMessage,
            useRootMessenger: true,
          );
          widget.onNavigateRequested?.call(AppRoute.coursesScreen);
        }
      } else {
        SnackBarHelper.show(
          context,
          AppLocalizations.of(context).importExportExampleFailedMessage,
          type: SnackType.error,
        );
      }
    } on DioException catch (e, s) {
      DioErrorMapper.map(e, s);
      if (mounted) {
        SnackBarHelper.show(
          context,
          DioErrorMapper.clientErrorMessage(e) ?? AppLocalizations.of(context).importExportExampleFailedMessage,
          type: SnackType.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImportingExample = false;
        });
        widget.onCompleted?.call();
      }
    }
  }
}

enum _ExportFormat {
  heliumFile(null),
  sharedFile(null),
  everything('all'),
  assignments('homework'),
  classSchedules('courseschedules'),
  events('events');

  const _ExportFormat(this.calendar);

  final String? calendar;
}

/// Where an import lands. An `.ics` goes to a class or Events (`header` is a non-selectable
/// group label in the picker); a JSON file's classes go to new groups or an existing one.
enum _TargetKind { header, newCourse, existingCourse, events, newCourseGroups, existingCourseGroup }

/// A picker destination. `id` is a course-group id for `newCourse`/`header`/
/// `existingCourseGroup`, a course id for `existingCourse`, and null otherwise.
class _ImportTarget {
  final _TargetKind kind;
  final int? id;

  const _ImportTarget(this.kind, [this.id]);

  @override
  bool operator ==(Object other) => other is _ImportTarget && other.kind == kind && other.id == id;

  @override
  int get hashCode => Object.hash(kind, id);
}
