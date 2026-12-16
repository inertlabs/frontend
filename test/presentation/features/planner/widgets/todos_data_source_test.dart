import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/category_model.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/data/sources/planner_item_data_source.dart';
import 'package:heliumapp/presentation/features/planner/widgets/todos_data_grid.dart';
import 'package:mocktail/mocktail.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';

import '../../../../mocks/mock_models.dart';

class _MockBuildContext extends Mock implements BuildContext {}

class _MockPlannerItemDataSource extends Mock implements PlannerItemDataSource {
  @override
  String toString({DiagnosticLevel minLevel = DiagnosticLevel.info}) => 'MockPlannerItemDataSource';
}

void main() {
  late _MockPlannerItemDataSource plannerItems;

  setUp(() {
    plannerItems = _MockPlannerItemDataSource();
    when(() => plannerItems.courses).thenReturn([MockModels.createCourse()]);
    when(() => plannerItems.categoriesMap).thenReturn({});
    when(() => plannerItems.isHomeworkCompleted(any())).thenReturn(false);
    when(() => plannerItems.visibleResourcesFor(any())).thenReturn([]);
  });

  setUpAll(() {
    registerFallbackValue(MockModels.createHomework());
  });

  TodosDataSource givenTodos(List<HomeworkModel> homeworks) {
    return TodosDataSource(
      homeworks: homeworks,
      context: _MockBuildContext(),
      dataSource: plannerItems,
      onTap: (_) {},
      onToggleCompleted: (_, _) {},
    );
  }

  group('TodosDataSource.homeworksInSortOrder', () {
    final early = MockModels.createHomework(id: 1, title: 'Zebra essay', start: DateTime.utc(2026, 11, 2, 17));
    final later = MockModels.createHomework(id: 2, title: 'Algebra quiz', start: DateTime.utc(2026, 11, 20, 17));

    test('lists every todo in the default due-date order', () {
      // GIVEN
      final todos = givenTodos([later, early]);

      // WHEN
      final ordered = todos.homeworksInSortOrder;

      // THEN
      expect(ordered.map((h) => h.id), [1, 2]);
    });

    test('follows the sort the table is showing', () async {
      // GIVEN
      final todos = givenTodos([early, later]);
      todos.sortedColumns
        ..clear()
        ..add(const SortColumnDetails(name: 'title', sortDirection: DataGridSortDirection.ascending));
      await todos.performSorting(todos.rows);

      // WHEN
      final ordered = todos.homeworksInSortOrder;

      // THEN
      expect(ordered.map((h) => h.title), ['Algebra quiz', 'Zebra essay']);
    });

    test('category sort keeps Uncategorized last in both directions', () async {
      // GIVEN
      when(() => plannerItems.categoriesMap).thenReturn({
        1: MockModels.createCategory(id: 1, title: 'Zoology'),
        2: MockModels.createCategory(id: 2, title: CategoryModel.uncategorizedTitle),
        3: MockModels.createCategory(id: 3, title: 'Art'),
      });
      final todos = givenTodos([
        MockModels.createHomework(id: 1, categoryId: 1),
        MockModels.createHomework(id: 2, categoryId: 2),
        MockModels.createHomework(id: 3, categoryId: 3),
      ]);

      // WHEN
      final ascending = await sortedIds(todos, 'category', DataGridSortDirection.ascending);
      final descending = await sortedIds(todos, 'category', DataGridSortDirection.descending);

      // THEN
      expect(ascending, [3, 1, 2]);
      expect(descending, [1, 3, 2]);
    });

    test('grade sort puts unfinished, then ungraded, then graded by score', () async {
      // GIVEN
      when(
        () => plannerItems.isHomeworkCompleted(any()),
      ).thenAnswer((invocation) => (invocation.positionalArguments.first as HomeworkModel).completed);
      final todos = givenTodos([
        MockModels.createHomework(id: 1, completed: true, currentGrade: '95/100'),
        MockModels.createHomework(id: 2, completed: true),
        MockModels.createHomework(id: 3, completed: false, currentGrade: '100/100'),
        MockModels.createHomework(id: 4, completed: true, currentGrade: '85/100'),
      ]);

      // WHEN
      final ascending = await sortedIds(todos, 'grade', DataGridSortDirection.ascending);

      // THEN
      expect(ascending, [3, 2, 4, 1]);
    });
  });
}

Future<List<int>> sortedIds(TodosDataSource todos, String column, DataGridSortDirection direction) async {
  todos.sortedColumns
    ..clear()
    ..add(SortColumnDetails(name: column, sortDirection: direction));
  await todos.performSorting(todos.rows);
  return todos.homeworksInSortOrder.map((h) => h.id).toList();
}
