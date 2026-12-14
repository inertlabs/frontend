import 'package:flutter/material.dart';
import 'package:heliumapp/data/models/planner/attachment_model.dart';
import 'package:heliumapp/data/models/planner/course_model.dart';
import 'package:heliumapp/data/models/planner/homework_model.dart';
import 'package:heliumapp/data/models/planner/resource_model.dart';
import 'package:heliumapp/utils/sort_helpers.dart';

/// The class or resource an [AttachmentGroup] comes from, shown above its
/// attachments.
typedef AttachmentGroupHeading = ({String title, IconData icon, Color iconColor});

/// Attachments from one source, under its heading; the item's own attachments
/// have none.
typedef AttachmentGroup = ({AttachmentGroupHeading? heading, List<AttachmentModel> attachments});

/// Groups and counts attachments by where they come from: an item's own, or
/// pulled through from the class or resources it belongs to. An assignment
/// pulls through only from its [CourseModel] and [ResourceModel]s that are
/// loaded, so a resource in a hidden group pulls nothing through.
class AttachmentGroups {
  AttachmentGroups._();

  /// The assignment's own attachments, then those it pulls through, leaving
  /// out sources with none.
  static List<AttachmentGroup> forHomework(
    HomeworkModel homework,
    List<AttachmentModel> attachments, {
    required CourseModel? course,
    required List<ResourceModel> resources,
    required Color resourceColor,
  }) => [
    ..._group(null, attachments.where((a) => a.homework == homework.id)),
    ...pulledThroughForHomework(attachments, course: course, resources: resources, resourceColor: resourceColor),
  ];

  /// The attachments an assignment pulls through: its [course]'s, then each of
  /// its [resources]' by title, leaving out sources with none.
  static List<AttachmentGroup> pulledThroughForHomework(
    List<AttachmentModel> attachments, {
    required CourseModel? course,
    required List<ResourceModel> resources,
    required Color resourceColor,
  }) {
    return [
      if (course != null)
        ..._group((
          title: course.title,
          icon: Icons.school_outlined,
          iconColor: course.color,
        ), attachments.where((a) => a.course == course.id)),
      ..._resourceGroups(attachments, resources, resourceColor),
    ];
  }

  /// The class's own attachments, then each of its [resources]' by title,
  /// leaving out sources with none.
  static List<AttachmentGroup> forCourse(
    int courseId,
    List<AttachmentModel> attachments, {
    required List<ResourceModel> resources,
    required Color resourceColor,
  }) => [
    ..._group(null, attachments.where((a) => a.course == courseId)),
    ..._resourceGroups(attachments, resources, resourceColor),
  ];

  static List<AttachmentGroup> forResource(int resourceId, List<AttachmentModel> attachments) =>
      _group(null, attachments.where((a) => a.resource == resourceId));

  /// How many attachments an assignment shows beyond its own: its [course]'s
  /// and its [resources]'.
  static int pulledThroughCount(
    List<AttachmentModel> attachments, {
    required CourseModel? course,
    required List<ResourceModel> resources,
  }) {
    final resourceIds = {for (final resource in resources) resource.id};
    return attachments
        .where((a) => (course != null && a.course == course.id) || resourceIds.contains(a.resource))
        .length;
  }

  static List<AttachmentGroup> _resourceGroups(
    List<AttachmentModel> attachments,
    List<ResourceModel> resources,
    Color resourceColor,
  ) {
    final sortedResources = List.of(resources);
    Sort.byTitle(sortedResources);
    return [
      for (final resource in sortedResources)
        ..._group((
          title: resource.title,
          icon: Icons.book_outlined,
          iconColor: resourceColor,
        ), attachments.where((a) => a.resource == resource.id)),
    ];
  }

  static List<AttachmentGroup> _group(AttachmentGroupHeading? heading, Iterable<AttachmentModel> attachments) {
    final list = attachments.toList();
    if (list.isEmpty) return const [];
    Sort.byTitle(list);
    return [(heading: heading, attachments: list)];
  }
}
