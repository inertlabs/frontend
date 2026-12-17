import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/config/app_theme.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/l10n/app_localizations.dart';
import 'package:heliumapp/presentation/features/planner/bloc/attachment_bloc.dart';
import 'package:heliumapp/presentation/ui/components/attachments_menu.dart';
import 'package:mocktail/mocktail.dart';

import '../../../mocks/mock_models.dart';
import '../../../mocks/mock_repositories.dart';

void main() {
  late MockAttachmentRepository repository;

  setUp(() {
    repository = MockAttachmentRepository();
  });

  final syllabus = MockModels.createAttachment(id: 2, title: 'syllabus.pdf', course: 10);

  testWidgets('says so when nothing is left to download', (tester) async {
    // WHEN
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AttachmentBloc(attachmentRepository: repository),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: const Scaffold(body: AttachmentsMenuContent(groups: [])),
        ),
      ),
    );

    // THEN
    expect(find.text('No attachments'), findsOneWidget);
  });

  group('AttachmentDownloads.fetchLatest', () {
    test('fetches a fresh link, and finds nothing for one deleted since', () async {
      // GIVEN
      when(() => repository.getAttachments(courseId: 10, forceRefresh: true)).thenAnswer((_) async => []);

      // WHEN
      final latest = await AttachmentDownloads.fetchLatest(repository, syllabus);

      // THEN
      verify(() => repository.getAttachments(courseId: 10, forceRefresh: true)).called(1);
      expect(latest, isNull);
    });

    test('returns the attachment as the server has it now', () async {
      // GIVEN
      final refreshed = MockModels.createAttachment(id: 2, title: 'syllabus v2.pdf', course: 10);
      when(
        () => repository.getAttachments(courseId: 10, forceRefresh: true),
      ).thenAnswer((_) async => [MockModels.createAttachment(id: 3, course: 10), refreshed]);

      // WHEN
      final latest = await AttachmentDownloads.fetchLatest(repository, syllabus);

      // THEN
      expect(latest, same(refreshed));
    });

    test('a failed link fetch throws the error', () async {
      // GIVEN
      when(
        () => repository.getAttachments(courseId: 10, forceRefresh: true),
      ).thenThrow(NetworkException(message: 'No connection.'));

      // WHEN
      final fetch = AttachmentDownloads.fetchLatest(repository, syllabus);

      // THEN
      await expectLater(fetch, throwsA(isA<NetworkException>().having((e) => e.message, 'message', 'No connection.')));
    });
  });
}
