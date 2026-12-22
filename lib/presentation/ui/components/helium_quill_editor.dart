import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_quill_delta_from_html/flutter_quill_delta_from_html.dart';
import 'package:heliumapp/utils/platform_behavior.dart';
import 'package:heliumapp/utils/quill_clipboard.dart';
import 'package:heliumapp/utils/quill_helpers.dart';
import 'package:heliumapp/utils/quill_html_sanitizers.dart';
import 'package:heliumapp/utils/quill_paste.dart';

/// Copy and paste keep a note's formatting, through [QuillClipboard]:
///
/// - **Outbound**: copy and cut, from the keyboard or the selection menu, put
///   both HTML and plain text on the clipboard. On web, the browser `copy`
///   and `cut` events (no clipboard-write permission) carry them.
/// - **Within the app**: a paste of Helium's own last copy, in this editor or
///   another, restores its formatting exactly.
/// - **Web inbound**: intercepts the browser `paste` event (no clipboard-read
///   permission) and converts clipboard HTML via [HtmlToDelta]. Elsewhere,
///   flutter_quill's own rich paste converts it.
///
/// It also works around flutter_quill where it falls short of a text field:
///
/// - **Selection menu**: shown as the system menu where the platform has one,
///   its items running Quill's own actions so Copy and Cut keep the formatting.
///   Rebuilds keep the same callbacks, so the menu stays open instead of
///   showing again, which a Mac answers by dismissing it. Cut and Copy show
///   only with something selected.
/// - **Triple-click**: selects the clicked paragraph.
/// - **Platform text**: flutter_quill tells the platform's text input about
///   its own edits (Undo, a list ended by Enter) only after it has seen an
///   on-screen keyboard or a raw key press; with neither, as on a Mac, later
///   typing would land off the end, so every edit is synced.
/// - **Drag offset**: flutter_quill sets it on a text drag but clears it only
///   after a handle drag, and shows no selection menu while it's set. Handles
///   sit in an overlay outside the editor, so pointers are counted app-wide.
class HeliumQuillEditor extends StatefulWidget {
  final QuillController controller;

  /// If provided, this focus node is used for both the editor and clipboard
  /// focus detection. If omitted, an internal focus node is created.
  final FocusNode? focusNode;
  final QuillEditorConfig config;

  /// Accessibility name for the editor, which flutter_quill leaves unnamed and
  /// unmarked as a text field.
  final String semanticsLabel;

  const HeliumQuillEditor({
    super.key,
    required this.controller,
    required this.semanticsLabel,
    this.focusNode,
    this.config = const QuillEditorConfig(),
  });

  @override
  State<HeliumQuillEditor> createState() => _HeliumQuillEditorState();
}

class _HeliumQuillEditorState extends State<HeliumQuillEditor> {
  late final FocusNode _ownFocusNode;
  late final ScrollController _scrollController;
  void Function()? _removeWebClipboardListeners;
  void Function()? _removeRightClickSelectionGuard;
  bool _lastPressWasRightClick = false;
  final _pointersDown = <int>{};
  int _consecutiveClicks = 0;
  PointerUpEvent? _lastClickRelease;
  final _editorKey = GlobalKey<QuillEditorState>();

  FocusNode get _effectiveFocusNode => widget.focusNode ?? _ownFocusNode;

  @override
  void initState() {
    super.initState();
    _ownFocusNode = FocusNode();
    _scrollController = ScrollController();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_trackPointer);
    widget.controller.addListener(_syncPlatformText);
    _removeWebClipboardListeners = registerQuillClipboardListeners(
      isEditorFocused: () => _effectiveFocusNode.hasFocus,
      onCopy: ({required cut}) => QuillClipboard.capture(widget.controller, cut: cut),
      onPaste: _handleWebPaste,
    );
    _removeRightClickSelectionGuard = registerRightClickSelectionGuard(
      isEditorFocused: () => _effectiveFocusNode.hasFocus,
    );
  }

  @override
  void didUpdateWidget(HeliumQuillEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncPlatformText);
      widget.controller.addListener(_syncPlatformText);
    }
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_trackPointer);
    widget.controller.removeListener(_syncPlatformText);
    _removeWebClipboardListeners?.call();
    _removeRightClickSelectionGuard?.call();
    _ownFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleWebPaste(String? html, String? plainText) {
    if (widget.controller.readOnly) return;
    final sel = widget.controller.selection;

    // The document listener fires whenever the editor has focus, which can precede the controller
    // having a selection. An empty document leaves only one place to put the text; anywhere else
    // would be a guess at where the caret belongs.
    if (!sel.isValid && !widget.controller.document.isEmpty()) return;

    final start = sel.isValid ? sel.start : 0;
    final len = sel.isValid ? sel.end - sel.start : 0;
    final end = start + len;

    if (QuillClipboard.pasteCopied(widget.controller, plainText, start: start, length: len)) {
      return;
    }

    // Cross-tab or external HTML paste. Skip the result if it contains only
    // whitespace/newlines (e.g., complex layout HTML with no text content)
    // and fall through to plain text.
    if (html != null) {
      try {
        final raw = HtmlToDelta().convert(sanitizeClipboardHtml(html));
        // Strip non-text embed ops — Quill has no renderer for embed types from
        // external sources (e.g. Google Docs checkboxes), which causes a fatal
        // render assertion. Text ops and their inline/block attributes are kept.
        final safeOps = raw.toList().where((op) => op.isInsert && op.data is String).toList();
        final delta = safeOps.fold(Delta(), (d, op) => d..push(op));
        final hasText = delta.toList().any(
          (op) => op.isInsert && op.data is String && (op.data as String).trim().isNotEmpty,
        );
        if (hasText) {
          widget.controller.replaceText(start, len, delta, TextSelection.collapsed(offset: end));
          return;
        }
      } catch (_) {
        // Conversion or insertion failed; fall through to plain text.
      }
    }

    // Plain text fallback.
    if (plainText != null) {
      widget.controller.replaceText(start, len, plainText, TextSelection.collapsed(offset: start + plainText.length));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: {
        if (!kIsWeb)
          CopySelectionTextIntent: CallbackAction<CopySelectionTextIntent>(
            onInvoke: (intent) => QuillClipboard.copy(widget.controller, cut: intent.collapseSelection),
          ),
      },
      child: Semantics(
        label: widget.semanticsLabel,
        textField: !widget.controller.readOnly,
        multiline: true,
        onTap: _effectiveFocusNode.requestFocus,
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: _dismissKeyboardOnDrag,
          child: Listener(
            onPointerDown: _recordPress,
            onPointerUp: _recordRelease,
            child: QuillEditor.basic(
              key: _editorKey,
              controller: widget.controller,
              focusNode: _effectiveFocusNode,
              scrollController: _scrollController,
              config: _effectiveConfig,
            ),
          ),
        ),
      ),
    );
  }

  QuillEditorConfig get _effectiveConfig {
    var config = widget.config.copyWith(onTapUp: _selectParagraphOnTripleClick);
    if (PlatformBehavior.usesCommandForNoteShortcuts) {
      config = config.copyWith(customShortcuts: {...heliumCommandNoteShortcuts, ...?config.customShortcuts});
    }
    if (!PlatformBehavior.unfocusesOnBackgroundTap) {
      config = config.copyWith(onTapOutside: (_, _) {});
    }
    if (PlatformBehavior.opensNoteLinksOnClick) {
      config = config.copyWith(customRecognizerBuilder: clickToOpenNoteLink);
    }
    if (!kIsWeb) {
      config = config.copyWith(contextMenuBuilder: _buildContextMenu);
    }
    return config;
  }

  void _recordPress(PointerDownEvent event) {
    _lastPressWasRightClick = event.buttons == kSecondaryMouseButton;
    final lastRelease = _lastClickRelease;
    final continuesClicks =
        event.kind == PointerDeviceKind.mouse &&
        event.buttons == kPrimaryMouseButton &&
        lastRelease != null &&
        event.timeStamp - lastRelease.timeStamp <= kDoubleTapTimeout &&
        (event.position - lastRelease.position).distance <= kDoubleTapSlop;
    _consecutiveClicks = continuesClicks ? _consecutiveClicks + 1 : 1;
  }

  void _recordRelease(PointerUpEvent event) => _lastClickRelease = event;

  bool _selectParagraphOnTripleClick(TapUpDetails details, TextPosition Function(Offset offset) positionAt) {
    if (_consecutiveClicks != 3) return false;
    final line = widget.controller.document.queryChild(positionAt(details.globalPosition).offset).node;
    if (line == null) return false;
    final start = line.documentOffset;
    widget.controller.updateSelection(
      TextSelection(baseOffset: start, extentOffset: start + line.length - 1),
      ChangeSource.local,
    );
    return true;
  }

  void _syncPlatformText() {
    final rawEditor = _editorKey.currentState?.editableTextKey.currentState;
    if (rawEditor is QuillRawEditorState) rawEditor.updateRemoteValueIfNeeded();
  }

  void _trackPointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _pointersDown.add(event.pointer);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointersDown.remove(event.pointer);
      if (_pointersDown.isEmpty) _editorKey.currentState?.dragOffsetNotifier?.value = null;
    }
  }

  /// Quill's own selection menu, with Copy and Cut keeping the formatting.
  Widget _buildContextMenu(BuildContext context, QuillRawEditorState state) {
    if (PlatformBehavior.opensNoteMenuOnRightClickOnly && !_lastPressWasRightClick) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => state.hideToolbar(!PlatformBehavior.showsNoteSelectionHandles),
      );
      return const SizedBox.shrink();
    }
    if (!PlatformBehavior.showsNoteSelectionHandles) {
      state.selectionOverlay?.setHandlesVisible(false);
    }
    final hasSelection = !state.textEditingValue.selection.isCollapsed;
    final buttonItems = [
      for (final item in state.contextMenuButtonItems)
        if (hasSelection || (item.type != ContextMenuButtonType.copy && item.type != ContextMenuButtonType.cut))
          switch (item.type) {
            ContextMenuButtonType.copy => item.copyWith(onPressed: () => _copyFromMenu(state, cut: false)),
            ContextMenuButtonType.cut => item.copyWith(onPressed: () => _copyFromMenu(state, cut: true)),
            _ => item,
          },
    ];
    if (!state.widget.config.readOnly && SystemContextMenu.isSupported(context)) {
      return _SystemNoteMenu(
        anchor: _selectionRect(state),
        buttonItems: buttonItems,
        onSystemHide: () => state.hideToolbar(!PlatformBehavior.showsNoteSelectionHandles),
      );
    }
    return TextFieldTapRegion(
      child: AdaptiveTextSelectionToolbar.buttonItems(buttonItems: buttonItems, anchors: state.contextMenuAnchors),
    );
  }

  Rect _selectionRect(QuillRawEditorState state) {
    final selection = state.textEditingValue.selection;
    final editor = state.renderEditor;
    return TextSelectionToolbarAnchors.getSelectionRect(
      editor,
      editor.preferredLineHeight(selection.base),
      editor.preferredLineHeight(selection.extent),
      editor.getEndpointsForSelection(selection),
    );
  }

  void _copyFromMenu(QuillRawEditorState state, {required bool cut}) {
    final selectionEnd = widget.controller.selection.end;
    QuillClipboard.copy(widget.controller, cut: cut);
    state.bringIntoView(state.textEditingValue.selection.extent);
    state.hideToolbar();
    if (!cut) {
      widget.controller.updateSelection(TextSelection.collapsed(offset: selectionEnd), ChangeSource.local);
    }
  }

  /// Hides the keyboard when the user drags the note's content, as
  /// [ScrollViewKeyboardDismissBehavior.onDrag] does on the app's scrolling
  /// forms; the editor scrolls itself, so no scroll view around it can.
  bool _dismissKeyboardOnDrag(ScrollUpdateNotification notification) {
    if (notification.dragDetails == null ||
        PlatformBehavior.keyboardDismissBehavior != ScrollViewKeyboardDismissBehavior.onDrag) {
      return false;
    }
    final scope = FocusScope.of(context);
    if (!scope.hasPrimaryFocus && scope.hasFocus) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    return false;
  }
}

class _SystemNoteMenu extends StatefulWidget {
  const _SystemNoteMenu({required this.anchor, required this.buttonItems, required this.onSystemHide});

  final Rect anchor;
  final List<ContextMenuButtonItem> buttonItems;
  final VoidCallback onSystemHide;

  @override
  State<_SystemNoteMenu> createState() => _SystemNoteMenuState();
}

class _SystemNoteMenuState extends State<_SystemNoteMenu> {
  late final _controller = SystemContextMenuController(onSystemHide: widget.onSystemHide);
  final _pressHandlers = <int, VoidCallback>{};
  var _items = <ContextMenuButtonItem>[];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _items = [...widget.buttonItems.where((item) => item.onPressed != null)];
    _controller.showWithItems(widget.anchor, [
      for (final (index, item) in _items.indexed)
        IOSSystemContextMenuItemDataCustom(
          title: AdaptiveTextSelectionToolbar.getButtonLabel(context, item),
          onPressed: _pressHandlers.putIfAbsent(
            index,
            () =>
                () => _items[index].onPressed!(),
          ),
        ),
    ]);
    return const SizedBox.shrink();
  }
}
