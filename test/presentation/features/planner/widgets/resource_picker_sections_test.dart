import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/presentation/features/planner/widgets/resource_picker_sections.dart';

import '../../../../mocks/mock_models.dart';

void main() {
  final textbooks = MockModels.createResourceGroup(id: 1, title: 'Textbooks');
  final links = MockModels.createResourceGroup(id: 2, title: 'Links');
  final course = MockModels.createCourse(id: 7, title: 'Biology');

  test('class-linked resources come first under the class, set apart from the groups', () {
    // GIVEN
    final labManual = MockModels.createResource(id: 1, title: 'Lab Manual', resourceGroup: 1, courses: [7]);
    final calculus = MockModels.createResource(id: 2, title: 'Calculus', resourceGroup: 1, courses: [8]);
    final portal = MockModels.createResource(id: 3, title: 'Portal', resourceGroup: 2, courses: []);

    // WHEN
    final sections = resourcePickerSections(
      resources: [portal, calculus, labManual],
      groups: [textbooks, links],
      course: course,
    );

    // THEN
    expect([for (final section in sections) section.title], ['Biology', 'Links', 'Textbooks']);
    expect(sections[0].items, [labManual]);
    expect(sections[0].dividerAfter, isTrue);
    expect(sections[1].items, [portal]);
    expect(sections[2].items, [calculus], reason: 'a class-linked resource shows once, under the class');
  });

  test('without class-linked resources only the groups show', () {
    // GIVEN
    final calculus = MockModels.createResource(id: 2, title: 'Calculus', resourceGroup: 1, courses: [8]);

    // WHEN
    final sections = resourcePickerSections(resources: [calculus], groups: [textbooks, links], course: course);

    // THEN
    expect([for (final section in sections) section.title], ['Textbooks'], reason: 'an empty group is left out');
  });

  test('a class section with no other resources has no divider', () {
    // GIVEN
    final labManual = MockModels.createResource(id: 1, title: 'Lab Manual', resourceGroup: 1, courses: [7]);

    // WHEN
    final sections = resourcePickerSections(resources: [labManual], groups: [textbooks], course: course);

    // THEN
    expect(sections.single.title, 'Biology');
    expect(sections.single.dividerAfter, isFalse);
  });

  test('with no class selected every resource is under its group', () {
    // GIVEN
    final labManual = MockModels.createResource(id: 1, title: 'Lab Manual', resourceGroup: 1, courses: [7]);

    // WHEN
    final sections = resourcePickerSections(resources: [labManual], groups: [textbooks], course: null);

    // THEN
    expect(sections.single.title, 'Textbooks');
  });
}
