import 'package:logging/logging.dart';

final _log = Logger('utils');

/// Reports a server enum value this app version doesn't know to Sentry, once per
/// field and value per session, where the app falls back instead of crashing.
class UnknownEnumValue {
  UnknownEnumValue._();

  static final Set<(String, Object?)> _reported = {};

  static void report(String field, Object? value) {
    if (_reported.add((field, value))) {
      _log.severe('Unknown $field from the API: $value');
    }
  }

  /// The first of [items] that [matches], or null after reporting [value] of
  /// [field] when none does.
  static T? find<T>(Iterable<T> items, bool Function(T) matches, String field, Object? value) {
    final item = items.where(matches).firstOrNull;
    if (item == null) report(field, value);
    return item;
  }

  /// The label of [value] in [labels], or null after reporting [value] as a
  /// value of [field] when [labels] doesn't have it.
  static String? labelFor(Map<int, String> labels, int value, String field) {
    final label = labels[value];
    if (label == null) report(field, value);
    return label;
  }
}
