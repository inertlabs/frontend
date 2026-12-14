class BuildConfig {
  BuildConfig._();

  /// A build for store and marketing screenshots (`--dart-define=SCREENSHOTS=true`).
  static const isScreenshotBuild = bool.fromEnvironment('SCREENSHOTS');
}
