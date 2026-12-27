import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/info_model.dart';
import 'package:heliumapp/data/repositories/info_repository_impl.dart';
import 'package:heliumapp/data/sources/info_remote_data_source.dart';
import 'package:mocktail/mocktail.dart';

class MockInfoRemoteDataSource extends Mock implements InfoRemoteDataSource {}

void main() {
  late InfoRepositoryImpl repository;
  late MockInfoRemoteDataSource mockRemoteDataSource;

  setUp(() {
    mockRemoteDataSource = MockInfoRemoteDataSource();
    repository = InfoRepositoryImpl(remoteDataSource: mockRemoteDataSource);
  });

  InfoModel givenInfo({required String minimumSupportedVersion}) => InfoModel(
    maxUploadSize: 10485760,
    importFileTypes: const ['json'],
    minimumSupportedVersion: minimumSupportedVersion,
    oauthProviders: const ['google'],
    reminderTypes: const [1, 3],
  );

  group('InfoRepositoryImpl', () {
    test('fetches from the server on every call', () async {
      // GIVEN
      when(() => mockRemoteDataSource.getInfo()).thenAnswer((_) async => givenInfo(minimumSupportedVersion: '3.17.0'));
      await repository.getInfo();
      when(() => mockRemoteDataSource.getInfo()).thenAnswer((_) async => givenInfo(minimumSupportedVersion: '3.18.14'));

      // WHEN
      final info = await repository.getInfo();

      // THEN
      expect(info.minimumSupportedVersion, '3.18.14');
    });
  });
}
