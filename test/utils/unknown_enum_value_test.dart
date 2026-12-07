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
  });
}
