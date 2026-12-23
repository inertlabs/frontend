import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/core/api_url.dart';
import 'package:heliumapp/core/retry_evaluator.dart';

DioException _error({
  String method = 'GET',
  String path = '/planner/homework/',
  DioExceptionType type = DioExceptionType.connectionTimeout,
  int? statusCode,
}) {
  final options = RequestOptions(method: method, path: path);
  return DioException(
    requestOptions: options,
    type: statusCode == null ? type : DioExceptionType.badResponse,
    response: statusCode == null ? null : Response(requestOptions: options, statusCode: statusCode),
  );
}

void main() {
  group('HeliumRetryEvaluator', () {
    test('test_get_timeout_is_retried', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retried = await evaluator.evaluate(_error(), 1);

      // THEN
      expect(retried, isTrue);
    });

    test('test_writes_are_never_retried', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retried = [
        for (final method in ['POST', 'PUT', 'PATCH', 'DELETE']) await evaluator.evaluate(_error(method: method), 1),
      ];

      // THEN
      expect(retried, everyElement(isFalse), reason: 'A retried write could apply twice');
    });

    test('test_token_refresh_without_a_response_is_retried_though_it_is_a_post', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retried = await evaluator.evaluate(
        _error(method: 'POST', path: ApiUrl.authTokenRefreshUrl, type: DioExceptionType.connectionError),
        1,
      );

      // THEN
      expect(retried, isTrue);
    });

    test('test_token_refresh_the_server_answered_is_not_retried', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retried = await evaluator.evaluate(
        _error(method: 'POST', path: ApiUrl.authTokenRefreshUrl, statusCode: 503),
        1,
      );

      // THEN
      expect(retried, isFalse);
    });

    test('test_connection_error_is_not_retried', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retried = await evaluator.evaluate(_error(type: DioExceptionType.connectionError), 1);

      // THEN
      expect(retried, isFalse, reason: 'With no route to the host another attempt only delays the failure');
    });

    test('test_connection_error_after_the_app_was_suspended_is_retried_once', () async {
      // GIVEN
      final error = _error(type: DioExceptionType.connectionError);
      HeliumRetryEvaluator.deadlineFor(error.requestOptions);
      final evaluator = HeliumRetryEvaluator(lastBackgroundedAt: () => DateTime.now().add(const Duration(seconds: 1)));

      // WHEN
      final first = await evaluator.evaluate(error, 1);
      final second = await evaluator.evaluate(error, 2);

      // THEN
      expect(first, isTrue, reason: 'The OS dropped the connection while the app was suspended');
      expect(second, isFalse, reason: 'A suspension restarts the request once');
    });

    test('test_a_suspension_before_the_request_was_sent_does_not_retry_a_connection_error', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator(
        lastBackgroundedAt: () => DateTime.now().subtract(const Duration(minutes: 5)),
      );

      // WHEN
      final retried = await evaluator.evaluate(_error(type: DioExceptionType.connectionError), 1);

      // THEN
      expect(retried, isFalse);
    });

    test('test_only_retryable_statuses_are_retried', () async {
      // GIVEN
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retriedByStatus = {
        for (final status in [400, 401, 404, 408, 409, 412, 429, 500, 502, 503, 504])
          status: await evaluator.evaluate(_error(statusCode: status), 1),
      };

      // THEN
      expect(retriedByStatus.entries.where((entry) => entry.value).map((entry) => entry.key).toSet(), {
        HttpStatus.requestTimeout,
        HttpStatus.internalServerError,
        HttpStatus.badGateway,
        HttpStatus.serviceUnavailable,
        HttpStatus.gatewayTimeout,
      });
    });

    test('test_nothing_is_retried_past_the_deadline', () async {
      // GIVEN
      final error = _error();
      error.requestOptions.extra[HeliumRetryEvaluator.deadlineKey] = DateTime.now().subtract(
        const Duration(seconds: 1),
      );
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      final retried = await evaluator.evaluate(error, 3);

      // THEN
      expect(retried, isFalse);
    });

    test('test_a_retry_gets_only_the_time_left_before_the_deadline', () async {
      // GIVEN
      final error = _error();
      error.requestOptions.extra[HeliumRetryEvaluator.deadlineKey] = DateTime.now().add(const Duration(seconds: 10));
      final evaluator = HeliumRetryEvaluator();

      // WHEN
      await evaluator.evaluate(error, 1);

      // THEN
      final options = error.requestOptions;
      for (final timeout in [options.connectTimeout, options.sendTimeout, options.receiveTimeout]) {
        expect(timeout, lessThanOrEqualTo(const Duration(seconds: 10)));
        expect(timeout, greaterThan(const Duration(seconds: 8)));
      }
    });
  });
}
