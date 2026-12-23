import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/core/dio_error_mapper.dart';

void main() {
  final options = RequestOptions(path: '/importexport/import/');

  DioException givenResponse(int statusCode) => DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: statusCode),
  );

  group('mayStillFinish', () {
    test('test_a_request_the_server_never_answered_may_still_finish', () {
      // GIVEN
      final unanswered = [
        DioException(requestOptions: options, type: DioExceptionType.receiveTimeout),
        givenResponse(504),
      ];

      // WHEN
      final results = unanswered.map(DioErrorMapper.mayStillFinish);

      // THEN
      expect(results, everyElement(isTrue));
    });

    test('test_a_request_that_was_answered_or_never_arrived_has_failed', () {
      // GIVEN
      final failed = [
        DioException(requestOptions: options, type: DioExceptionType.connectionTimeout),
        DioException(requestOptions: options, type: DioExceptionType.sendTimeout),
        DioException(requestOptions: options, type: DioExceptionType.connectionError),
        givenResponse(400),
        givenResponse(500),
      ];

      // WHEN
      final results = failed.map(DioErrorMapper.mayStillFinish);

      // THEN
      expect(results, everyElement(isFalse));
    });
  });
}
