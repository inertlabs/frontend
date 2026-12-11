import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/unknown_enum_value.dart';
import 'package:logging/logging.dart';

void main() {
  group('UnknownEnumValue', () {
    test('reports once per field and value', () async {
      // GIVEN
      final records = <LogRecord>[];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);

      // WHEN
      UnknownEnumValue.report('test.field', 7);
      UnknownEnumValue.report('test.field', 7);
      UnknownEnumValue.report('test.field', 8);
      UnknownEnumValue.report('test.other_field', 7);
      await Future<void>.delayed(Duration.zero);

      // THEN
      expect(records.map((record) => record.message), [
        'Unknown test.field from the API: 7',
        'Unknown test.field from the API: 8',
        'Unknown test.other_field from the API: 7',
      ]);
      expect(records.every((record) => record.level == Level.SEVERE), isTrue);
    });

    test('finds a known value without reporting it', () async {
      // GIVEN
      final records = <LogRecord>[];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);

      // WHEN
      final found = UnknownEnumValue.find([1, 2, 3], (value) => value == 2, 'test.find_known', 2);
      await Future<void>.delayed(Duration.zero);

      // THEN
      expect(found, 2);
      expect(records, isEmpty);
    });

    test('finds nothing for an unknown value and reports it', () async {
      // GIVEN
      final records = <LogRecord>[];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);

      // WHEN
      final found = UnknownEnumValue.find([1, 2, 3], (value) => value == 9, 'test.find_unknown', 9);
      await Future<void>.delayed(Duration.zero);

      // THEN
      expect(found, isNull);
      expect(records.map((record) => record.message), ['Unknown test.find_unknown from the API: 9']);
    });

    test('labels a known value, and reports an unknown one', () async {
      // GIVEN
      final records = <LogRecord>[];
      final subscription = Logger.root.onRecord.listen(records.add);
      addTearDown(subscription.cancel);

      // WHEN
      final known = UnknownEnumValue.labelFor({0: 'Owned', 2: 'Ordered'}, 2, 'test.label');
      final unknown = UnknownEnumValue.labelFor({0: 'Owned', 2: 'Ordered'}, 1, 'test.label');
      await Future<void>.delayed(Duration.zero);

      // THEN
      expect(known, 'Ordered');
      expect(unknown, isNull);
      expect(records.map((record) => record.message), ['Unknown test.label from the API: 1']);
    });
  });
}
