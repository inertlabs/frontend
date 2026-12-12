import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/ui/components/base_data_grid.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

class _TestDataGridSource extends BaseDataGridSource {
  @override
  List<String> get rowKeyColumnNames => const ['_id', 'start'];

  @override
  DataGridRowAdapter? buildRow(DataGridRow row) => null;
}

DataGridRow _row({required String title, required int id, required DateTime start}) => DataGridRow(
  cells: [
    DataGridCell<int>(columnName: '_id', value: id),
    DataGridCell<String>(columnName: 'title', value: title),
    DataGridCell<DateTime>(columnName: 'start', value: start),
  ],
);

List<String> _keysOf(List<DataGridRow> rows) => [
  for (final row in rows)
    '${row.getCells()[1].value}/${row.getCells()[0].value}/${(row.getCells()[2].value as DateTime).day}',
];

void main() {
  final first = _row(title: 'short stories 4', id: 7, start: DateTime.utc(2026, 12, 15));
  final second = _row(title: 'short stories 4', id: 9, start: DateTime.utc(2026, 12, 15));
  final firstOccurrence = _row(title: 'short stories 4', id: 12, start: DateTime.utc(2026, 12, 8));
  final secondOccurrence = _row(title: 'short stories 4', id: 12, start: DateTime.utc(2026, 12, 22));
  final other = _row(title: 'quiz 7', id: 3, start: DateTime.utc(2026, 12, 14));

  for (final direction in DataGridSortDirection.values) {
    test('test_tied_rows_sort_by_tie_break_columns_from_any_starting_order_${direction.name}', () {
      // GIVEN
      final source = _TestDataGridSource()
        ..sortedColumns.add(SortColumnDetails(name: 'title', sortDirection: direction));
      final forward = [secondOccurrence, second, other, first, firstOccurrence];
      final reversed = forward.reversed.toList();

      // WHEN
      source.sortDataGridRows(forward);
      source.sortDataGridRows(reversed);

      // THEN
      final tiedInOrder = [
        'short stories 4/7/15',
        'short stories 4/9/15',
        'short stories 4/12/8',
        'short stories 4/12/22',
      ];
      final expected = direction == DataGridSortDirection.ascending
          ? ['quiz 7/3/14', ...tiedInOrder]
          : [...tiedInOrder, 'quiz 7/3/14'];
      expect(_keysOf(forward), expected);
      expect(_keysOf(reversed), expected);
    });
  }
}
