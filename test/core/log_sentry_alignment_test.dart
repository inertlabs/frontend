import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/core/log_service.dart';
import 'package:heliumapp/core/sentry_service.dart';
import 'package:logging/logging.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

void main() {
  group('Connectivity failures stay out of Sentry events on both paths', () {
    final options = RequestOptions(path: '/planner/homework/');
    final failures = {
      'connection timeout': DioException(requestOptions: options, type: DioExceptionType.connectionTimeout),
      'send timeout': DioException(requestOptions: options, type: DioExceptionType.sendTimeout),
      'receive timeout': DioException(requestOptions: options, type: DioExceptionType.receiveTimeout),
      'connection error': DioException(requestOptions: options, type: DioExceptionType.connectionError),
      'TLS handshake': DioException(requestOptions: options, error: 'HandshakeException: Handshake error in client'),
    };

    for (final MapEntry(key: name, value: failure) in failures.entries) {
      test(
        'test_${name.replaceAll(' ', '_').toLowerCase()}_is_a_breadcrumb_when_logged_and_filtered_when_captured',
        () {
          // GIVEN
          final logged = LogRecord(Level.SEVERE, 'Request failed', 'test.logger', failure);
          final captured = SentryEvent(
            exceptions: [SentryException(type: 'minified:a', value: failure.toString())],
          );

          // WHEN
          final action = LogService.classifyRecord(logged);
          final filtered = SentryService.shouldFilterForTesting(captured);

          // THEN
          expect(action, LogSentryAction.log, reason: 'LogService should downgrade a logged $name');
          expect(filtered, isTrue, reason: 'SentryService should filter a $name that reaches Sentry uncaught');
        },
      );
    }
  });
}
