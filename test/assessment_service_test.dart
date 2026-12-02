import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/assessment.dart';
import 'package:romlek/model/course.dart';
import 'package:romlek/model/class_schedule.dart';
import 'package:romlek/service/assessment_service.dart';
import 'package:romlek/service/course_service.dart';

void main() {
  final now = DateTime(2026, 11, 19, 10);

  group('AssessmentService', () {
    test('standalone quizzes and exams need no Course or timetable', () {
      final service = AssessmentService(courses: [], assessments: []);
      final quiz = service.addAssessment(
        id: 'q1', title: 'Quiz', type: AssessmentType.quiz, dateTime: now,
      );
      final exam = service.addAssessment(
        id: 'e1', title: 'Exam', type: AssessmentType.exam, dateTime: now,
        subjectName: 'Mobile Development',
      );
      expect(quiz.courseId, isNull);
      expect(quiz.subjectName, isNull);
      expect(exam.courseId, isNull);
      expect(service.getSubjectName(exam.id), 'Mobile Development');
      expect(service.courses, isEmpty);
      expect(service.getAssessments(), [quiz, exam]);
      expect(service.getAssessments(unorganizedOnly: true), [quiz, exam]);
      expect(
        () => service.addAssessment(
          id: 'q2', title: '', type: AssessmentType.quiz, dateTime: now,
        ),
        throwsException,
      );
      expect(
        () => service.addAssessment(
          id: 'q2', title: 'Quiz', type: AssessmentType.quiz, dateTime: now,
          courseId: '',
        ),
        throwsException,
      );
      expect(service.assessments, [quiz, exam]);
    });

    test('assessment linking and unlinking retain its date and preparation', () {
      final course = Course(id: 'c1', name: 'Mobile Development');
      final service = AssessmentService(courses: [course], assessments: []);
      final item = service.addAssessment(
        id: 'q1', title: 'Quiz', type: AssessmentType.quiz, dateTime: now,
        subjectName: 'Dart', notes: 'Bring a pen', preparationNotes: 'Review lists',
      );
      expect(
        () => service.updateAssessment(
          item.id, title: 'Changed', type: AssessmentType.exam, dateTime: now,
          courseId: 'missing',
        ),
        throwsException,
      );
      expect(item.courseId, isNull);
      expect(item.subjectName, 'Dart');
      expect(item.title, 'Quiz');
      expect(item.type, AssessmentType.quiz);
      expect(item.preparationNotes, 'Review lists');
      service.updateAssessment(
        item.id, title: item.title, type: item.type, dateTime: item.dateTime,
        courseId: course.id, subjectName: 'Conflicting label',
        notes: item.notes, preparationNotes: item.preparationNotes,
      );
      expect(item.subjectName, isNull);
      expect(item.courseId, course.id);
      expect(service.getSubjectName(item.id), 'Mobile Development');
      course.rename('Flutter');
      expect(service.getSubjectName(item.id), 'Flutter');
      service.updateAssessment(
        item.id, title: item.title, type: item.type, dateTime: item.dateTime,
        subjectName: 'Independent study', notes: item.notes,
        preparationNotes: item.preparationNotes,
      );
      expect(item.courseId, isNull);
      expect(item.subjectName, 'Independent study');
      expect(item.id, 'q1');
      expect(item.dateTime, now);
      expect(item.notes, 'Bring a pen');
      expect(item.preparationNotes, 'Review lists');
    });

    test('assessment scopes combine with exact date boundaries', () {
      final schedule = ClassSchedule(id: 's1', name: 'Term 1', startDate: now);

      final empty = ClassSchedule(id: 's2', name: 'Empty', startDate: now);
      final service = AssessmentService(
        courses: [Course(id: 'c1', name: 'Dart'), Course(id: 'c2', name: 'SQL')],
        assessments: [],
      );
      final otherSchedule = ClassSchedule(id: 's3', name: 'Other', startDate: now);
      service.courses.clear();
      final courseService = CourseService(
        schedules: [schedule, empty, otherSchedule], courses: service.courses,
        assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: schedule.id, name: 'Dart');
      courseService.addCourse(id: 'c2', scheduleId: otherSchedule.id, name: 'SQL');

      final end = now.add(const Duration(days: 1));
      final standalone = service.addAssessment(
        id: 'q1', title: 'Read', type: AssessmentType.quiz, dateTime: now,
      );
      final linked = service.addAssessment(
        id: 'q2', title: 'Dart', type: AssessmentType.quiz, dateTime: now,
        courseId: 'c1',
      );
      final other = service.addAssessment(
        id: 'q3', title: 'SQL', type: AssessmentType.exam, dateTime: end,
        courseId: 'c2',
      );
      expect(service.getAssessments(), [standalone, linked, other]);
      expect(service.getAssessments(unorganizedOnly: true), [standalone]);
      expect(service.getAssessments(schedule: schedule), [linked]);
      expect(service.getAssessments(schedule: empty), isEmpty);
      expect(service.getAssessmentsInRange(now, end), [standalone, linked]);
      expect(service.getAssessmentsInRange(now, end, unorganizedOnly: true), [standalone]);
      expect(service.getAssessmentsInRange(now, end, schedule: schedule), [linked]);
      expect(service.getAssessmentsInRange(now, now), isEmpty);
      expect(
        () => service.getAssessments(schedule: schedule, unorganizedOnly: true),
        throwsException,
      );
      service.getAssessments().clear();
      expect(service.assessments.length, 3);
      service.updateAssessment(
        standalone.id, title: standalone.title, type: standalone.type,
        dateTime: standalone.dateTime, courseId: 'c1',
      );
      expect(service.getAssessments(unorganizedOnly: true), isEmpty);
      expect(service.getAssessments(schedule: schedule), [standalone, linked]);
      expect(courseService.moveCourse('c1', empty.id, from: now, to: now.add(const Duration(days: 1))), isTrue);
      expect(service.getAssessments(schedule: schedule), isEmpty);
      expect(service.getAssessments(schedule: empty), [standalone, linked]);
    });

    test('adds quizzes and exams including past dates', () {
      final service = AssessmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assessments: [],
      );

      final quiz = service.addAssessment(
        id: 'q1',
        courseId: 'c1',
        title: 'Dart Quiz',
        type: AssessmentType.quiz,
        dateTime: now.subtract(const Duration(days: 1)),
      );
      final exam = service.addAssessment(
        id: 'e1',
        courseId: 'c1',
        title: 'Dart Quiz',
        type: AssessmentType.exam,
        dateTime: now,
      );
      expect(quiz.type, AssessmentType.quiz);
      expect(exam.type, AssessmentType.exam);
      expect(service.assessments, [quiz, exam]);
    });

    test('invalid additions and duplicate IDs leave data unchanged', () {
      final service = AssessmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assessments: [],
      );

      expect(
        () => service.addAssessment(
          id: '',
          courseId: 'c1',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now,
        ),
        throwsException,
      );
      expect(
        () => service.addAssessment(
          id: 'q1',
          courseId: 'missing',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now,
        ),
        throwsException,
      );
      expect(
        () => service.addAssessment(
          id: 'q1',
          courseId: 'c1',
          title: '',
          type: AssessmentType.quiz,
          dateTime: now,
        ),
        throwsException,
      );
      expect(service.assessments, isEmpty);
      final quiz = service.addAssessment(
        id: 'q1',
        courseId: 'c1',
        title: 'Dart Quiz',
        type: AssessmentType.quiz,
        dateTime: now,
      );
      expect(
        () => service.addAssessment(
          id: 'q1',
          courseId: 'c1',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now,
        ),
        throwsException,
      );
      expect(service.assessments, [quiz]);
    });

    test(
      'edits preserve identity and move attached preparation with the date',
      () {
        final service = AssessmentService(
          courses: [
            Course(id: 'c1', name: 'Mobile Development'),
            Course(id: 'c2', name: 'Database Systems'),
          ],
          assessments: [],
        );

        final quiz = service.addAssessment(
          id: 'q1',
          courseId: 'c1',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now,
        );
        final later = now.add(const Duration(days: 2));
        service.updateAssessment(
          'q1',
          courseId: 'c2',
          title: 'SQL Exam',
          type: AssessmentType.exam,
          dateTime: later,
          notes: 'Bring a pen',
          preparationNotes: 'Review joins',
        );
        expect(quiz.id, 'q1');
        expect(quiz.courseId, 'c2');
        expect(quiz.type, AssessmentType.exam);
        expect(quiz.title, 'SQL Exam');
        expect(quiz.dateTime, later);
        expect(quiz.preparationNotes, 'Review joins');
        expect(
          service.getAssessmentsInRange(
            later,
            later.add(const Duration(days: 1)),
          ),
          [quiz],
        );
        service.updateAssessment(
          'q1',
          courseId: 'c2',
          title: 'SQL Exam',
          type: AssessmentType.exam,
          dateTime: later,
        );
        expect(quiz.notes, isNull);
        expect(quiz.preparationNotes, isNull);
      },
    );

    test('invalid edits do not partially mutate an assessment', () {
      final service = AssessmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assessments: [],
      );

      final quiz = service.addAssessment(
        id: 'q1',
        courseId: 'c1',
        title: 'Dart Quiz',
        type: AssessmentType.quiz,
        dateTime: now,
      );
      expect(
        () => service.updateAssessment(
          'q1',
          courseId: 'missing',
          title: 'Changed',
          type: AssessmentType.exam,
          dateTime: now.add(const Duration(days: 1)),
        ),
        throwsException,
      );
      expect(
        () => service.updateAssessment(
          'q1',
          courseId: 'c2',
          title: '',
          type: AssessmentType.exam,
          dateTime: now,
        ),
        throwsException,
      );
      expect(quiz.courseId, 'c1');
      expect(quiz.title, 'Dart Quiz');
      expect(quiz.type, AssessmentType.quiz);
      expect(quiz.dateTime, now);
    });

    test(
      'queries filter courses and use an inclusive start and exclusive end',
      () {
        final service = AssessmentService(
          courses: [
            Course(id: 'c1', name: 'Mobile Development'),
            Course(id: 'c2', name: 'Database Systems'),
          ],
          assessments: [],
        );

        final atStart = service.addAssessment(
          id: 'q1',
          courseId: 'c1',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now,
        );
        final atEnd = service.addAssessment(
          id: 'q2',
          courseId: 'c2',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now.add(const Duration(days: 1)),
        );
        final middle = service.addAssessment(
          id: 'q3',
          courseId: 'c1',
          title: 'Dart Quiz',
          type: AssessmentType.quiz,
          dateTime: now.add(const Duration(hours: 1)),
        );
        expect(service.getAssessmentsByCourse('c1'), [atStart, middle]);
        expect(service.getAssessmentsInRange(now, atEnd.dateTime), [
          atStart,
          middle,
        ]);
        expect(service.getAssessmentsInRange(now, now), isEmpty);
        expect(
          () => service.getAssessmentsByCourse('missing'),
          throwsException,
        );
        expect(
          () => service.getAssessmentsInRange(atEnd.dateTime, now),
          throwsException,
        );
      },
    );

    test('deletion requires confirmation and preserves other assessments', () {
      final service = AssessmentService(
        courses: [
          Course(id: 'c1', name: 'Mobile Development'),
          Course(id: 'c2', name: 'Database Systems'),
        ],
        assessments: [],
      );

      final first = service.addAssessment(
        id: 'q1',
        courseId: 'c1',
        title: 'Dart Quiz',
        type: AssessmentType.quiz,
        dateTime: now,
      );
      final second = service.addAssessment(
        id: 'q2',
        courseId: 'c1',
        title: 'Dart Quiz',
        type: AssessmentType.quiz,
        dateTime: now,
      );
      first.preparationNotes = 'Review lists';
      expect(service.deleteAssessment('q1', confirmed: false), isFalse);
      expect(service.assessments, [first, second]);
      expect(service.deleteAssessment('q1', confirmed: true), isTrue);
      expect(service.assessments, [second]);
      expect(
        () => service.deleteAssessment('missing', confirmed: true),
        throwsException,
      );
      expect(
        () => service.updateAssessment(
          'missing',
          courseId: 'c1',
          title: 'Quiz',
          type: AssessmentType.quiz,
          dateTime: now,
        ),
        throwsException,
      );
      expect(service.assessments, [second]);
    });
  });
}
