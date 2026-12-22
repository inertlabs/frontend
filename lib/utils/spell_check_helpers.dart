import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:heliumapp/utils/locale_helpers.dart';
import 'package:heliumapp/utils/platform_behavior.dart';

/// Spell-check configuration for prose fields — free text a user writes in
/// sentences, rather than a name, title, address or credential. Resolves to the
/// platform checker: `UITextChecker` on iOS, the system checker on Android.
///
/// Null wherever the engine defines no checker — always web, and an Android
/// device with no checker installed. Gating on the engine flag rather than the
/// platform needs no conditional import.
///
/// The system checker goes over the whole text on the main thread, so checking
/// after every edit makes long entries lag (flutter/flutter#152205); a check
/// runs once typing pauses instead. A request superseded by a newer one answers
/// null, which [EditableText] takes as "no new results" and keeps shifting the
/// last ones along with the edits.
///
/// The app's locales carry no region (`en`, `es`), and `UITextChecker` knows
/// only regional dictionaries (`en_US`, `es_MX`), answering nothing for a bare
/// language. A check asks in the device's own region for that language, and
/// where that region has no dictionary or the device lists none, in the
/// language's [HeliumLocale.defaultRegions] region.
///
/// A misspelled word's suggestions show in the system menu, like the field's
/// other menus, and in Flutter's toolbar in the platform's style where there is
/// no system menu or no suggestion to list in it.
SpellCheckConfiguration? get proseSpellCheck =>
    WidgetsBinding.instance.platformDispatcher.nativeSpellCheckServiceDefined ? _proseSpellCheck : null;

final _spellCheckService = _DebouncedSpellCheckService();

final _proseSpellCheck = SpellCheckConfiguration(
  spellCheckService: _spellCheckService,
  spellCheckSuggestionsToolbarBuilder: _spellingSuggestionsMenu,
);

/// [field], a prose field, with the spelling of the text already in it checked
/// as soon as it gains focus; Flutter checks spelling only after an edit, so
/// saved text would show no misspellings until the user types.
Widget checkSpellingOnFocus(Widget field) => Focus(
  canRequestFocus: false,
  skipTraversal: true,
  includeSemantics: false,
  onFocusChange: _checkFocusedSpelling,
  child: field,
);

Future<void> _checkFocusedSpelling(bool focused) async {
  final field = FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>();
  if (!focused || field == null || field.spellCheckResults != null) return;
  final text = field.textEditingValue.text;
  final locale = field.widget.locale ?? Localizations.maybeLocaleOf(field.context);
  if (text.isEmpty || locale == null) return;
  final suggestions = await _spellCheckService.fetchNow(locale, text);
  if (suggestions == null || !field.mounted || field.spellCheckResults != null) return;
  if (field.textEditingValue.text != text) return;
  field.spellCheckResults = SpellCheckResults(text, suggestions);
  (field.context as Element).markNeedsBuild();
}

/// The context menu for a text field: the platform's default, or only a
/// misspelled word's suggestions where
/// [PlatformBehavior.listsSpellingSuggestionsInContextMenu].
Widget proseContextMenuBuilder(BuildContext context, EditableTextState editableTextState) {
  if (PlatformBehavior.listsSpellingSuggestionsInContextMenu && _spellingSuggestions(editableTextState).isNotEmpty) {
    return _spellingSuggestionsMenu(context, editableTextState);
  }
  if (SystemContextMenu.isSupportedByField(editableTextState)) {
    return SystemContextMenu.editableText(editableTextState: editableTextState);
  }
  return AdaptiveTextSelectionToolbar.editableText(editableTextState: editableTextState);
}

Widget _spellingSuggestionsMenu(BuildContext context, EditableTextState editableTextState) {
  final suggestions = _spellingSuggestions(editableTextState);
  if (suggestions.isEmpty || !SystemContextMenu.isSupportedByField(editableTextState)) {
    return _flutterSpellingSuggestionsToolbar(editableTextState);
  }
  return SystemContextMenu.editableText(
    editableTextState: editableTextState,
    items: [
      for (final item in suggestions) IOSSystemContextMenuItemCustom(title: item.label!, onPressed: item.onPressed!),
    ],
  );
}

Widget _flutterSpellingSuggestionsToolbar(EditableTextState editableTextState) => switch (defaultTargetPlatform) {
  TargetPlatform.iOS ||
  TargetPlatform.macOS => CupertinoSpellCheckSuggestionsToolbar.editableText(editableTextState: editableTextState),
  _ => SpellCheckSuggestionsToolbar.editableText(editableTextState: editableTextState),
};

List<ContextMenuButtonItem> _spellingSuggestions(EditableTextState editableTextState) => [
  ...?CupertinoSpellCheckSuggestionsToolbar.buildButtonItems(
    editableTextState,
  )?.where((item) => item.onPressed != null),
];

class _DebouncedSpellCheckService implements SpellCheckService {
  static const _quietPeriod = Duration(milliseconds: 1500);

  final _system = DefaultSpellCheckService();
  Timer? _timer;
  Completer<List<SuggestionSpan>?>? _waiting;

  @override
  Future<List<SuggestionSpan>?> fetchSpellCheckSuggestions(Locale locale, String text) {
    _timer?.cancel();
    _waiting?.complete(null);
    final waiting = _waiting = Completer<List<SuggestionSpan>?>();
    _timer = Timer(_quietPeriod, () {
      _waiting = null;
      waiting.complete(fetchNow(locale, text));
    });
    return waiting.future;
  }

  Future<List<SuggestionSpan>?> fetchNow(Locale locale, String text) async {
    final deviceLocale =
        WidgetsBinding.instance.platformDispatcher.locales.firstWhereOrNull(
          (device) => device.languageCode == locale.languageCode && device.countryCode != null,
        ) ??
        locale;
    final suggestions = await _system.fetchSpellCheckSuggestions(deviceLocale, text);
    final defaultLocale = HeliumLocale.withDefaultRegion(locale);
    if (suggestions != null || defaultLocale == deviceLocale) {
      return suggestions;
    }
    return _system.fetchSpellCheckSuggestions(defaultLocale, text);
  }
}
