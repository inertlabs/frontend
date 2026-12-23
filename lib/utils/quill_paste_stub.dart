/// No-op stub used on non-web platforms.
/// On native (iOS/Android), the platform handles clipboard natively — no
/// browser event interception needed.
void Function()? registerQuillClipboardListeners({
  required bool Function() isEditorFocused,
  required ({String html, String plain})? Function({required bool cut}) onCopy,
  required void Function(String? html, String? plainText) onPaste,
}) => null;

/// No-op stub used on non-web platforms, where the platform's own menu keeps
/// the selection.
void Function()? registerRightClickSelectionGuard({required bool Function() isEditorFocused}) => null;
