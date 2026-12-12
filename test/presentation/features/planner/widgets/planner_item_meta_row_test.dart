import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/data/models/id_or_entity.dart';
import 'package:heliumapp/data/models/planner/attachment_model.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/data/models/planner/note_model.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/planner/widgets/planner_item_meta_row.dart';
import 'package:heliumapp/presentation/features/planner/widgets/todos_data_grid.dart';
import 'package:heliumapp/presentation/ui/components/helium_icon_button.dart';
import 'package:heliumapp/presentation/ui/components/hover_tap_target.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/app_style.dart';

import '../../../../mocks/mock_models.dart';

void main() {
  HomeworkModel givenHomeworkWithOwnAttachments(int count) {
    return MockModels.createHomework(id: 1).copyWith(
      attachments: [
        for (var i = 0; i < count; i++)
          IdOrEntity<AttachmentModel>(
            id: i,
            entity: MockModels.createAttachment(id: i, homework: 1),
          ),
      ],
    );
  }

  Future<void> givenMetaRow(
    WidgetTester tester, {
    required HomeworkModel homework,
    int pulledThroughAttachmentCount = 0,
    void Function(BuildContext anchorContext)? onOpenAttachments,
    VoidCallback? onRowTap,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: Scaffold(
          body: GestureDetector(
            onTap: onRowTap,
            child: PlannerItemMetaRow(
              plannerItem: homework,
              userSettings: MockModels.createUserSettings(),
              countTextStyle: const TextStyle(),
              pulledThroughAttachmentCount: pulledThroughAttachmentCount,
              onOpenAttachments: onOpenAttachments,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows own plus pulled-through attachments as one count', (tester) async {
    // GIVEN
    final homework = givenHomeworkWithOwnAttachments(1);

    // WHEN
    await givenMetaRow(tester, homework: homework, pulledThroughAttachmentCount: 2);

    // THEN
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('shows a pulled-through-only count when the item has none of its own', (tester) async {
    // GIVEN
    final homework = givenHomeworkWithOwnAttachments(0);

    // WHEN
    final hasAny = PlannerItemMetaRow.hasAny(homework, pulledThroughAttachmentCount: 2);
    await givenMetaRow(tester, homework: homework, pulledThroughAttachmentCount: 2);

    // THEN
    expect(hasAny, isTrue);
    expect(find.byIcon(Icons.attachment), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('tapping the paperclip opens attachments without tapping the row', (tester) async {
    // GIVEN
    BuildContext? anchor;
    var rowTapped = false;
    await givenMetaRow(
      tester,
      homework: givenHomeworkWithOwnAttachments(1),
      onOpenAttachments: (anchorContext) => anchor = anchorContext,
      onRowTap: () => rowTapped = true,
    );

    // WHEN
    await tester.tap(find.byIcon(Icons.attachment));
    await tester.pump();

    // THEN
    expect(anchor, isNotNull);
    expect(rowTapped, isFalse, reason: 'The paperclip takes the tap');
  });

  testWidgets('without a callback the paperclip is not interactive', (tester) async {
    // GIVEN
    var rowTapped = false;
    await givenMetaRow(tester, homework: givenHomeworkWithOwnAttachments(1), onRowTap: () => rowTapped = true);

    // WHEN
    await tester.tap(find.byIcon(Icons.attachment));
    await tester.pump();

    // THEN
    expect(find.byTooltip('Show attachments'), findsNothing);
    expect(rowTapped, isTrue, reason: 'A tooltip row passes taps through');
  });

  testWidgets('counts only the resources it is given', (tester) async {
    // GIVEN
    final homework = MockModels.createHomework(id: 1, resourceIds: [20, 21, 22]);

    // WHEN
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: PlannerItemMetaRow(
              plannerItem: homework,
              userSettings: MockModels.createUserSettings(),
              countTextStyle: const TextStyle(),
              resources: [MockModels.createResource(id: 20), MockModels.createResource(id: 21)],
            ),
          ),
        ),
      ),
    );

    // THEN
    expect(find.text('2'), findsOneWidget, reason: 'a resource in a hidden group stays linked but isn\'t counted');
  });

  testWidgets(
    'a todos meta row with a note and a two-digit attachment count fits the todos meta column and a todos row height',
    (tester) async {
      // GIVEN
      GoogleFonts.config.allowRuntimeFetching = false;
      await tester.runAsync(
        () => GoogleFonts.pendingFonts([
          GoogleFonts.poppins(fontWeight: FontWeight.w300),
          GoogleFonts.poppins(fontWeight: FontWeight.w400),
        ]),
      );
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const metaIconSize = 14.0;
      final homework = MockModels.createHomework(id: 1).copyWith(
        notes: [IdOrEntity<NoteModel>(id: 1)],
        attachments: [
          for (var i = 0; i < 99; i++)
            IdOrEntity<AttachmentModel>(
              id: i,
              entity: MockModels.createAttachment(id: i, homework: 1),
            ),
        ],
      );

      // WHEN
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: PlannerItemMetaRow(
                  plannerItem: homework,
                  userSettings: MockModels.createUserSettings(),
                  iconSize: metaIconSize,
                  showReminders: false,
                  showRecurrence: false,
                  countTextStyle: AppStyles.smallSecondaryTextLight(context),
                  onOpenInNotebook: () {},
                  onOpenAttachments: (_) {},
                  leadingInset: math.max(AppConstants.tableCellInset, HoverTapTarget.overhangOf(context, metaIconSize)),
                ),
              ),
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(PlannerItemMetaRow));
      final metaColumnWidth =
          TodosColumn.meta.widthForLayout(isMobile: false)! - HeliumIconButton.countExtentOf(context, 88);
      final size = tester.getSize(find.byType(PlannerItemMetaRow));

      // THEN
      expect(size.width, lessThanOrEqualTo(metaColumnWidth), reason: 'a wider row overflows the todos meta column');
      expect(size.height, lessThanOrEqualTo(50), reason: 'todos rows are 50 tall');
    },
  );
}
