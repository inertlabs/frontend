import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/core/api_url.dart';
import 'package:heliumapp/core/cache_service.dart';
import 'package:heliumapp/core/dio_client.dart';
import 'package:heliumapp/core/helium_exception.dart';
import 'package:heliumapp/data/sources/info_remote_data_source.dart';
import 'package:mocktail/mocktail.dart';

import '../../mocks/mock_dio.dart';

class MockDioClient extends Mock implements DioClient {}

class MockCacheService extends Mock implements CacheService {}

void main() {
  late InfoRemoteDataSourceImpl dataSource;
  late MockDioClient mockDioClient;
  late MockDio mockDio;
  final noCacheOptions = Options();

  setUpAll(() {
    registerFallbackValue(Uri());
  });

  setUp(() {
    final mockCacheService = MockCacheService();
    mockDioClient = MockDioClient();
    mockDio = MockDio();
    when(() => mockDioClient.dio).thenReturn(mockDio);
    when(() => mockDioClient.cacheService).thenReturn(mockCacheService);
    when(() => mockCacheService.noCacheOptions()).thenReturn(noCacheOptions);
    dataSource = InfoRemoteDataSourceImpl(dioClient: mockDioClient);
  });

  group('InfoRemoteDataSource', () {
    group('getInfo', () {
      test('returns InfoModel on 200 response, bypassing the cache', () async {
        // GIVEN
        when(() => mockDio.get(any(), options: any(named: 'options'))).thenAnswer(
          (_) async => givenSuccessResponse(<String, dynamic>{
            'name': 'helium-platform',
            'version': '3.5.20',
            'max_upload_size': 20971520,
            'access_token_lifetime_minutes': 60,
            'refresh_token_lifetime_days': 14,
            'oauth_providers': ['google', 'apple'],
            'import_file_types': ['json'],
            'reminder_types': [1, 3],
          }),
        );

        // WHEN
        final result = await dataSource.getInfo();

        // THEN
        expect(result.maxUploadSize, equals(20971520));
        expect(result.importFileTypes, equals(['json']));
        verify(() => mockDio.get(ApiUrl.infoUrl, options: noCacheOptions)).called(1);
      });

      test('throws ServerException on 500 response', () async {
        // GIVEN
        when(() => mockDio.get(any(), options: any(named: 'options'))).thenThrow(givenServerException());

        // WHEN/THEN
        expect(() => dataSource.getInfo(), throwsA(isA<ServerException>()));
      });
    });
  });
}
