// ignore_for_file: depend_on_referenced_packages

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/agenda_widget_service.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';
import 'package:heliumapp/utils/color_helpers.dart';

/// Writes the constants the iOS and Android native code shares with the app,
/// read from the app's own Dart values, so the two can't drift:
///
/// * `ios/Runner/HeliumShared.swift` (the Runner and HeliumWidget targets)
/// * `android/app/src/main/kotlin/com/heliumedu/heliumapp/HeliumShared.kt`
/// * `android/app/src/main/res/values{,-night}/agenda_widget_theme_colors.xml`,
///   the theme colors with the muted and completed alphas applied, so the
///   widget's day and night resources carry them
///
/// Runs under `flutter test`, since the theme's colors come from
/// [ColorScheme.fromSeed], which needs the Flutter engine. Files are written
/// under the `NATIVE_CONSTANTS_OUT` directory, the repo root by default.
///
/// Usage: flutter test bin/generate_native_constants.dart
const _generator = 'frontend/bin/generate_native_constants.dart';
const _swiftPath = 'ios/Runner/HeliumShared.swift';
const _kotlinPath = 'android/app/src/main/kotlin/com/heliumedu/heliumapp/HeliumShared.kt';
const _lightColorsPath = 'android/app/src/main/res/values/agenda_widget_theme_colors.xml';
const _darkColorsPath = 'android/app/src/main/res/values-night/agenda_widget_theme_colors.xml';
const _sources = 'AppTheme, AppStyles, HeliumColors, AppConstants and AgendaWidgetService';

void main() {
  test('generate native constants', () {
    final outDir = Platform.environment['NATIVE_CONSTANTS_OUT'] ?? '.';
    final light = AppTheme.lightColorScheme;
    final dark = AppTheme.darkColorScheme;

    _write(outDir, _swiftPath, _swift(light, dark));
    _write(outDir, _kotlinPath, _kotlin());
    _write(outDir, _lightColorsPath, _colorsXml(light));
    _write(outDir, _darkColorsPath, _colorsXml(dark));
  });
}

void _write(String outDir, String path, String contents) {
  File('$outDir/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(contents);
}

String _rgb(Color color) => (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

String _argb(Color color, double alpha) =>
    '#${(alpha * 255).round().toRadixString(16).padLeft(2, '0')}${_rgb(color).toLowerCase()}';

String _swiftPalette(String name, ColorScheme scheme) =>
    '''
  enum $name {
    static let primary: UInt32 = 0x${_rgb(scheme.primary)}
    static let surface: UInt32 = 0x${_rgb(scheme.surface)}
    static let onSurface: UInt32 = 0x${_rgb(scheme.onSurface)}
    static let error: UInt32 = 0x${_rgb(scheme.error)}
  }''';

String _swift(ColorScheme light, ColorScheme dark) =>
    '''
// AUTO-GENERATED — DO NOT EDIT.
// Written from the app's $_sources by:
//   $_generator

enum HeliumAppGroup {
  static let id = "${AgendaWidgetService.appGroupId}"
  static let agendaSnapshotKey = "${AgendaWidgetService.snapshotKey}"
  static let agendaSnapshotVersion = ${AgendaWidgetService.snapshotVersion}
  static let agendaWidgetKind = "${AgendaWidgetService.iosName}"
  static let agendaMaxShownOverdue = ${AgendaWidgetService.maxShownOverdue}
}

enum HeliumWidgetLinks {
  static let scheme = "${AgendaWidgetService.urlScheme}"
  static let completeHost = "${AgendaWidgetService.completeHost}"
  static let completeKeyParameter = "${AgendaWidgetService.completeKeyParameter}"
  static let completeCompletedParameter = "${AgendaWidgetService.completeCompletedParameter}"
}

enum HeliumNative {
  static let channelName = "${AppConstants.nativeChannelName}"
}

enum HeliumTheme {
${_swiftPalette('Light', light)}
${_swiftPalette('Dark', dark)}
  static let mutedTextAlpha = ${AppStyles.mutedTextAlpha}
  static let completedAlpha = ${AppStyles.completedAlpha}
  static let blackTextLuminance = ${HeliumColors.blackTextLuminance}
}
''';

String _kotlin() =>
    '''
// AUTO-GENERATED — DO NOT EDIT.
// Written from the app's $_sources by:
//   $_generator

package com.heliumedu.heliumapp

object HeliumShared {
    const val NATIVE_CHANNEL_NAME = "${AppConstants.nativeChannelName}"
    const val AGENDA_SNAPSHOT_KEY = "${AgendaWidgetService.snapshotKey}"
    const val AGENDA_SNAPSHOT_VERSION = ${AgendaWidgetService.snapshotVersion}
    const val AGENDA_MAX_SHOWN_OVERDUE = ${AgendaWidgetService.maxShownOverdue}
    const val WIDGET_URL_SCHEME = "${AgendaWidgetService.urlScheme}"
    const val WIDGET_COMPLETE_HOST = "${AgendaWidgetService.completeHost}"
    const val WIDGET_COMPLETE_KEY_PARAMETER = "${AgendaWidgetService.completeKeyParameter}"
    const val WIDGET_COMPLETE_COMPLETED_PARAMETER = "${AgendaWidgetService.completeCompletedParameter}"
    const val COMPLETED_ALPHA = ${AppStyles.completedAlpha}f
    const val BLACK_TEXT_LUMINANCE = ${HeliumColors.blackTextLuminance}f
}
''';

String _colorsXml(ColorScheme scheme) =>
    '''
<?xml version="1.0" encoding="utf-8"?>
<!-- AUTO-GENERATED — DO NOT EDIT.
     Written from the app's $_sources by:
       $_generator -->
<resources>
    <color name="agenda_widget_surface">#${_rgb(scheme.surface).toLowerCase()}</color>
    <color name="agenda_widget_on_surface">#${_rgb(scheme.onSurface).toLowerCase()}</color>
    <color name="agenda_widget_on_surface_muted">${_argb(scheme.onSurface, AppStyles.mutedTextAlpha)}</color>
    <color name="agenda_widget_on_surface_completed">${_argb(scheme.onSurface, AppStyles.completedAlpha)}</color>
    <color name="agenda_widget_on_surface_muted_completed">${_argb(scheme.onSurface, AppStyles.mutedTextAlpha * AppStyles.completedAlpha)}</color>
    <color name="agenda_widget_error">#${_rgb(scheme.error).toLowerCase()}</color>
</resources>
''';
