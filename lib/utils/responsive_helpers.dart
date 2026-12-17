import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ResponsiveBreakpoints {
  static const double narrowMobile = 360;

  static const double slimMobile = 390;

  static const double wideMobile = 500;

  static const double mobile = 600;

  static const double narrowTablet = 700;

  static const double tablet = 1024;

  /// Desktop: 1024px+
  /// (no upper limit needed)

  static const double compactDialogHeight = 410.0;
}

enum DeviceType { mobile, tablet, desktop }

class Responsive {
  static bool isIOSPlatform() => defaultTargetPlatform == TargetPlatform.iOS;

  static bool isAndroidPlatform() => defaultTargetPlatform == TargetPlatform.android;

  static bool isMobile(BuildContext context) {
    return isMobileWidth(MediaQuery.of(context).size.width);
  }

  static bool isSlimMobile(BuildContext context) {
    return isSlimMobileWidth(MediaQuery.of(context).size.width);
  }

  static bool isNarrowMobile(BuildContext context) {
    return isNarrowMobileWidth(MediaQuery.of(context).size.width);
  }

  static bool isWideMobile(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= ResponsiveBreakpoints.wideMobile && width < ResponsiveBreakpoints.mobile;
  }

  static bool isNarrowTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= ResponsiveBreakpoints.mobile && width < ResponsiveBreakpoints.narrowTablet;
  }

  static bool isPhoneLandscape(BuildContext context) {
    return isPhoneLandscapeForSize(MediaQuery.of(context).size);
  }

  /// Returns true when compact/mobile layout should be used.
  /// This includes both mobile portrait and phone landscape orientations.
  static bool useCompactLayout(BuildContext context) {
    return useCompactLayoutForSize(MediaQuery.of(context).size);
  }

  static int defaultRowsPerPage(BuildContext context) => useCompactLayout(context) ? 10 : 25;

  static bool isPortraitTablet(BuildContext context) {
    return isPortraitTabletForSize(MediaQuery.of(context).size);
  }

  static bool isTablet(BuildContext context) {
    return isTabletWidth(MediaQuery.of(context).size.width);
  }

  static bool isDesktop(BuildContext context) {
    return isDesktopWidth(MediaQuery.of(context).size.width);
  }

  static bool isCompact(BuildContext context) {
    return isCompactWidth(MediaQuery.of(context).size.width);
  }

  static bool isMobileWidth(double width) {
    return width < ResponsiveBreakpoints.mobile;
  }

  static bool isSlimMobileWidth(double width) {
    return width < ResponsiveBreakpoints.slimMobile;
  }

  static bool isNarrowMobileWidth(double width) {
    return width < ResponsiveBreakpoints.narrowMobile;
  }

  static bool isTabletWidth(double width) {
    return width >= ResponsiveBreakpoints.mobile && width < ResponsiveBreakpoints.tablet;
  }

  static bool isDesktopWidth(double width) {
    return width >= ResponsiveBreakpoints.tablet;
  }

  static bool isCompactWidth(double width) {
    return width < 800;
  }

  static bool isPhoneLandscapeForSize(Size size) {
    return size.width >= ResponsiveBreakpoints.mobile && size.width < ResponsiveBreakpoints.tablet && size.height < 500;
  }

  static bool useCompactLayoutForSize(Size size) {
    return isMobileWidth(size.width) || isPhoneLandscapeForSize(size);
  }

  static bool isPortraitTabletForSize(Size size) {
    return size.width >= ResponsiveBreakpoints.mobile &&
        size.width <= ResponsiveBreakpoints.tablet &&
        size.height > size.width;
  }

  static int getColumnCountForWidth(double width, {required int mobile, required int tablet, required int desktop}) {
    final deviceType = getDeviceTypeFromSize(Size(width, 0));
    switch (deviceType) {
      case DeviceType.desktop:
        return desktop;
      case DeviceType.tablet:
        return tablet;
      case DeviceType.mobile:
        return mobile;
    }
  }

  static DeviceType getDeviceType(BuildContext context) {
    return getDeviceTypeFromSize(MediaQuery.of(context).size);
  }

  static DeviceType getDeviceTypeFromSize(Size size) {
    if (size.width >= ResponsiveBreakpoints.tablet) {
      return DeviceType.desktop;
    } else if (size.width >= ResponsiveBreakpoints.mobile) {
      return DeviceType.tablet;
    } else {
      return DeviceType.mobile;
    }
  }

  static double getIconSize(BuildContext context, {double? mobile, double? tablet, double? desktop}) {
    return getIconSizeForDeviceType(getDeviceType(context), mobile: mobile, tablet: tablet, desktop: desktop);
  }

  static double getIconSizeForDeviceType(DeviceType deviceType, {double? mobile, double? tablet, double? desktop}) {
    switch (deviceType) {
      case DeviceType.desktop:
        return desktop ?? 32.0;
      case DeviceType.tablet:
        return tablet ?? 28.0;
      case DeviceType.mobile:
        return mobile ?? 24.0;
    }
  }

  static double getFontSize(
    BuildContext context, {
    required double mobile,
    double? slimMobile,
    double? tablet,
    double? desktop,
  }) {
    return getFontSizeForSize(
      MediaQuery.of(context).size,
      mobile: mobile,
      slimMobile: slimMobile,
      tablet: tablet,
      desktop: desktop,
    );
  }

  static double getFontSizeForSize(
    Size size, {
    required double mobile,
    double? slimMobile,
    double? tablet,
    double? desktop,
  }) {
    if (slimMobile != null && isSlimMobileWidth(size.width)) {
      return slimMobile;
    }
    final deviceType = getDeviceTypeFromSize(size);
    switch (deviceType) {
      case DeviceType.desktop:
        return desktop ?? tablet ?? mobile;
      case DeviceType.tablet:
        return tablet ?? mobile;
      case DeviceType.mobile:
        return mobile;
    }
  }

  static double getResponsiveValue(BuildContext context, {required double mobile, double? tablet, double? desktop}) {
    final deviceType = getDeviceType(context);
    switch (deviceType) {
      case DeviceType.desktop:
        return desktop ?? tablet ?? mobile;
      case DeviceType.tablet:
        return tablet ?? mobile;
      case DeviceType.mobile:
        return mobile;
    }
  }

  /// Returns true when the available viewport height (after subtracting the
  /// keyboard and system padding) is at or below [ResponsiveBreakpoints.compactDialogHeight].
  /// Useful for collapsing optional vertical space inside dialogs on very
  /// small devices when the keyboard is open.
  static bool isCompactDialogHeight(BuildContext context) {
    final mq = MediaQuery.of(context);
    final availableHeight = mq.size.height - mq.viewInsets.bottom - mq.padding.top - mq.padding.bottom;
    return availableHeight <= ResponsiveBreakpoints.compactDialogHeight;
  }

  static double getDialogWidth(BuildContext context, {double fallback = 350}) {
    return getDialogWidthForSize(MediaQuery.of(context).size, fallback: fallback);
  }

  static double getDialogWidthForSize(Size size, {double fallback = 350}) {
    if (isMobileWidth(size.width)) {
      return size.width * 0.9;
    } else {
      return fallback;
    }
  }

  /// The device's bottom safe-area inset, e.g. the iOS home indicator. Zero
  /// where there is none (web, non-gesture Android). Use as bottom scroll
  /// padding when content flows past a disabled bottom `SafeArea`, so the last
  /// item rests above the indicator.
  static double bottomSafeAreaInset(BuildContext context) {
    return MediaQuery.of(context).viewPadding.bottom;
  }

  /// Padding for a bottom sheet's scrolling content: [padding] on every side,
  /// plus [bottomSafeAreaInset] so the last item rests above the home
  /// indicator while the scroll still flows beneath it. Popup menus strip the
  /// inset, so content shared with a desktop menu gets plain [padding] there.
  static EdgeInsets sheetContentPadding(BuildContext context, {double padding = 16}) {
    return EdgeInsets.fromLTRB(padding, padding, padding, padding + bottomSafeAreaInset(context));
  }
}
