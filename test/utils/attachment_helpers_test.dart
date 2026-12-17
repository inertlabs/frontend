import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliumapp/utils/attachment_helpers.dart';

import '../mocks/mock_models.dart';

void main() {
  final homework = MockModels.createHomework(id: 1, courseId: 10, resourceIds: [20, 21]);
  final course = MockModels.createCourse(id: 10, title: 'Biology', color: const Color(0xFF00FF00));
  final labManual = MockModels.createResource(id: 20, title: 'Lab Manual');
  final textbook = MockModels.createResource(id: 21, title: 'Campbell Biology');
  const resourceColor = Color(0xFFFF0000);

  final ownRubric = MockModels.createAttachment(id: 100, title: 'rubric.pdf', homework: 1);
  final ownBrief = MockModels.createAttachment(id: 105, title: 'brief.pdf', homework: 1);
  final otherHomeworkAttachment = MockModels.createAttachment(id: 101, homework: 2);
  final syllabus = MockModels.createAttachment(id: 102, title: 'syllabus.pdf', course: 10);
  final otherCourseAttachment = MockModels.createAttachment(id: 103, course: 11);
  final textbookChapter = MockModels.createAttachment(id: 104, title: 'chapter 2.pdf', resource: 21);
  final labSheet = MockModels.createAttachment(id: 106, title: 'answers.pdf', resource: 20);
  final otherResourceAttachment = MockModels.createAttachment(id: 107, resource: 99);
  final attachments = [
    ownRubric,
    ownBrief,
    otherHomeworkAttachment,
    syllabus,
    otherCourseAttachment,
    textbookChapter,
    labSheet,
    otherResourceAttachment,
  ];

  group('AttachmentGroups.forHomework', () {
    test('lists its own without a heading, then its class, then each resource by title, each by title', () {
      // WHEN
      final groups = AttachmentGroups.forHomework(
        homework,
        attachments,
        course: course,
        resources: [labManual, textbook],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups.map((g) => g.heading?.title), [null, 'Biology', 'Campbell Biology', 'Lab Manual']);
      expect(groups.map((g) => g.heading?.icon), [
        null,
        Icons.school_outlined,
        Icons.book_outlined,
        Icons.book_outlined,
      ]);
      expect(groups[0].attachments, [ownBrief, ownRubric]);
      expect(groups[1].attachments, [syllabus]);
      expect(groups[2].attachments, [textbookChapter]);
      expect(groups[3].attachments, [labSheet]);
    });

    test('heads the class with its icon and color, and each resource with the resource color', () {
      // WHEN
      final groups = AttachmentGroups.pulledThroughForHomework(
        attachments,
        course: course,
        resources: [textbook],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups[0].heading, (title: 'Biology', icon: Icons.school_outlined, iconColor: const Color(0xFF00FF00)));
      expect(groups[1].heading, (title: 'Campbell Biology', icon: Icons.book_outlined, iconColor: resourceColor));
    });

    test('pulled-through groups leave out the assignment\'s own', () {
      // WHEN
      final groups = AttachmentGroups.pulledThroughForHomework(
        attachments,
        course: course,
        resources: [labManual, textbook],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups.map((g) => g.heading?.title), ['Biology', 'Campbell Biology', 'Lab Manual']);
    });

    test('leaves out sources with no attachments', () {
      // GIVEN
      final classOnly = [syllabus, otherResourceAttachment];

      // WHEN
      final groups = AttachmentGroups.forHomework(
        homework,
        classOnly,
        course: course,
        resources: [labManual, textbook],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups.map((g) => g.heading?.title), ['Biology']);
    });

    test('a resource that isn\'t shown pulls nothing through', () {
      // WHEN
      final groups = AttachmentGroups.forHomework(
        homework,
        attachments,
        course: course,
        resources: [textbook],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups.expand((g) => g.attachments), isNot(contains(labSheet)));
    });
  });

  group('AttachmentGroups.forCourse', () {
    test('lists its own without a heading, then each of its resources by title, each by title', () {
      // WHEN
      final groups = AttachmentGroups.forCourse(
        10,
        attachments,
        resources: [labManual, textbook],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups.map((g) => g.heading?.title), [null, 'Campbell Biology', 'Lab Manual']);
      expect(groups.map((g) => g.attachments), [
        [syllabus],
        [textbookChapter],
        [labSheet],
      ]);
      expect(groups[1].heading!.icon, Icons.book_outlined);
      expect(groups[1].heading!.iconColor, resourceColor);
    });

    test('leaves out resources it is not given and resources with no attachments', () {
      // WHEN
      final groups = AttachmentGroups.forCourse(
        10,
        attachments,
        resources: [
          textbook,
          MockModels.createResource(id: 22, title: 'Atlas'),
        ],
        resourceColor: resourceColor,
      );

      // THEN
      expect(groups.map((g) => g.heading?.title), [null, 'Campbell Biology']);
    });

    test('lists only its own, without a heading, when its resources have none', () {
      // WHEN
      final groups = AttachmentGroups.forCourse(10, [syllabus], resources: const [], resourceColor: resourceColor);

      // THEN
      expect(groups.single.heading, isNull);
      expect(groups.single.attachments, [syllabus]);
    });

    test('lists only its resources\' attachments when it has none of its own', () {
      // WHEN
      final groups = AttachmentGroups.forCourse(12, attachments, resources: [labManual], resourceColor: resourceColor);

      // THEN
      expect(groups.single.heading!.title, 'Lab Manual');
      expect(groups.single.attachments, [labSheet]);
    });
  });

  group('AttachmentGroups.forResource', () {
    test('lists only the resource\'s own attachments, without a heading', () {
      // WHEN
      final groups = AttachmentGroups.forResource(21, attachments);

      // THEN
      expect(groups.single.heading, isNull);
      expect(groups.single.attachments, [textbookChapter]);
    });

    test('is empty when the resource has no attachments', () {
      // WHEN
      final groups = AttachmentGroups.forResource(22, attachments);

      // THEN
      expect(groups, isEmpty);
    });
  });

  group('AttachmentGroups.pulledThroughCount', () {
    test('adds the class and every shown resource on the assignment', () {
      // WHEN
      final count = AttachmentGroups.pulledThroughCount(attachments, course: course, resources: [labManual, textbook]);

      // THEN
      expect(count, 3, reason: 'resource 99 and class 11 aren\'t on this assignment');
    });

    test('leaves out a resource that isn\'t shown', () {
      // WHEN
      final count = AttachmentGroups.pulledThroughCount(attachments, course: course, resources: [textbook]);

      // THEN
      expect(count, 2);
    });
  });
}
