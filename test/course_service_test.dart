import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/assessment.dart';
import 'package:romlek/model/assignment.dart';
import 'package:romlek/model/class_schedule.dart';
import 'package:romlek/model/class_session.dart';
import 'package:romlek/service/course_service.dart';
import 'package:romlek/service/timetable_service.dart';
import 'package:romlek/service/assignment_service.dart';
import 'package:romlek/service/assessment_service.dart';

void main() {
  group('CourseService', () {
    test('names are unique per timetable and moves reject destination duplicates', () {
      final from = DateTime(2026, 11, 1);
      final to = DateTime(2026, 12, 1);
      final first = ClassSchedule(id: 's1', name: 'Term 1', startDate: from);
      final second = ClassSchedule(id: 's2', name: 'Term 2', startDate: from);
      final service = CourseService(schedules: [first, second], courses: [], assignments: [], assessments: []);
      final math = service.addCourse(id: 'c1', scheduleId: 's1', name: 'Mathematics');
      final otherMath = service.addCourse(id: 'c2', scheduleId: 's2', name: ' mathematics ');
      expect(service.courses.length, 2);
      expect(() => service.addCourse(id: 'c3', scheduleId: 's1', name: ' MATHEMATICS '), throwsException);
      service.renameCourse(math.id, ' MATHEMATICS ');
      expect(math.name, 'MATHEMATICS');
      final timetable = TimetableService(schedules: service.schedules, courses: service.courses);
      timetable.addSession('s1', ClassSession(id: 'w1', courseId: math.id,
        type: ClassSessionType.weekly, weekday: DateTime.monday, startMinutes: 480, endMinutes: 600),
        from: from, to: to);
      final assignment = Assignment(id: 'a1', title: 'Homework', courseId: math.id);
      service.assignments.add(assignment);
      expect(() => service.previewMoveCourse(math.id, 's2', from: from, to: to), throwsException);
      expect(() => service.moveCourse(math.id, 's2', from: from, to: to, saveAnyway: true), throwsException);
      expect(first.courseIds, [math.id]);
      expect(second.courseIds, [otherMath.id]);
      expect(first.sessions.single.id, 'w1');
      expect(second.sessions, isEmpty);
      expect(assignment.courseId, math.id);
      service.renameCourse(otherMath.id, 'Physics');
      expect(service.moveCourse(math.id, 's2', from: from, to: to), isTrue);
      expect(first.courseIds, isEmpty);
      expect(second.courseIds, [otherMath.id, math.id]);
      expect(() => service.renameCourse(math.id, ' physics '), throwsException);
      expect(math.name, 'MATHEMATICS');
      expect(service.moveCourse(math.id, 's2', from: from, to: to), isTrue);
    });

    test('deleting a timetable preserves items from every Course as standalone', () {
      final date = DateTime(2026, 11, 19, 10);
      final schedule = ClassSchedule(id: 's1', name: 'Term 1', startDate: date);
      final courseService = CourseService(
        schedules: [schedule], courses: [], assignments: [], assessments: [],
      );
      final first = courseService.addCourse(id: 'c1', scheduleId: 's1', name: 'Dart');
      final second = courseService.addCourse(id: 'c2', scheduleId: 's1', name: 'SQL');
      final assignmentService = AssignmentService(
        courses: courseService.courses, assignments: courseService.assignments,
      );
      final assessmentService = AssessmentService(
        courses: courseService.courses, assessments: courseService.assessments,
      );
      final homework = assignmentService.addAssignment(
        id: 'a1', title: 'Homework', courseId: first.id,
        dueDateTime: date, description: 'Practice',
      );
      assignmentService.markCompleted(homework.id, date);
      final quiz = assessmentService.addAssessment(
        id: 'q1', title: 'Quiz', type: AssessmentType.quiz, dateTime: date,
        courseId: second.id, notes: 'Bring a pen', preparationNotes: 'Review joins',
      );
      final standalone = assignmentService.addAssignment(
        id: 'a2', title: 'Read', subjectName: 'Personal study',
      );
      final standaloneQuiz = assessmentService.addAssessment(
        id: 'q2', title: 'Practice Quiz', type: AssessmentType.quiz,
        dateTime: date, subjectName: 'Independent study',
      );
      courseService.renameCourse(first.id, 'Flutter');
      expect(() => schedule.courseIds.add('missing'), throwsUnsupportedError);
      expect(() => courseService.deleteSchedule('missing', confirmed: true), throwsException);
      expect(homework.courseId, first.id);
      expect(quiz.courseId, second.id);
      expect(homework.subjectName, isNull);

      expect(courseService.deleteSchedule('s1', confirmed: false), isFalse);
      expect(homework.courseId, first.id);
      expect(quiz.courseId, second.id);
      expect(courseService.deleteSchedule('s1', confirmed: true), isTrue);
      expect(courseService.schedules, isEmpty);
      expect(courseService.courses, isEmpty);
      expect(homework.courseId, isNull);
      expect(homework.subjectName, 'Flutter');
      expect(homework.status, AssignmentStatus.completed);
      expect(homework.completedAt, date);
      expect(homework.dueDateTime, date);
      expect(homework.description, 'Practice');
      expect(quiz.courseId, isNull);
      expect(quiz.subjectName, 'SQL');
      expect(quiz.dateTime, date);
      expect(quiz.notes, 'Bring a pen');
      expect(quiz.preparationNotes, 'Review joins');
      expect(standalone.subjectName, 'Personal study');
      expect(standaloneQuiz.subjectName, 'Independent study');
      expect(assignmentService.getAssignments(), [homework, standalone]);
      expect(assignmentService.getAssignments(unorganizedOnly: true), [homework, standalone]);
      expect(assessmentService.getAssessments(), [quiz, standaloneQuiz]);
      expect(assessmentService.getAssessments(unorganizedOnly: true), [quiz, standaloneQuiz]);
    });

    test('course move previews conflicts and requires Save Anyway', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );
      final other = service.addCourse(
        id: 'course-2',
        scheduleId: second.id,
        name: 'Database Systems',
      );
      first.endDate = DateTime(2026, 11, 20);
      second.startDate = first.startDate;
      final makeup = ClassSession(
        id: 'm1',
        courseId: course.id,
        type: ClassSessionType.makeup,
        date: DateTime(2026, 11, 23),
        startMinutes: 480,
        endMinutes: 600,
      );
      timetableService.addSession(first.id, makeup, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
      timetableService.addSession(second.id, ClassSession(
          id: 'w1',
          courseId: other.id,
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
        ), from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
      final from = DateTime(2026, 11, 19);
      final to = DateTime(2026, 12, 1);
      final warnings = service.previewMoveCourse(
        course.id,
        second.id,
        from: from,
        to: to,
      );
      expect(warnings.any((warning) => warning.contains('overlaps')), isTrue);
      expect(
        service.moveCourse(course.id, second.id, from: from, to: to),
        isFalse,
      );
      expect(first.sessions.map((session) => session.id).toList(), [makeup.id]);
      expect(
        service.moveCourse(
          course.id,
          second.id,
          from: from,
          to: to,
          saveAnyway: true,
        ),
        isTrue,
      );
      expect(second.courseIds, [other.id, course.id]);
      expect(second.sessions.last.id, makeup.id);
    });

    test(
      'moves the Course and its sessions while preserving related records',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        second.startDate = first.startDate;
        final weekly = ClassSession(
          id: 'w1',
          courseId: course.id,
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          preparationNotes: 'Review lists',
        );
        final makeup = ClassSession(
          id: 'm1',
          courseId: course.id,
          type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 21),
          startMinutes: 600,
          endMinutes: 660,
        );
        timetableService.addSession(first.id, weekly, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        timetableService.addSession(first.id, makeup, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        final assignment = Assignment(
          id: 'a1',
          courseId: course.id,
          title: 'Flutter Homework',
        );
        final assessment = Assessment(
          id: 'q1',
          courseId: course.id,
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: DateTime(2026, 11, 19, 10),
        );
        service.assignments.add(assignment);
        service.assessments.add(assessment);
        final from = DateTime(2026, 11, 19);
        final to = DateTime(2026, 12, 1);
        expect(
          service.previewMoveCourse(course.id, second.id, from: from, to: to),
          isEmpty,
        );
        expect(
          service.moveCourse(
            course.id,
            second.id,
            from: from,
            to: to,
            confirmed: false,
          ),
          isFalse,
        );
        expect(first.courseIds, [course.id]);
        expect(
          service.moveCourse(course.id, second.id, from: from, to: to),
          isTrue,
        );
        expect(first.courseIds, isEmpty);
        expect(first.sessions, isEmpty);
        expect(second.courseIds, [course.id]);
        expect(second.sessions.map((session) => session.id).toList(), [weekly.id, makeup.id]);
        expect(second.sessions.first.id, weekly.id);
        expect(weekly.preparationNotes, 'Review lists');
        expect(service.assignments.single, same(assignment));
        expect(service.assessments.single, same(assessment));
        expect(service.courses.single, same(course));
        expect(
          service.moveCourse(course.id, second.id, from: from, to: to),
          isTrue,
        );
        expect(second.courseIds, [course.id]);
      },
    );

    test(
      'move warnings require acceptance and invalid moves leave data intact',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        final session = ClassSession(
          id: 'm1',
          courseId: course.id,
          type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 21),
          startMinutes: 600,
          endMinutes: 660,
        );
        timetableService.addSession(first.id, session, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        final from = DateTime(2026, 11, 19);
        final to = DateTime(2027, 1, 10);
        expect(
          service.previewMoveCourse(course.id, second.id, from: from, to: to),
          isNotEmpty,
        );
        expect(
          service.moveCourse(course.id, second.id, from: from, to: to),
          isFalse,
        );
        expect(
          () => service.moveCourse(course.id, 'missing', from: from, to: to),
          throwsException,
        );
        expect(
          () => service.moveCourse('missing', second.id, from: from, to: to),
          throwsException,
        );
        expect(
          () => service.moveCourse(course.id, second.id, from: to, to: from),
          throwsException,
        );
        expect(first.sessions.map((session) => session.id).toList(), [session.id]);
        expect(first.courseIds, [course.id]);
        expect(second.courseIds, isEmpty);
        expect(
          service.moveCourse(
            course.id,
            second.id,
            from: from,
            to: to,
            saveAnyway: true,
          ),
          isTrue,
        );
        expect(second.sessions.map((session) => session.id).toList(), [session.id]);
        expect(second.sessions.single.date, DateTime(2026, 11, 21));
      },
    );

    test(
      'timetable deletion preserves academic items and keeps unrelated data',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        final other = service.addCourse(
          id: 'course-2',
          scheduleId: second.id,
          name: 'Database Systems',
        );
        timetableService.addSession(first.id, ClassSession(
            id: 'w1',
            courseId: course.id,
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
          ), from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        service.assignments.addAll([
          Assignment(id: 'a1', courseId: course.id, title: 'Flutter Homework'),
          Assignment(id: 'a2', courseId: other.id, title: 'SQL Homework'),
        ]);
        service.assessments.addAll([
          Assessment(
            id: 'q1',
            courseId: course.id,
            title: 'Dart Quiz',
            type: AssessmentType.quiz,
            dateTime: DateTime(2026, 11, 19),
          ),
          Assessment(
            id: 'q2',
            courseId: other.id,
            title: 'SQL Quiz',
            type: AssessmentType.quiz,
            dateTime: DateTime(2027, 1, 19),
          ),
        ]);
        expect(service.deleteSchedule(first.id, confirmed: false), isFalse);
        expect(service.schedules, [first, second]);
        expect(service.deleteSchedule(first.id, confirmed: true), isTrue);
        expect(service.schedules, [second]);
        expect(service.courses, [other]);
        expect(service.assignments.length, 2);
        expect(service.assessments.length, 2);
        expect(service.assignments.first.courseId, isNull);
        expect(service.assignments.first.subjectName, course.name);
        expect(service.assessments.first.courseId, isNull);
        expect(service.assessments.first.subjectName, course.name);
        expect(service.assignments.last.courseId, other.id);
        expect(service.assessments.last.courseId, other.id);
        expect(first.sessions, isEmpty);
        expect(first.courseIds, isEmpty);
        expect(second.courseIds, [other.id]);
      },
    );

    test('timetable deletion validates everything before any removal', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );
      expect(() => first.courseIds.add('missing'), throwsUnsupportedError);
      service.schedules.add(first);
      expect(
        () => service.deleteSchedule(first.id, confirmed: true),
        throwsException,
      );
      expect(service.courses, [course]);
      expect(service.schedules, [first, second, first]);
      expect(first.courseIds, [course.id]);
      expect(
        () => service.deleteSchedule('missing', confirmed: true),
        throwsException,
      );

      expect(() => timetableService.addSession(first.id, ClassSession(
          id: 'bad',
          courseId: 'missing',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
        ), from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true), throwsException);
      expect(
        () => service.deleteSchedule(first.id, confirmed: true),
        throwsException,
      );
      expect(first.sessions, isEmpty);
      expect(service.courses, [course]);
    });

    test('adds a course to exactly one timetable', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );

      expect(course.name, 'Mobile Development');
      expect(service.courses, [course]);
      expect(first.courseIds, [course.id]);
      expect(second.courseIds, isEmpty);
      expect(first.sessions, isEmpty);
    });

    test('invalid additions leave courses and membership unchanged', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      expect(
        () => service.addCourse(
          id: 'course-1',
          scheduleId: 'missing',
          name: 'Mobile Development',
        ),
        throwsException,
      );
      expect(
        () => service.addCourse(
          id: '',
          scheduleId: first.id,
          name: 'Mobile Development',
        ),
        throwsException,
      );
      expect(
        () => service.addCourse(id: 'course-1', scheduleId: first.id, name: ''),
        throwsException,
      );

      expect(service.courses, isEmpty);
      expect(first.courseIds, isEmpty);
      expect(second.courseIds, isEmpty);
    });

    test('rejects duplicate IDs and names in one timetable ignoring case', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );

      expect(
        () => service.addCourse(
          id: 'course-1',
          scheduleId: second.id,
          name: 'Database Systems',
        ),
        throwsException,
      );
      expect(
        () => service.addCourse(
          id: 'course-2',
          scheduleId: first.id,
          name: 'mobile DEVELOPMENT',
        ),
        throwsException,
      );

      expect(service.courses, [course]);
      expect(first.courseIds, [course.id]);
      expect(second.courseIds, isEmpty);
    });

    test('rejects an ID already referenced by a timetable', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final existing = service.addCourse(id: 'course-1', scheduleId: second.id, name: 'Database Systems');
      service.courses.remove(existing);

      expect(
        () => service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        ),
        throwsException,
      );
      expect(service.courses, isEmpty);
      expect(first.courseIds, isEmpty);
      expect(second.courseIds, ['course-1']);
    });

    test(
      'renames without changing identity or membership, including same name',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );

        service.renameCourse(course.id, 'mobile DEVELOPMENT');
        expect(course.name, 'mobile DEVELOPMENT');
        service.renameCourse(course.id, 'Database Systems');

        expect(course.name, 'Database Systems');
        expect(course.id, 'course-1');
        expect(first.courseIds, [course.id]);
        expect(service.courses.single, same(course));
      },
    );

    test('invalid renames preserve the existing course', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );
      service.addCourse(
        id: 'course-2',
        scheduleId: first.id,
        name: 'Database Systems',
      );

      expect(() => service.renameCourse(course.id, ''), throwsException);

      expect(
        () => service.renameCourse(course.id, 'database SYSTEMS'),
        throwsException,
      );
      expect(
        () => service.renameCourse('missing', 'New Name'),
        throwsException,
      );
      expect(course.name, 'Mobile Development');
      expect(first.courseIds, [course.id, 'course-2']);
    });

    test(
      'lists only selected timetable courses and supports an empty timetable',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );

        expect(service.getCoursesForSchedule(first.id), isEmpty);
        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        service.addCourse(
          id: 'course-2',
          scheduleId: second.id,
          name: 'Database Systems',
        );

        final result = service.getCoursesForSchedule(first.id);
        expect(result, [course]);
        result.clear();
        expect(service.courses.length, 2);
        expect(first.courseIds, [course.id]);
        expect(() => service.getCoursesForSchedule('missing'), throwsException);
      },
    );

    test('listing rejects dangling or duplicate membership', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final course = service.addCourse(id: 'course-1', scheduleId: first.id, name: 'Mobile Development');
      service.courses.remove(course);
      expect(() => service.getCoursesForSchedule(first.id), throwsException);
      service.courses.add(course);
      service.schedules.add(first);
      expect(() => service.getCoursesForSchedule(first.id), throwsException);
      expect(first.courseIds, [course.id]);

    });

    test(
      'confirmed Course deletion removes classes but preserves academic items',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        final otherCourse = service.addCourse(
          id: 'course-2',
          scheduleId: first.id,
          name: 'Database Systems',
        );
        final otherTimetableCourse = service.addCourse(
          id: 'course-3',
          scheduleId: second.id,
          name: 'Networks',
        );
        final weekly = ClassSession(
          id: 'session-1',
          courseId: course.id,
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          preparationNotes: 'Review lists',
        );
        weekly.unavailableDates[DateTime(2026, 11, 23)] = 'Unavailable';
        final makeup = ClassSession(
          id: 'session-2',
          courseId: course.id,
          type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 21),
          startMinutes: 480,
          endMinutes: 600,
        );
        final otherSession = ClassSession(
          id: 'session-3',
          courseId: otherCourse.id,
          type: ClassSessionType.weekly,
          weekday: DateTime.tuesday,
          startMinutes: 480,
          endMinutes: 600,
        );
        timetableService.addSession(first.id, weekly, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        timetableService.addSession(first.id, makeup, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        timetableService.addSession(first.id, otherSession, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true);
        service.assignments.addAll([
          Assignment(
            id: 'assignment-1',
            courseId: course.id,
            title: 'Flutter Homework',
          ),
          Assignment(
            id: 'assignment-2',
            courseId: otherCourse.id,
            title: 'SQL Homework',
          ),
        ]);
        service.assessments.addAll([
          Assessment(
            id: 'assessment-1',
            courseId: course.id,
            title: 'Dart Quiz',
            type: AssessmentType.quiz,
            dateTime: DateTime(2026, 11, 19, 10),
          ),
          Assessment(
            id: 'assessment-2',
            courseId: otherTimetableCourse.id,
            title: 'Networks Exam',
            type: AssessmentType.exam,
            dateTime: DateTime(2027, 1, 19, 10),
          ),
        ]);

        expect(service.deleteCourse(course.id, confirmed: true), isTrue);

        expect(service.courses, [otherCourse, otherTimetableCourse]);
        expect(first.courseIds, [otherCourse.id]);
        expect(first.sessions.map((session) => session.id).toList(), [otherSession.id]);
        expect(service.assignments.length, 2);
        expect(service.assessments.length, 2);
        expect(service.assignments.first.id, 'assignment-1');
        expect(service.assignments.first.courseId, isNull);
        expect(service.assignments.first.subjectName, course.name);
        expect(service.assessments.first.id, 'assessment-1');
        expect(service.assessments.first.courseId, isNull);
        expect(service.assessments.first.subjectName, course.name);
        expect(service.assignments.last.courseId, otherCourse.id);
        expect(service.assessments.last.courseId, otherTimetableCourse.id);
        expect(second.courseIds, [otherTimetableCourse.id]);
        expect(service.schedules, [first, second]);
      },
    );

    test('cancelled deletion preserves course and related records', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );
      final assignment = Assignment(
        id: 'assignment-1',
        courseId: course.id,
        title: 'Flutter Homework',
      );
      service.assignments.add(assignment);

      expect(service.deleteCourse(course.id, confirmed: false), isFalse);
      expect(service.courses, [course]);
      expect(first.courseIds, [course.id]);
      expect(service.assignments, [assignment]);
    });

    test('missing course deletion throws without removing data', () {
      final first = ClassSchedule(
        id: 'schedule-1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 1),
      );
      final second = ClassSchedule(
        id: 'schedule-2',
        name: 'Term 2',
        startDate: DateTime(2027, 1, 1),
      );
      final service = CourseService(
        schedules: [first, second],
        courses: [],
        assignments: [],
        assessments: [],
      );

      final course = service.addCourse(
        id: 'course-1',
        scheduleId: first.id,
        name: 'Mobile Development',
      );

      expect(
        () => service.deleteCourse('missing', confirmed: true),
        throwsException,
      );
      expect(service.courses, [course]);
      expect(first.courseIds, [course.id]);
    });

    test(
      'inconsistent ownership blocks rename and deletion before changes',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        expect(() => second.courseIds.add(course.id), throwsUnsupportedError);
        service.schedules.add(first);
        final assignment = Assignment(
          id: 'assignment-1',
          courseId: course.id,
          title: 'Flutter Homework',
        );
        service.assignments.add(assignment);

        expect(
          () => service.renameCourse(course.id, 'New Name'),
          throwsException,
        );
        expect(
          () => service.deleteCourse(course.id, confirmed: true),
          throwsException,
        );
        expect(course.name, 'Mobile Development');
        expect(service.courses, [course]);
        expect(first.courseIds, [course.id]);
        expect(second.courseIds, isEmpty);
        expect(service.assignments, [assignment]);
      },
    );

    test(
      'session in a wrong timetable blocks deletion without partial changes',
      () {
        final first = ClassSchedule(
          id: 'schedule-1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 1),
        );
        final second = ClassSchedule(
          id: 'schedule-2',
          name: 'Term 2',
          startDate: DateTime(2027, 1, 1),
        );
        final service = CourseService(
          schedules: [first, second],
          courses: [],
          assignments: [],
          assessments: [],
        );
      final timetableService = TimetableService(schedules: service.schedules, courses: service.courses);

        final course = service.addCourse(
          id: 'course-1',
          scheduleId: first.id,
          name: 'Mobile Development',
        );
        final session = ClassSession(
          id: 'session-1',
          courseId: course.id,
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
        );
        expect(() => timetableService.addSession(second.id, session, from: DateTime(2026, 11, 1), to: DateTime(2027, 2, 1), saveAnyway: true), throwsException);
        service.schedules.add(first);

        expect(
          () => service.deleteCourse(course.id, confirmed: true),
          throwsException,
        );
        expect(service.courses, [course]);
        expect(first.courseIds, [course.id]);
        expect(second.sessions, isEmpty);
      },
    );
  });
}
