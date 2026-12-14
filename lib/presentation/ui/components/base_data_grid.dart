import 'dart:async';

import 'package:flutter/material.dart';
import 'package:heliumapp/config/app_route.dart';
import 'package:heliumapp/utils/app_globals.dart';
import 'package:heliumapp/utils/deep_link_helpers.dart';
import 'package:heliumapp/utils/print_helpers.dart';
import 'package:heliumapp/utils/sort_helpers.dart';
import 'package:logging/logging.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

final _log = Logger('presentation.components');

/// Mixin that provides standard sorting behavior for SfDataGrid data sources.
///
/// Sorting rules applied uniformly across all columns:
/// - Null values are treated as maximum; last when ascending, first when descending.
/// - Empty strings are treated as maximum; last when ascending, first when descending.
/// - All other values sort via [Comparable.compareTo].
/// - Ties are ordered by [rowKeyColumnNames].
///
/// Cell values should be stored as sortable types (lowercase strings for
/// case-insensitive text sorting, numeric values for grades, etc.).
mixin SortableDataGridSource on DataGridSource {
  /// Sorts [rows] in place based on the current [sortedColumns] state.
  ///
  /// Call this after rebuilding rows to maintain sort order, and it is called
  /// automatically from [performSorting] for user-initiated sorts.
  void sortDataGridRows(List<DataGridRow> rows) {
    if (sortedColumns.isEmpty) return;

    final sortColumn = sortedColumns.first;
    final ascending = sortColumn.sortDirection == DataGridSortDirection.ascending;

    rows.sort((a, b) {
      final comparison = _compareSortValues(_valueOf(a, sortColumn.name), _valueOf(b, sortColumn.name), ascending);
      return comparison != 0 ? comparison : _compareTieBreak(a, b);
    });
  }

  /// The columns that together identify a row; ties in the sort column are ordered by them, ascending.
  List<String> get rowKeyColumnNames;

  int _compareSortValues(Object? valueA, Object? valueB, bool ascending) {
    // Null and empty strings are treated as maximum: last ascending, first descending
    if (valueA == null && valueB == null) return 0;
    if (valueA == null) return ascending ? 1 : -1;
    if (valueB == null) return ascending ? -1 : 1;

    if (valueA is String && valueB is String) {
      if (valueA.isEmpty && valueB.isEmpty) return 0;
      if (valueA.isEmpty) return ascending ? 1 : -1;
      if (valueB.isEmpty) return ascending ? -1 : 1;
    }

    int comparison = 0;
    if (valueA is String && valueB is String) {
      comparison = Sort.compareNatural(valueA, valueB);
    } else if (valueA is Comparable && valueB is Comparable) {
      comparison = valueA.compareTo(valueB);
    }

    return ascending ? comparison : -comparison;
  }

  int _compareTieBreak(DataGridRow a, DataGridRow b) {
    for (final columnName in rowKeyColumnNames) {
      final comparison = (_valueOf(a, columnName) as Comparable).compareTo(_valueOf(b, columnName));
      if (comparison != 0) return comparison;
    }
    return 0;
  }

  static Object? _valueOf(DataGridRow row, String columnName) => row
      .getCells()
      .firstWhere(
        (c) => c.columnName == columnName,
        orElse: () => const DataGridCell<String>(columnName: '', value: ''),
      )
      .value;
}

/// The page ([DeepLinkParam.page]) and scroll position ([linkedScroll]) a link opens a table on. Each link is its
/// own, applied once.
class DataGridLink {
  final int? page;
  final String? scroll;
  bool _isApplied = false;

  DataGridLink._({this.page, this.scroll});

  static DataGridLink? read(Uri uri) {
    final page = switch (int.tryParse(uri.queryParameters[DeepLinkParam.page] ?? '')) {
      final page? when page >= 1 => page,
      _ => null,
    };
    final scroll = linkedScroll(uri);
    if (page == null && scroll == null) return null;
    return DataGridLink._(page: page, scroll: scroll);
  }

  /// True the first time only.
  bool claim() {
    if (_isApplied) return false;
    return _isApplied = true;
  }
}

/// Base state class for data grid screens. Manages shared lifecycle
/// responsibilities: PrintableArea capture listener, printable area scope
/// registration, and grid controller disposal.
abstract class BaseDataGridState<T extends StatefulWidget> extends State<T> {
  final DataGridController gridController = DataGridController();
  final GlobalKey gridKey = GlobalKey();
  final ScrollController verticalScrollController = ScrollController();
  final ColumnSizer columnSizer = ColumnSizer()
    ..iconsOuterPadding = const EdgeInsets.only(left: 4, right: AppConstants.tableCellInset - 1);
  PrintableAreaScope? printableAreaScope;

  @override
  @mustCallSuper
  void initState() {
    super.initState();
    PrintableArea.capturing.addListener(_onCapturingChanged);
    // Defer scope lookup until after initState so the inherited widget tree
    // is fully built and PrintableAreaScope.findIn can locate the ancestor
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      printableAreaScope = PrintableAreaScope.findIn(context);
      printableAreaScope?.registerHintsProvider(_pdfPageBreakHintsProvider);
    });
  }

  @override
  @mustCallSuper
  void dispose() {
    printableAreaScope?.unregisterHintsProvider(_pdfPageBreakHintsProvider);
    PrintableArea.capturing.removeListener(_onCapturingChanged);
    gridController.dispose();
    verticalScrollController.dispose();
    super.dispose();
  }

  /// The row stays swiped open while the delete is confirmed; removing it
  /// closes the swipe, so it only closes here when the delete is cancelled.
  Future<void> onSwipeDeleteTapped(
    BuildContext context,
    BaseDataGridSource source,
    Future<bool> Function() confirmDelete,
  ) async {
    unawaited(Feedback.forTap(context));
    if (!await confirmDelete()) source.notifyListeners();
  }

  /// Shows [link]'s page with [showPage], then its scroll position, unless it was already applied.
  void applyLink(DataGridLink? link, void Function(int page) showPage) {
    if (link == null || !link.claim()) return;
    if (link.page case final page?) showPage(page);
    if (link.scroll case final scroll?) jumpToLinkedScroll(verticalScrollController, scroll);
  }

  void _onCapturingChanged() => setState(() {});

  List<double> _pdfPageBreakHintsProvider(RenderBox captureBox) => dataGridPdfPageBreakHints(captureBox, gridKey);
}

/// Base DataGridSource providing shared pagination state and the
/// [updatePagination], [rows], and [performSorting] implementations.
/// Subclasses must assign [dataGridRows] in their rebuild methods.
abstract class BaseDataGridSource extends DataGridSource with SortableDataGridSource {
  @protected
  List<DataGridRow> dataGridRows = [];

  int _currentPage = 1;
  int _itemsPerPage = 10;

  @override
  List<DataGridRow> get rows {
    if (_itemsPerPage == -1) return dataGridRows;
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, dataGridRows.length);
    if (startIndex >= dataGridRows.length) return [];
    return dataGridRows.sublist(startIndex, endIndex);
  }

  @override
  Future<void> performSorting(List<DataGridRow> rows) async {
    _log.fine(
      'performSorting: totalRows=${dataGridRows.length}, currentPage=$_currentPage, itemsPerPage=$_itemsPerPage, sortedColumns=${sortedColumns.map((c) => '${c.name}:${c.sortDirection.name}').join(',')}',
    );
    sortDataGridRows(dataGridRows);
    // Syncfusion captures `rows` (_effectiveRows) from our `rows` getter BEFORE
    // calling performSorting, so it holds a pre-sort snapshot. We must repopulate
    // it from the now-sorted dataGridRows so the grid renders the correct order.
    if (_itemsPerPage == -1) {
      rows
        ..clear()
        ..addAll(dataGridRows);
    } else {
      final startIndex = (_currentPage - 1) * _itemsPerPage;
      final endIndex = (startIndex + _itemsPerPage).clamp(0, dataGridRows.length);
      rows
        ..clear()
        ..addAll(startIndex < dataGridRows.length ? dataGridRows.sublist(startIndex, endIndex) : []);
    }
  }

  int get totalRows => dataGridRows.length;

  void updatePagination({required int currentPage, required int itemsPerPage}) {
    _currentPage = currentPage;
    _itemsPerPage = itemsPerPage;
    notifyListeners();
  }
}
