import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/ui/components/helium_quill_toolbar.dart';
import 'package:heliumapp/presentation/ui/components/notes_editor.dart';
import 'package:heliumapp/presentation/ui/components/quill_search_bar.dart';
import 'package:heliumapp/utils/quill_helpers.dart';

void main() {
  ({HeliumToolbarDensity density, List<List<HeliumToolbarButton>> groups}) phoneToolbar(NotesEditorLayout layout) =>
      NotesEditor.toolbarFor(layout, isCompact: true, isSlimMobile: false, canSearch: true);

  ({HeliumToolbarDensity density, List<List<HeliumToolbarButton>> groups}) desktopToolbar(NotesEditorLayout layout) =>
      NotesEditor.toolbarFor(layout, isCompact: false, isSlimMobile: false, canSearch: true);

  group('NotesEditor embedded', () {
    test('on phones, shows the minimal toolbar', () {
      // WHEN
      final toolbar = phoneToolbar(NotesEditorLayout.embedded);

      // THEN
      expect(toolbar.density, HeliumToolbarDensity.minimal);
      expect(toolbar.groups.expand((group) => group), [
        HeliumToolbarButton.undo,
        HeliumToolbarButton.bold,
        HeliumToolbarButton.italic,
        HeliumToolbarButton.bulletedList,
        HeliumToolbarButton.numberedList,
        HeliumToolbarButton.checklist,
        HeliumToolbarButton.link,
      ]);
    });

    test('on wider screens, shows the full toolbar in groups', () {
      // WHEN
      final toolbar = desktopToolbar(NotesEditorLayout.embedded);

      // THEN
      expect(toolbar.density, HeliumToolbarDensity.full);
      expect(toolbar.groups, [
        [
          HeliumToolbarButton.undo,
          HeliumToolbarButton.redo,
          HeliumToolbarButton.bold,
          HeliumToolbarButton.italic,
          HeliumToolbarButton.underline,
          HeliumToolbarButton.strikeThrough,
          HeliumToolbarButton.color,
          HeliumToolbarButton.clearFormat,
        ],
        [
          HeliumToolbarButton.bulletedList,
          HeliumToolbarButton.numberedList,
          HeliumToolbarButton.checklist,
          HeliumToolbarButton.indentIncrease,
          HeliumToolbarButton.indentDecrease,
        ],
        [HeliumToolbarButton.fontFamily],
        [HeliumToolbarButton.quote, HeliumToolbarButton.link],
      ]);
      expect(toolbar.groups.expand((group) => group), isNot(contains(HeliumToolbarButton.print)));
    });
  });

  group('NotesEditor page', () {
    test('on phones, shows the compact toolbar', () {
      // WHEN
      final toolbar = phoneToolbar(NotesEditorLayout.page);

      // THEN
      expect(toolbar.density, HeliumToolbarDensity.compact);
      expect(toolbar.groups.expand((group) => group), [
        HeliumToolbarButton.undo,
        HeliumToolbarButton.bold,
        HeliumToolbarButton.italic,
        HeliumToolbarButton.backgroundColor,
        HeliumToolbarButton.bulletedList,
        HeliumToolbarButton.numberedList,
        HeliumToolbarButton.checklist,
        HeliumToolbarButton.headerStyle,
        HeliumToolbarButton.quote,
        HeliumToolbarButton.link,
        HeliumToolbarButton.print,
        HeliumToolbarButton.search,
      ]);
    });

    test('on wider screens, shows the full toolbar with find and print', () {
      // WHEN
      final toolbar = desktopToolbar(NotesEditorLayout.page);

      // THEN
      expect(toolbar.density, HeliumToolbarDensity.full);
      expect(toolbar.groups, [
        [
          HeliumToolbarButton.undo,
          HeliumToolbarButton.redo,
          HeliumToolbarButton.bold,
          HeliumToolbarButton.italic,
          HeliumToolbarButton.underline,
          HeliumToolbarButton.strikeThrough,
          HeliumToolbarButton.inlineCode,
          HeliumToolbarButton.subscript,
          HeliumToolbarButton.superscript,
          HeliumToolbarButton.color,
          HeliumToolbarButton.backgroundColor,
          HeliumToolbarButton.clearFormat,
        ],
        [
          HeliumToolbarButton.bulletedList,
          HeliumToolbarButton.numberedList,
          HeliumToolbarButton.checklist,
          HeliumToolbarButton.indentIncrease,
          HeliumToolbarButton.indentDecrease,
        ],
        [HeliumToolbarButton.headerStyle, HeliumToolbarButton.fontFamily, HeliumToolbarButton.fontSize],
        [HeliumToolbarButton.quote, HeliumToolbarButton.codeBlock, HeliumToolbarButton.link],
        [HeliumToolbarButton.alignment],
        [HeliumToolbarButton.print, HeliumToolbarButton.search],
      ]);
    });

    testWidgets('opens and closes the find bar from the toolbar', (tester) async {
      // GIVEN
      tester.view.physicalSize = const Size(1280, 800) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: const [AppLocalizations.delegate, HeliumQuillLocalizationsDelegate()],
          home: Scaffold(
            body: NotesEditor(layout: NotesEditorLayout.page, controller: QuillController.basic(), onPrint: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // WHEN
      await tester.tap(find.byType(QuillToolbarSearchButton));
      await tester.pumpAndSettle();

      // THEN
      expect(find.byType(QuillSearchBar), findsOneWidget);
    });
  });

  test('every toolbar keeps the order of the Notebook\'s web toolbar', () {
    // GIVEN
    List<HeliumToolbarButton> buttonsOf(
      NotesEditorLayout layout, {
      required bool isCompact,
      bool isSlimMobile = false,
    }) => NotesEditor.toolbarFor(
      layout,
      isCompact: isCompact,
      isSlimMobile: isSlimMobile,
      canSearch: true,
    ).groups.expand((group) => group).toList();

    final master = buttonsOf(NotesEditorLayout.page, isCompact: false);

    // WHEN
    final subsets = {
      'Notebook, phone': buttonsOf(NotesEditorLayout.page, isCompact: true),
      'linked notes, web': buttonsOf(NotesEditorLayout.embedded, isCompact: false),
      'linked notes, phone': buttonsOf(NotesEditorLayout.embedded, isCompact: true),
      'linked notes, slim phone': buttonsOf(NotesEditorLayout.embedded, isCompact: true, isSlimMobile: true),
    };

    // THEN
    for (final MapEntry(key: name, value: buttons) in subsets.entries) {
      final positions = [for (final button in buttons) master.indexOf(button)];
      expect(positions, isNot(contains(-1)), reason: '$name only uses buttons the web toolbar has');
      expect(positions, orderedEquals([...positions]..sort()), reason: '$name keeps the web toolbar\'s order');
    }
  });
}
