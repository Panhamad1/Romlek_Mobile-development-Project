import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/assessment.dart';
import 'package:romlek/model/class_schedule.dart';
import 'package:romlek/model/class_session.dart';
import 'package:romlek/service/assignment_service.dart';
import 'package:romlek/service/assessment_service.dart';
import 'package:romlek/service/calendar_service.dart';
import 'package:romlek/service/course_service.dart';
import 'package:romlek/service/timetable_service.dart';

void main(){
  group('CalendarService', () {
    test('combines all item types, filters scopes and does not duplicate records', () {
      final from = DateTime(2026, 11, 19);
      final to = DateTime(2026, 12, 1);
      final first = ClassSchedule(id: 's1', name: 'Term 1', startDate: from);
      final second = ClassSchedule(id: 's2', name: 'Evening', startDate: from);
      final courses = CourseService(schedules: [first, second], courses: [], assignments: [], assessments: []);
      courses.addCourse(id: 'c1', scheduleId: 's1', name: 'Dart');
      courses.addCourse(id: 'c2', scheduleId: 's2', name: 'SQL');
      final assignments = AssignmentService(courses: courses.courses, assignments: courses.assignments);
      final assessments = AssessmentService(courses: courses.courses, assessments: courses.assessments);
      final timetable = TimetableService(schedules: courses.schedules, courses: courses.courses);
      final calendar = CalendarService(assignmentService: assignments, assessmentService: assessments, timetableService: timetable);
      final standalone = assignments.addAssignment(id: 'a1', title: 'Homework', dueDateTime: from);
      final linked = assignments.addAssignment(id: 'a2', title: 'Homework', courseId: 'c1', dueDateTime: from);
      assignments.addAssignment(id: 'a3', title: 'No deadline');
      assignments.addAssignment(id: 'a4', title: 'At exclusive end', dueDateTime: to);
      final quiz = assessments.addAssessment(id: 'q1', title: 'Quiz', type: AssessmentType.quiz,
        dateTime: DateTime(2026, 11, 20, 9));
      assessments.addAssessment(id: 'e1', title: 'Exam', type: AssessmentType.exam,
        dateTime: DateTime(2026, 11, 21, 9), courseId: 'c2');
      timetable.addSession('s1', ClassSession(id: 'w1', courseId: 'c1', type: ClassSessionType.weekly,
        weekday: DateTime.monday, startMinutes: 480, endMinutes: 600), from: from, to: to);
      timetable.addMakeup('s2', ClassSession(id: 'm1', courseId: 'c2', type: ClassSessionType.makeup,
        date: DateTime(2026, 11, 22), startMinutes: 480, endMinutes: 600), from: from, to: to);
      final all = calendar.getItems(from, to);
      expect(all.map((item) => item.sortKey).toList(), [
        'assignment:a1', 'assignment:a2', 'assessment:q1', 'assessment:e1',
        'class:m1', 'class:w1', 'class:w1',
      ]);
      expect(all.first.assignment, same(standalone));
      expect(all[1].assignment, same(linked));
      expect(all[2].assessment, same(quiz));
      expect(all[5].dateTime, DateTime(2026, 11, 23, 8));
      expect(all[6].dateTime, DateTime(2026, 11, 30, 8));
      expect(calendar.getItems(from, to, unorganizedOnly: true).map((item) => item.sortKey).toList(),
        ['assignment:a1', 'assessment:q1']);
      expect(calendar.getItems(from, to, scheduleId: 's1').map((item) => item.sortKey).toList(),
        ['assignment:a2', 'class:w1', 'class:w1']);
      expect(calendar.getItems(from, to, scheduleId: 's2').map((item) => item.sortKey).toList(),
        ['assessment:e1', 'class:m1']);
      calendar.getItems(from, to);
      expect(assignments.assignments.length, 4);
      expect(assessments.assessments.length, 2);
      expect(first.sessions.length, 1);
      expect(second.sessions.length, 1);
    });

    test('standalone deadlines, quizzes and exams work without timetables', () {
      final from = DateTime(2026, 11, 19);
      final to = DateTime(2026, 11, 20);
      final assignments = AssignmentService(courses: [], assignments: []);
      final assessments = AssessmentService(courses: [], assessments: []);
      final calendar = CalendarService(assignmentService: assignments, assessmentService: assessments,
        timetableService: TimetableService(schedules: [], courses: []));
      expect(calendar.getItems(from, to), isEmpty);
      assignments.addAssignment(id: 'a1', title: 'No deadline');
      assignments.addAssignment(id: 'a2', title: 'Deadline', dueDateTime: from);
      assessments.addAssessment(id: 'q1', title: 'Quiz', type: AssessmentType.quiz, dateTime: from.add(const Duration(hours: 1)));
      assessments.addAssessment(id: 'e1', title: 'Exam', type: AssessmentType.exam, dateTime: from.add(const Duration(hours: 2)));
      expect(calendar.getItems(from, to).map((item) => item.sortKey).toList(),
        ['assignment:a2', 'assessment:q1', 'assessment:e1']);
      expect(calendar.getItems(from, to, unorganizedOnly: true).length, 3);
      expect(() => calendar.getItems(to, from), throwsException);
      expect(() => calendar.getItems(from, to, scheduleId: 'missing'), throwsException);
      expect(() => calendar.getItems(from, to, scheduleId: 'missing', unorganizedOnly: true), throwsException);
      expect(calendar.getItems(from, from), isEmpty);
    });

    test('unavailable dates remain labeled, never active, and follow current bounds', () {
      final from = DateTime(2026, 11, 19);
      final to = DateTime(2026, 12, 1);
      final courses = CourseService(schedules: [], courses: [], assignments: [], assessments: []);
      final timetable = TimetableService(schedules: courses.schedules, courses: courses.courses);
      timetable.addSchedule(id: 's1', name: 'Term 1', startDate: from);
      courses.addCourse(id: 'c1', scheduleId: 's1', name: 'Dart');
      timetable.addSession('s1', ClassSession(id: 'w1', courseId: 'c1', type: ClassSessionType.weekly,
        weekday: DateTime.monday, startMinutes: 480, endMinutes: 600), from: from, to: to);
      final calendar = CalendarService(
        assignmentService: AssignmentService(courses: courses.courses, assignments: courses.assignments),
        assessmentService: AssessmentService(courses: courses.courses, assessments: courses.assessments),
        timetableService: timetable,
      );
      final day = DateTime(2026, 11, 23);
      timetable.markUnavailable('s1', 'w1', day, reason: 'Lecturer unavailable');
      final entries = calendar.getItems(day, day.add(const Duration(days: 1)));
      expect(entries.length, 1);
      expect(entries.single.isUnavailable, isTrue);
      expect(entries.single.unavailableReason, 'Lecturer unavailable');
      expect(timetable.getClassOccurrences('s1', day, day.add(const Duration(days: 1))), isEmpty);
      expect(timetable.findConflicts(from, to), isEmpty);
      expect(calendar.getItems(day, to, unorganizedOnly: true), isEmpty);
      expect(calendar.getItems(DateTime(2026, 11, 23, 9), DateTime(2026, 11, 23, 10)).single.isUnavailable, isTrue);
      expect(timetable.updateSchedule('s1', name: 'Term 1', startDate: from,
        endDate: DateTime(2026, 11, 22), from: from, to: to), isTrue);
      expect(calendar.getItems(day, to), isEmpty);
      expect(timetable.updateSchedule('s1', name: 'Term 1', startDate: from, from: from, to: to), isTrue);
      expect(timetable.endWeeklySession('s1', 'w1', day), isTrue);
      expect(calendar.getItems(day, to), isEmpty);
      expect(timetable.endWeeklySession('s1', 'w1', to), isTrue);
      expect(timetable.restoreUnavailable('s1', 'w1', day), isTrue);
      expect(calendar.getItems(day, day.add(const Duration(days: 1))).single.isUnavailable, isFalse);
    });

    test('deadline instants and class intervals respect exact range boundaries', () {
      final day = DateTime(2026, 11, 21);
      final courses = CourseService(schedules: [], courses: [], assignments: [], assessments: []);
      final timetable = TimetableService(schedules: courses.schedules, courses: courses.courses);
      timetable.addSchedule(id: 's1', name: 'Term 1', startDate: day);
      courses.addCourse(id: 'c1', scheduleId: 's1', name: 'Dart');
      final assignments = AssignmentService(courses: courses.courses, assignments: courses.assignments);
      final assessments = AssessmentService(courses: courses.courses, assessments: courses.assessments);
      final calendar = CalendarService(assignmentService: assignments, assessmentService: assessments, timetableService: timetable);
      final from = DateTime(2026, 11, 21, 9);
      final to = DateTime(2026, 11, 21, 10);
      assignments.addAssignment(id: 'a1', title: 'At start', dueDateTime: from);
      assignments.addAssignment(id: 'a2', title: 'At end', dueDateTime: to);
      assessments.addAssessment(id: 'q1', title: 'Before', type: AssessmentType.quiz, dateTime: from.subtract(const Duration(seconds: 1)));
      assessments.addAssessment(id: 'e1', title: 'At end', type: AssessmentType.exam, dateTime: to);
      timetable.addMakeup('s1', ClassSession(id: 'm1', courseId: 'c1', type: ClassSessionType.makeup,
        date: day, startMinutes: 480, endMinutes: 540), from: day, to: day.add(const Duration(days: 1)));
      timetable.addMakeup('s1', ClassSession(id: 'm2', courseId: 'c1', type: ClassSessionType.makeup,
        date: day, startMinutes: 540, endMinutes: 600), from: day, to: day.add(const Duration(days: 1)));
      expect(calendar.getItems(from, to).map((item) => item.sortKey).toList(), ['assignment:a1', 'class:m2']);
      expect(calendar.getItems(from.add(const Duration(minutes: 30)), to).single.sortKey, 'class:m2');
      expect(calendar.getItems(to, to), isEmpty);
      expect(timetable.findConflicts(day, day.add(const Duration(days: 1))), isEmpty);
    });
  });
}
