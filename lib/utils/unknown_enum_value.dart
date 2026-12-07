import 'package:logging/logging.dart';

final _log = Logger('utils');

/// Reports a server enum value this app version doesn't know to Sentry, once per
/// field and value per session, where the app falls back for a preference or a
/// presentation (never for the student's own data, which throws instead).
class UnknownEnumValue {
  UnknownEnumValue._();

  static final Set<(String, Object?)> _reported = {};

  static void report(String field, Object? value) {
    if (_reported.add((field, value))) {
      _log.severe('Unknown $field from the API: $value');
    }
  }
}
