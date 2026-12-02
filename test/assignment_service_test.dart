import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/assignment.dart';
import 'package:romlek/model/course.dart';
import 'package:romlek/model/class_schedule.dart';
import 'package:romlek/service/assignment_service.dart';
import 'package:romlek/service/course_service.dart';

void main() {
  final now = DateTime(2026, 11, 19, 10);

  group('AssignmentService', () {
    test('standalone assignments need no Course or timetable', () {
      final service = AssignmentService(courses: [], assignments: []);
      final first = service.addAssignment(id: 'a1', title: 'Read chapter 1');
      final second = service.addAssignment(
        id: 'a2', title: 'Practice Dart', subjectName: 'Mobile Development',
      );
      expect(first.courseId, isNull);
      expect(first.subjectName, isNull);
      expect(first.status, AssignmentStatus.pending);
      expect(first.dueDateTime, isNull);
      expect(service.getSubjectName('a2'), 'Mobile Development');
      expect(second.courseId, isNull);
      expect(service.courses, isEmpty);
      expect(service.getAssignments(), [first, second]);
      expect(service.getAssignments(unorganizedOnly: true), [first, second]);
      expect(() => service.addAssignment(id: 'a3', title: ''), throwsException);
      expect(
        () => service.addAssignment(id: 'a3', title: 'Read', courseId: ''),
        throwsException,
      );
      expect(service.assignments, [first, second]);
    });

    test('linking and unlinking preserve assignment identity and completion', () {
      final course = Course(id: 'c1', name: 'Mobile Development');
      final service = AssignmentService(courses: [course], assignments: []);
      final item = service.addAssignment(
        id: 'a1', title: 'Homework', subjectName: 'Dart', dueDateTime: now,
      );
      service.markCompleted(item.id, now);
      expect(
        () => service.updateAssignment(
          item.id, title: 'Changed', courseId: 'missing', subjectName: 'Other',
        ),
        throwsException,
      );
      expect(item.courseId, isNull);
      expect(item.title, 'Homework');
      expect(item.subjectName, 'Dart');
      expect(item.dueDateTime, now);
      service.updateAssignment(
        item.id, title: item.title, courseId: course.id,
        subjectName: 'Conflicting label', dueDateTime: item.dueDateTime,
      );
      expect(item.courseId, course.id);
      expect(item.subjectName, isNull);
      expect(service.getSubjectName(item.id), 'Mobile Development');
      course.rename('Flutter');
      expect(service.getSubjectName(item.id), 'Flutter');
      service.updateAssignment(
        item.id, title: item.title, subjectName: 'Independent work',
        dueDateTime: item.dueDateTime,
      );
      expect(item.courseId, isNull);
      expect(item.subjectName, 'Independent work');
      expect(item.id, 'a1');
      expect(item.status, AssignmentStatus.completed);
      expect(item.completedAt, now);
      expect(item.dueDateTime, now);
      service.updateAssignment(item.id, title: item.title);
      expect(item.subjectName, isNull);
    });

    test('assignment scopes separate standalone and timetable items', () {
      final schedule = ClassSchedule(id: 's1', name: 'Term 1', startDate: now);

      final empty = ClassSchedule(id: 's2', name: 'Empty', startDate: now);
      final service = AssignmentService(
        courses: [Course(id: 'c1', name: 'Dart'), Course(id: 'c2', name: 'SQL')],
        assignments: [],
      );
      final otherSchedule = ClassSchedule(id: 's3', name: 'Other', startDate: now);
      service.courses.clear();
      final courseService = CourseService(
        schedules: [schedule, empty, otherSchedule], courses: service.courses,
        assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: schedule.id, name: 'Dart');
      courseService.addCourse(id: 'c2', scheduleId: otherSchedule.id, name: 'SQL');

      final standalone = service.addAssignment(id: 'a1', title: 'Read');
      final linked = service.addAssignment(id: 'a2', title: 'Code', courseId: 'c1');
      final other = service.addAssignment(id: 'a3', title: 'SQL', courseId: 'c2');
      expect(service.getAssignments(), [standalone, linked, other]);
      expect(service.getAssignments(unorganizedOnly: true), [standalone]);
      expect(service.getAssignments(schedule: schedule), [linked]);
      expect(service.getAssignments(schedule: empty), isEmpty);
      expect(
        () => service.getAssignments(schedule: schedule, unorganizedOnly: true),
        throwsException,
      );
      service.getAssignments().clear();
      expect(service.assignments.length, 3);
      service.updateAssignment(standalone.id, title: standalone.title, courseId: 'c1');
      expect(service.getAssignments(unorganizedOnly: true), isEmpty);
      expect(service.getAssignments(schedule: schedule), [standalone, linked]);
      expect(courseService.moveCourse('c1', empty.id, from: now, to: now.add(const Duration(days: 1))), isTrue);
      expect(service.getAssignments(schedule: schedule), isEmpty);
      expect(service.getAssignments(schedule: empty), [standalone, linked]);
    });

    test('adds pending assignments with optional or past deadlines', () {
      final service = AssignmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assignments: [],
      );

      final assignment = service.addAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Flutter Homework',
      );
      expect(assignment.status, AssignmentStatus.pending);
      expect(assignment.completedAt, isNull);
      expect(service.getDeadlineStatus('a1', now), DeadlineStatus.noDeadline);
      service.addAssignment(
        id: 'a2',
        courseId: 'c1',
        title: 'Old Homework',
        dueDateTime: now.subtract(const Duration(days: 1)),
      );
      expect(service.getDeadlineStatus('a2', now), DeadlineStatus.overdue);
    });

    test('invalid additions do not change data', () {
      final service = AssignmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assignments: [],
      );

      expect(
        () => service.addAssignment(id: '', courseId: 'c1', title: 'Homework'),
        throwsException,
      );
      expect(
        () => service.addAssignment(
          id: 'a1',
          courseId: 'missing',
          title: 'Homework',
        ),
        throwsException,
      );
      expect(
        () => service.addAssignment(id: 'a1', courseId: 'c1', title: ''),
        throwsException,
      );
      expect(service.assignments, isEmpty);
      final assignment = service.addAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Flutter Homework',
      );
      expect(
        () => service.addAssignment(
          id: 'a1',
          courseId: 'c1',
          title: 'Flutter Homework',
        ),
        throwsException,
      );
      expect(service.assignments, [assignment]);
    });

    test(
      'complete, repeat complete, reopen and complete again follow timestamps',
      () {
        final service = AssignmentService(
          courses: [
            Course(id: 'c1', name: 'Mobile Development'),
            Course(id: 'c2', name: 'Database Systems'),
          ],
          assignments: [],
        );

        final assignment = service.addAssignment(
          id: 'a1',
          courseId: 'c1',
          title: 'Flutter Homework',
          dueDateTime: now.subtract(const Duration(hours: 1)),
        );
        service.markCompleted('a1', now);
        service.markCompleted('a1', now.add(const Duration(minutes: 1)));
        expect(assignment.completedAt, now);
        expect(service.getDeadlineStatus('a1', now), DeadlineStatus.completed);
        service.reopenAssignment('a1');
        expect(assignment.status, AssignmentStatus.pending);
        expect(assignment.completedAt, isNull);
        expect(service.getDeadlineStatus('a1', now), DeadlineStatus.overdue);
        service.reopenAssignment('a1');
        final later = now.add(const Duration(hours: 1));
        service.markCompleted('a1', later);
        expect(assignment.completedAt, later);
      },
    );

    test('editing preserves completion and can clear optional fields', () {
      final service = AssignmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assignments: [],
      );

      final assignment = service.addAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Flutter Homework',
        dueDateTime: now,
      );
      service.markCompleted('a1', now);
      service.updateAssignment(
        'a1',
        courseId: 'c2',
        title: 'SQL Homework',
        description: 'Practice joins',
        dueDateTime: now.add(const Duration(days: 1)),
      );
      expect(assignment.courseId, 'c2');
      expect(assignment.title, 'SQL Homework');
      expect(assignment.description, 'Practice joins');
      expect(assignment.status, AssignmentStatus.completed);
      expect(assignment.completedAt, now);
      service.updateAssignment('a1', courseId: 'c2', title: 'SQL Homework');
      expect(assignment.dueDateTime, isNull);
      expect(assignment.description, isNull);
      expect(assignment.completedAt, now);
    });

    test('invalid edits preserve all original fields', () {
      final service = AssignmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assignments: [],
      );

      final assignment = service.addAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Flutter Homework',
        dueDateTime: now,
      );
      expect(
        () => service.updateAssignment(
          'a1',
          courseId: 'missing',
          title: 'Changed',
        ),
        throwsException,
      );
      expect(
        () => service.updateAssignment('a1', courseId: 'c2', title: ''),
        throwsException,
      );
      expect(assignment.courseId, 'c1');
      expect(assignment.title, 'Flutter Homework');
      expect(assignment.dueDateTime, now);
    });

    test('deadline classification handles exact instant, today and future', () {
      final service = AssignmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assignments: [],
      );

      service.addAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Flutter Homework',
        dueDateTime: now,
      );
      expect(service.getDeadlineStatus('a1', now), DeadlineStatus.dueToday);
      expect(
        service.getDeadlineStatus('a1', now.add(const Duration(seconds: 1))),
        DeadlineStatus.overdue,
      );
      service.updateAssignment(
        'a1',
        courseId: 'c1',
        title: 'Homework',
        dueDateTime: now.add(const Duration(hours: 1)),
      );
      expect(service.getDeadlineStatus('a1', now), DeadlineStatus.dueToday);
      service.updateAssignment(
        'a1',
        courseId: 'c1',
        title: 'Homework',
        dueDateTime: now.add(const Duration(days: 1)),
      );
      expect(service.getDeadlineStatus('a1', now), DeadlineStatus.upcoming);
    });

    test(
      'queries filter by course and deletion preserves unrelated assignments',
      () {
        final service = AssignmentService(
          courses: [
            Course(id: 'c1', name: 'Mobile Development'),
            Course(id: 'c2', name: 'Database Systems'),
          ],
          assignments: [],
        );

        final first = service.addAssignment(
          id: 'a1',
          courseId: 'c1',
          title: 'Flutter Homework',
        );
        final second = service.addAssignment(
          id: 'a2',
          courseId: 'c2',
          title: 'SQL Homework',
        );
        expect(service.getAssignmentsByCourse('c1'), [first]);
        expect(
          () => service.getAssignmentsByCourse('missing'),
          throwsException,
        );
        service.deleteAssignment('a1');
        expect(service.assignments, [second]);
        expect(service.getAssignmentsByCourse('c1'), isEmpty);
      },
    );

    test('operations reject missing assignment IDs without changing data', () {
      final service = AssignmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assignments: [],
      );

      final assignment = service.addAssignment(
        id: 'a1',
        courseId: 'c1',
        title: 'Flutter Homework',
      );
      expect(
        () => service.updateAssignment(
          'missing',
          courseId: 'c1',
          title: 'Homework',
        ),
        throwsException,
      );
      expect(() => service.markCompleted('missing', now), throwsException);
      expect(() => service.reopenAssignment('missing'), throwsException);
      expect(() => service.deleteAssignment('missing'), throwsException);
      expect(() => service.getDeadlineStatus('missing', now), throwsException);
      expect(service.assignments, [assignment]);
      expect(assignment.status, AssignmentStatus.pending);
    });
  });
}
