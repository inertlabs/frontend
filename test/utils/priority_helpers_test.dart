import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/data/models/planner/category_model.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/utils/priority_helpers.dart';
import 'package:timezone/timezone.dart' as tz;

import '../mocks/mock_models.dart';

CourseModel _givenCourse({
  int id = 1,
  int courseGroup = 1,
  double credits = 3,
  double currentGrade = 85,
  int numHomeworkGraded = 5,
  int numHomeworkCompleted = 5,
}) {
  final today = DateTime.now().toUtc();
  return MockModels.createCourse(
    id: id,
    courseGroup: courseGroup,
    credits: credits,
    currentGrade: currentGrade,
    startDate: DateTime(today.year, today.month, today.day - 50),
    endDate: DateTime(today.year, today.month, today.day + 50),
    numHomework: 10,
    numHomeworkCompleted: numHomeworkCompleted,
    numHomeworkGraded: numHomeworkGraded,
  );
}

CategoryModel _givenCategory({int id = 1, double weight = 20, int numHomework = 7}) =>
    MockModels.createCategory(id: id, weight: weight, numHomework: numHomework);

double _suggest(
  CourseModel course,
  CategoryModel category, {
  List<CategoryModel>? courseCategories,
  List<CourseModel>? courses,
  bool isCountedInCategory = false,
}) {
  return PriorityHelpers.suggest(
    course: course,
    category: category,
    courseCategories: courseCategories ?? [category],
    courses: courses ?? [course],
    atRiskThreshold: 70,
    onTrackTolerance: 10,
    timeZone: tz.UTC,
    isCountedInCategory: isCountedInCategory,
  );
}

void main() {
  group('PriorityHelpers.suggest', () {
    test('an ungraded category in a weighted class suggests 2', () {
      // GIVEN
      final ungraded = _givenCategory(id: 2, weight: 0);

      // WHEN
      final priority = _suggest(_givenCourse(), ungraded, courseCategories: [_givenCategory(), ungraded]);

      // THEN
      expect(priority, 20);
    });

    test('a class without weights starts at 5', () {
      // GIVEN
      final category = _givenCategory(weight: 0);

      // WHEN
      final priority = _suggest(_givenCourse(), category);

      // THEN
      expect(priority, 50);
    });

    test('a category with fewer than 3 assignments reads as its whole weight', () {
      // WHEN
      final priority = _suggest(_givenCourse(), _givenCategory(numHomework: 2));

      // THEN
      expect(priority, 70, reason: '20% falls in the 15-25% band');
    });

    test('a category with 3 or more assignments splits its weight, the new one included', () {
      // WHEN
      final priority = _suggest(_givenCourse(), _givenCategory(numHomework: 3));

      // THEN
      expect(priority, 50, reason: '20 / 4 = 5% falls in the 5-10% band');
    });

    test('a saved assignment already in the category count is not counted again', () {
      // WHEN
      final priority = _suggest(_givenCourse(), _givenCategory(numHomework: 4), isCountedInCategory: true);

      // THEN
      expect(priority, 50, reason: '20 / 4 = 5% falls in the 5-10% band');
    });

    test('a saved assignment in a category of 3 reads as its whole weight', () {
      // WHEN
      final priority = _suggest(_givenCourse(), _givenCategory(numHomework: 3), isCountedInCategory: true);

      // THEN
      expect(
        priority,
        70,
        reason: 'with itself included the category has 3 assignments, so 20% falls in the 15-25% band',
      );
    });

    test('the base follows the share of the grade', () {
      // GIVEN
      final expectedByWeightAndCount = {
        (2.0, 7): 30.0,
        (20.0, 7): 40.0,
        (60.0, 7): 50.0,
        (100.0, 7): 60.0,
        (20.0, 1): 70.0,
        (30.0, 1): 80.0,
      };

      // WHEN
      final actual = {
        for (final (weight, count) in expectedByWeightAndCount.keys)
          (weight, count): _suggest(_givenCourse(), _givenCategory(weight: weight, numHomework: count)),
      };

      // THEN
      expect(actual, expectedByWeightAndCount);
    });

    test('a class below the at-risk threshold adds 2', () {
      // WHEN
      final priority = _suggest(_givenCourse(currentGrade: 65), _givenCategory());

      // THEN
      expect(priority, 60);
    });

    test('a class within the on-track tolerance of the threshold adds 1', () {
      // WHEN
      final priority = _suggest(_givenCourse(currentGrade: 75), _givenCategory());

      // THEN
      expect(priority, 50);
    });

    test('a class without graded work gets no grade adjustment', () {
      // WHEN
      final priority = _suggest(_givenCourse(currentGrade: 65, numHomeworkGraded: 0), _givenCategory());

      // THEN
      expect(priority, 40);
    });

    test('a class behind pace by more than the on-track tolerance adds 1', () {
      // WHEN
      final behind = _suggest(_givenCourse(numHomeworkCompleted: 3), _givenCategory());
      final withinTolerance = _suggest(_givenCourse(numHomeworkCompleted: 4), _givenCategory());

      // THEN
      expect(behind, 50, reason: '30% done against 50% of the time');
      expect(withinTolerance, 40, reason: '40% done against 50% of the time is within the tolerance');
    });

    test('a class with more credits than its term average adds 1', () {
      // GIVEN
      final course = _givenCourse(credits: 4);
      final courses = [course, _givenCourse(id: 2), _givenCourse(id: 3, courseGroup: 2, credits: 6)];

      // WHEN
      final priority = _suggest(course, _givenCategory(), courses: courses);

      // THEN
      expect(priority, 50, reason: 'the other term\'s class is left out of the average');
    });

    test('adjustments add at most 2', () {
      // GIVEN
      final course = _givenCourse(credits: 4, currentGrade: 65, numHomeworkCompleted: 3);

      // WHEN
      final priority = _suggest(course, _givenCategory(), courses: [course, _givenCourse(id: 2)]);

      // THEN
      expect(priority, 60);
    });

    test('a suggestion never goes above 9', () {
      // WHEN
      final priority = _suggest(_givenCourse(currentGrade: 65), _givenCategory(weight: 30, numHomework: 1));

      // THEN
      expect(priority, 90);
    });
  });
}
