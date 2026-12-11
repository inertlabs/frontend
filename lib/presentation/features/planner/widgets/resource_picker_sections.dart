import 'package:flutter/material.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/data/models/planner/resource_group_model.dart';
import 'package:heliumapp/data/models/planner/resource_model.dart';
import 'package:heliumapp/presentation/ui/components/select_field.dart';
import 'package:heliumapp/utils/sort_helpers.dart';

/// The assignment resource picker's sections: the resources linked to
/// [course] under its name, set apart, then every other resource under its
/// group, groups and resources by title. Empty sections are left out.
List<SelectFieldSection<ResourceModel>> resourcePickerSections({
  required List<ResourceModel> resources,
  required List<ResourceGroupModel> groups,
  required CourseModel? course,
}) {
  final classResources = [
    for (final resource in resources)
      if (course != null && resource.courses.contains(course.id)) resource,
  ];
  Sort.byTitle(classResources);
  final sortedGroups = List.of(groups);
  Sort.byTitle(sortedGroups);

  final groupSections = <SelectFieldSection<ResourceModel>>[];
  for (final group in sortedGroups) {
    final groupResources = [
      for (final resource in resources)
        if (resource.resourceGroup == group.id && !classResources.contains(resource)) resource,
    ];
    if (groupResources.isEmpty) continue;
    Sort.byTitle(groupResources);
    groupSections.add(SelectFieldSection(title: group.title, items: groupResources));
  }

  return [
    if (classResources.isNotEmpty)
      SelectFieldSection(
        title: course!.title,
        items: classResources,
        dividerAfter: groupSections.isNotEmpty,
        icon: Icons.school_outlined,
        iconColor: course.color,
      ),
    ...groupSections,
  ];
}
