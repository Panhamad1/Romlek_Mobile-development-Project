import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/class_schedule.dart';
import 'package:romlek/model/class_session.dart';
import 'package:romlek/service/course_service.dart';
import 'package:romlek/service/timetable_service.dart';

void main() {
  final from = DateTime(2026, 11, 19);
  final to = DateTime(2026, 12, 1);

  group('TimetableService', () {
    test('copy creates an independent proposal and Cancel preserves stored data', () {
      final service = TimetableService(schedules: [], courses: []);
      final schedule = service.addSchedule(id: 's1', name: 'Term 1', startDate: from);
      final courses = CourseService(
        schedules: service.schedules, courses: service.courses,
        assignments: [], assessments: [],
      );
      courses.addCourse(id: 'c1', scheduleId: 's1', name: 'Dart');
      service.addSession('s1', ClassSession(
        id: 'w1', courseId: 'c1', type: ClassSessionType.weekly,
        weekday: DateTime.monday, startMinutes: 480, endMinutes: 600,
        room: 'Room A', preparationNotes: 'Review lists',
        recurrenceEndDate: to,
      ), from: from, to: to);
      final day = DateTime(2026, 11, 23);
      service.markUnavailable('s1', 'w1', day, reason: 'Lecturer unavailable');
      final original = schedule.sessions.single;
      final proposed = original.copy();
      proposed.room = 'Room B';
      proposed.preparationNotes = 'Practice lists';
      proposed.unavailableDates.clear();
      expect(original.room, 'Room A');
      expect(original.unavailableDates[day], 'Lecturer unavailable');
      expect(service.updateWeeklySession('s1', proposed,
        from: from, to: to, confirmed: false), isFalse);
      expect(schedule.sessions.single.room, 'Room A');
      expect(schedule.sessions.single.preparationNotes, 'Review lists');
      expect(schedule.sessions.single.recurrenceEndDate, to);
      expect(service.updateWeeklySession('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.room, 'Room B');
      expect(schedule.sessions.single.preparationNotes, 'Practice lists');
      expect(schedule.sessions.single.unavailableDates[day], 'Lecturer unavailable');
      expect(service.getClassOccurrences('s1', from, to).single.start,
        DateTime(2026, 11, 30, 8));
    });

    test('Calendar class query includes labels while active query stays unchanged', () {
      final service = TimetableService(schedules: [], courses: []);
      service.addSchedule(id: 's1', name: 'Term 1', startDate: from);
      final courses = CourseService(
        schedules: service.schedules, courses: service.courses,
        assignments: [], assessments: [],
      );
      courses.addCourse(id: 'c1', scheduleId: 's1', name: 'Dart');
      service.addSession('s1', ClassSession(
        id: 'w1', courseId: 'c1', type: ClassSessionType.weekly,
        weekday: DateTime.monday, startMinutes: 480, endMinutes: 600,
      ), from: from, to: to);
      service.markUnavailable('s1', 'w1', DateTime(2026, 11, 23), reason: 'Holiday');
      final calendar = service.getCalendarClassOccurrences(null, from, to);
      expect(calendar.length, 2);
      expect(calendar.first.start, DateTime(2026, 11, 23, 8));
      expect(calendar.first.isUnavailable, isTrue);
      expect(calendar.first.unavailableReason, 'Holiday');
      expect(calendar.last.isUnavailable, isFalse);
      expect(calendar.last.unavailableReason, isNull);
      final active = service.getClassOccurrences('s1', from, to);
      expect(active.length, 1);
      expect(active.single.isUnavailable, isFalse);
      expect(service.findConflicts(from, to), isEmpty);
      expect(service.getCalendarClassOccurrences('s1', from, from), isEmpty);
      expect(service.getCalendarClassOccurrences(null, from, to, unorganizedOnly: true), isEmpty);
      expect(() => service.getCalendarClassOccurrences('missing', from, to), throwsException);
      expect(() => service.getCalendarClassOccurrences(null, to, from), throwsException);
      expect(() => service.getCalendarClassOccurrences('s1', from, to, unorganizedOnly: true), throwsException);
    });

    test('class scopes include all timetables but no unorganized classes', () {
      final first = ClassSchedule(id: 's1', name: 'Term 1', startDate: from);
      final second = ClassSchedule(id: 's2', name: 'Evening', startDate: from);

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Dart');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'SQL');

      expect(service.getClassOccurrences(null, from, to), isEmpty);
      expect(service.addMakeup(
        's1',
        ClassSession(
          id: 'm1', courseId: 'c1', type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 22), startMinutes: 480, endMinutes: 600,
        ),
        from: from, to: to,
      ), isTrue);
      expect(service.addMakeup(
        's2',
        ClassSession(
          id: 'm2', courseId: 'c2', type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 21), startMinutes: 480, endMinutes: 600,
        ),
        from: from, to: to,
      ), isTrue);
      final all = service.getClassOccurrences(null, from, to);
      expect(all.map((item) => item.sessionId).toList(), ['m2', 'm1']);
      expect(service.getClassOccurrences('s1', from, to).single.sessionId, 'm1');
      expect(service.getClassOccurrences(null, from, to, unorganizedOnly: true), isEmpty);
      expect(
        () => service.getClassOccurrences('s1', from, to, unorganizedOnly: true),
        throwsException,
      );
      expect(() => service.getClassOccurrences('missing', from, to), throwsException);
      expect(() => service.getClassOccurrences(null, to, from), throwsException);
      final emptyService = TimetableService(schedules: [], courses: []);
      expect(emptyService.getClassOccurrences(null, from, to), isEmpty);
      expect(emptyService.getClassOccurrences(null, from, to, unorganizedOnly: true), isEmpty);
    });

    test('weekly preparation can be added, edited and cleared after creation', () {
      final schedule = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: from,
        endDate: to,
      );

      final service = TimetableService(
        schedules: [schedule],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: schedule.id, name: 'Mobile Development');

      final proposed = ClassSession(
        id: 'w1',
        courseId: 'c1',
        type: ClassSessionType.weekly,
        weekday: DateTime.monday,
        startMinutes: 480,
        endMinutes: 600,
        room: 'Room A',
      );

      expect(service.addSession('s1', proposed, from: from, to: to), isTrue);

      expect(schedule.sessions.single.preparationNotes, isNull);
      expect(service.getClassOccurrences('s1', from, to).first.preparationNotes, isNull);

      proposed.preparationNotes = 'Review Dart lists';
      expect(schedule.sessions.single.preparationNotes, isNull);
      expect(service.updateWeeklySession('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.preparationNotes, 'Review Dart lists');
      expect(
        service.getClassOccurrences('s1', from, to).first.preparationNotes,
        'Review Dart lists',
      );

      proposed.preparationNotes = 'Practice list exercises';
      expect(service.updateWeeklySession('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.preparationNotes, 'Practice list exercises');

      proposed.preparationNotes = null;
      expect(service.updateWeeklySession('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.preparationNotes, isNull);
      expect(service.getClassOccurrences('s1', from, to).first.preparationNotes, isNull);
      expect(schedule.sessions.single.id, proposed.id);
      expect(schedule.sessions.single.courseId, 'c1');
      expect(schedule.sessions.single.weekday, DateTime.monday);
      expect(schedule.sessions.single.startMinutes, 480);
      expect(schedule.sessions.single.endMinutes, 600);
      expect(schedule.sessions.single.room, 'Room A');
    });

    test('makeup preparation can be added, edited and cleared after creation', () {
      final schedule = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: from,
        endDate: to,
      );

      final service = TimetableService(
        schedules: [schedule],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: schedule.id, name: 'Mobile Development');

      final proposed = ClassSession(
        id: 'm1',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: DateTime(2026, 11, 21),
        startMinutes: 600,
        endMinutes: 660,
        room: 'Room B',
      );

      expect(service.addMakeup('s1', proposed, from: from, to: to), isTrue);

      expect(schedule.sessions.single.preparationNotes, isNull);
      expect(service.getClassOccurrences('s1', from, to).single.preparationNotes, isNull);

      proposed.preparationNotes = 'Review widgets';
      expect(schedule.sessions.single.preparationNotes, isNull);
      expect(service.updateMakeup('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.preparationNotes, 'Review widgets');
      expect(
        service.getClassOccurrences('s1', from, to).single.preparationNotes,
        'Review widgets',
      );

      proposed.preparationNotes = 'Practice widget exercises';
      expect(service.updateMakeup('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.preparationNotes, 'Practice widget exercises');

      proposed.preparationNotes = null;
      expect(service.updateMakeup('s1', proposed, from: from, to: to), isTrue);
      expect(schedule.sessions.single.preparationNotes, isNull);
      expect(service.getClassOccurrences('s1', from, to).single.preparationNotes, isNull);
      expect(schedule.sessions.single.id, proposed.id);
      expect(schedule.sessions.single.courseId, 'c1');
      expect(schedule.sessions.single.date, DateTime(2026, 11, 21));
      expect(schedule.sessions.single.startMinutes, 600);
      expect(schedule.sessions.single.endMinutes, 660);
      expect(schedule.sessions.single.room, 'Room B');
    });

    test('extending an ended weekly class rechecks newly active conflicts', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      service.addSession(
        's1',
        ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      service.endWeeklySession('s1', 'w1', DateTime(2026, 11, 23));
      service.addSession(
        's2',
        ClassSession(
          id: 'w2',
          courseId: 'c2',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      expect(service.findConflicts(from, to), isEmpty);
      expect(
        service.previewEndWeeklySession('s1', 'w1', DateTime(2026, 11, 30)),
        isNotEmpty,
      );
      expect(
        service.endWeeklySession('s1', 'w1', DateTime(2026, 11, 30)),
        isFalse,
      );
      expect(first.sessions.single.recurrenceEndDate, DateTime(2026, 11, 23));
      expect(
        service.endWeeklySession(
          's1',
          'w1',
          DateTime(2026, 11, 30),
          saveAnyway: true,
        ),
        isTrue,
      );
      expect(service.findConflicts(from, to).length, 1);
    });

    test('changing dates rechecks conflicts when an out-of-range makeup becomes active', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      first.endDate = DateTime(2026, 11, 20);
      service.addMakeup(
        's1',
        ClassSession(
          id: 'm1',
          courseId: 'c1',
          type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 23),
          startMinutes: 480,
          endMinutes: 600,
        ),
        from: from,
        to: to,
        saveAnyway: true,
      );
      service.addSession(
        's2',
        ClassSession(
          id: 'w2',
          courseId: 'c2',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      expect(service.findConflicts(from, to), isEmpty);
      expect(
        service.previewUpdateSchedule(
          's1',
          name: 'Term 1',
          startDate: from,
          endDate: to,
          from: from,
          to: to,
        ),
        isNotEmpty,
      );
      expect(
        service.updateSchedule(
          's1',
          name: 'Term 1',
          startDate: from,
          endDate: to,
          from: from,
          to: to,
        ),
        isFalse,
      );
      expect(first.endDate, DateTime(2026, 11, 20));
      expect(
        service.updateSchedule(
          's1',
          name: 'Term 1',
          startDate: from,
          endDate: to,
          from: from,
          to: to,
          saveAnyway: true,
        ),
        isTrue,
      );
      expect(service.findConflicts(from, to).length, 1);
    });

    test('saving revalidates even after an earlier clean preview', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      final proposed = ClassSession(
        id: 'w1',
        courseId: 'c1',
        type: ClassSessionType.weekly,
        weekday: DateTime.monday,
        startMinutes: 480,
        endMinutes: 600,
        room: 'Room A',
        preparationNotes: 'Review notes',
      );
      expect(
        service.previewAddSession('s1', proposed, from: from, to: to),
        isEmpty,
      );
      service.addSession(
        's2',
        ClassSession(
          id: 'w2',
          courseId: 'c2',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      expect(service.addSession('s1', proposed, from: from, to: to), isFalse);
      expect(first.sessions, isEmpty);
      expect(
        service.addSession(
          's1',
          proposed,
          from: from,
          to: to,
          saveAnyway: true,
        ),
        isTrue,
      );
      expect(service.findConflicts(from, to).length, 2);
    });

    test('creates empty timetables and validates dates, names and IDs', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      final schedule = service.addSchedule(
        id: 's3',
        name: 'Term 2',
        startDate: from,
        endDate: from,
      );
      expect(schedule.sessions, isEmpty);
      expect(schedule.courseIds, isEmpty);
      expect(schedule.endDate, from);
      expect(
        () => service.addSchedule(id: 's3', name: 'Term 2', startDate: from),
        throwsException,
      );
      expect(
        () => service.addSchedule(id: '', name: 'Term 2', startDate: from),
        throwsException,
      );
      expect(
        () => service.addSchedule(id: 's4', name: '', startDate: from),
        throwsException,
      );
      expect(
        () => service.addSchedule(
          id: 's4',
          name: 'Term 2',
          startDate: to,
          endDate: from,
        ),
        throwsException,
      );
      expect(service.schedules.length, 3);
    });

    test(
      'previews without mutation, supports cancel and generates weekly dates',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        final session = ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        );
        expect(
          service.previewAddSession('s1', session, from: from, to: to),
          isEmpty,
        );
        expect(first.sessions, isEmpty);
        expect(
          service.addSession(
            's1',
            session,
            from: from,
            to: to,
            confirmed: false,
          ),
          isFalse,
        );
        expect(first.sessions, isEmpty);
        expect(service.addSession('s1', session, from: from, to: to), isTrue);
        final occurrences = service.getClassOccurrences('s1', from, to);
        expect(occurrences.map((item) => item.start), [
          DateTime(2026, 11, 23, 8),
          DateTime(2026, 11, 30, 8),
        ]);
        expect(occurrences.first.end, DateTime(2026, 11, 23, 10));
        expect(occurrences.first.preparationNotes, 'Review notes');
        session.weekday = DateTime.friday;
        expect(first.sessions.single.weekday, DateTime.monday);
      },
    );

    test('invalid sessions throw without adding anything', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      for (final session in [
        ClassSession(
          id: '',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'missing',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c2',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: 0,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: 8,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: -1,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 1441,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 600,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        ClassSession(
          id: 'x',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 600,
          endMinutes: 500,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
      ]) {
        expect(
          () => service.addSession('s1', session, from: from, to: to),
          throwsException,
        );
      }
      final inconsistent = ClassSession(
        id: 'w1',
        courseId: 'c1',
        type: ClassSessionType.weekly,
        weekday: DateTime.monday,
        startMinutes: 480,
        endMinutes: 600,
        room: 'Room A',
        preparationNotes: 'Review notes',
      );
      inconsistent.date = from;
      expect(
        () => service.addSession('s1', inconsistent, from: from, to: to),
        throwsException,
      );
      final noWeekday = ClassSession(
        id: 'w1',
        courseId: 'c1',
        type: ClassSessionType.weekly,
        weekday: DateTime.monday,
        startMinutes: 480,
        endMinutes: 600,
        room: 'Room A',
        preparationNotes: 'Review notes',
      );
      noWeekday.weekday = null;
      expect(
        () => service.addSession('s1', noWeekday, from: from, to: to),
        throwsException,
      );
      expect(
        () => service.previewAddSession(
          'missing',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        ),
        throwsException,
      );
      expect(first.sessions, isEmpty);
    });

    test(
      'duplicate session IDs and duplicate course ownership are rejected',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        service.addSession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        );
        expect(
          () => service.addSession(
            's1',
            ClassSession(
              id: 'w1',
              courseId: 'c1',
              type: ClassSessionType.weekly,
              weekday: DateTime.monday,
              startMinutes: 480,
              endMinutes: 600,
              room: 'Room A',
              preparationNotes: 'Review notes',
            ),
            from: from,
            to: to,
          ),
          throwsException,
        );
        expect(
          () => service.addSession(
            's2',
            ClassSession(
              id: 'w1',
              courseId: 'c2',
              type: ClassSessionType.weekly,
              weekday: DateTime.monday,
              startMinutes: 480,
              endMinutes: 600,
              room: 'Room A',
              preparationNotes: 'Review notes',
            ),
            from: from,
            to: to,
          ),
          throwsException,
        );
        expect(() => second.courseIds.add('c1'), throwsUnsupportedError);
        service.schedules.add(first);
        expect(
          () => service.addSession(
            's1',
            ClassSession(
              id: 'w2',
              courseId: 'c1',
              type: ClassSessionType.weekly,
              weekday: DateTime.monday,
              startMinutes: 480,
              endMinutes: 600,
              room: 'Room A',
              preparationNotes: 'Review notes',
            ),
            from: from,
            to: to,
          ),
          throwsException,
        );
        expect(first.sessions.length, 1);
        expect(second.sessions, isEmpty);
      },
    );

    test(
      'queries respect schedule dates, exact query boundaries and midnight end',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        first.endDate = DateTime(2026, 11, 23);
        service.addSession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 0,
            endMinutes: 1440,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        );
        expect(
          service.getClassOccurrences('s1', from, DateTime(2026, 11, 23)),
          isEmpty,
        );
        final result = service.getClassOccurrences(
          's1',
          DateTime(2026, 11, 23),
          to,
        );
        expect(result.length, 1);
        expect(result.single.end, DateTime(2026, 11, 24));
        expect(service.getClassOccurrences('s1', from, from), isEmpty);
        expect(
          () => service.getClassOccurrences('s1', to, from),
          throwsException,
        );
        expect(
          () => service.getClassOccurrences('missing', from, to),
          throwsException,
        );
        expect(() => service.findConflicts(to, from), throwsException);
      },
    );

    test(
      'makeup is extra and can be edited without changing the weekly class',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        service.addSession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        );
        expect(
          service.addMakeup(
            's1',
            ClassSession(
              id: 'm1',
              courseId: 'c1',
              type: ClassSessionType.makeup,
              date: DateTime(2026, 11, 21),
              startMinutes: 600,
              endMinutes: 660,
            ),
            from: from,
            to: to,
          ),
          isTrue,
        );
        expect(service.getClassOccurrences('s1', from, to).length, 3);
        final changed = ClassSession(
          id: 'm1',
          courseId: 'c1',
          type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 22),
          startMinutes: 660,
          endMinutes: 720,
        );
        changed.preparationNotes = 'Practice widgets';
        expect(
          service.previewUpdateSession('s1', changed, from: from, to: to),
          isEmpty,
        );
        expect(
          service.updateMakeup(
            's1',
            changed,
            from: from,
            to: to,
            confirmed: false,
          ),
          isFalse,
        );
        expect(first.sessions.last.date, DateTime(2026, 11, 21));
        expect(service.updateMakeup('s1', changed, from: from, to: to), isTrue);
        expect(first.sessions.last.id, 'm1');
        expect(first.sessions.last.preparationNotes, 'Practice widgets');
        expect(first.sessions.last.date, DateTime(2026, 11, 22));
        expect(first.sessions.first.weekday, DateTime.monday);
        expect(
          () => service.addMakeup(
            's1',
            ClassSession(
              id: 'w2',
              courseId: 'c1',
              type: ClassSessionType.weekly,
              weekday: DateTime.monday,
              startMinutes: 480,
              endMinutes: 600,
              room: 'Room A',
              preparationNotes: 'Review notes',
            ),
            from: from,
            to: to,
          ),
          throwsException,
        );
        expect(
          () => service.updateMakeup(
            's1',
            ClassSession(
              id: 'm1',
              courseId: 'c1',
              type: ClassSessionType.weekly,
              weekday: DateTime.monday,
              startMinutes: 480,
              endMinutes: 600,
              room: 'Room A',
              preparationNotes: 'Review notes',
            ),
            from: from,
            to: to,
          ),
          throwsException,
        );
        final invalid = ClassSession(
          id: 'm1',
          courseId: 'c1',
          type: ClassSessionType.makeup,
          date: from,
          startMinutes: 700,
          endMinutes: 600,
        );
        expect(
          () => service.updateMakeup('s1', invalid, from: from, to: to),
          throwsException,
        );
        expect(first.sessions.last.date, DateTime(2026, 11, 22));
      },
    );

    test('invalid makeup fields do not add records', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      final missingDate = ClassSession(
        id: 'm1',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: from,
        startMinutes: 600,
        endMinutes: 660,
      );
      missingDate.date = null;
      final withWeekday = ClassSession(
        id: 'm2',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: from,
        startMinutes: 600,
        endMinutes: 660,
      );
      withWeekday.weekday = DateTime.monday;
      final withUnavailable = ClassSession(
        id: 'm3',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: from,
        startMinutes: 600,
        endMinutes: 660,
      );
      withUnavailable.unavailableDates[from] = 'Unavailable';
      final withEnd = ClassSession(
        id: 'm4',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: from,
        startMinutes: 600,
        endMinutes: 660,
      );
      withEnd.recurrenceEndDate = to;
      for (final session in [
        missingDate,
        withWeekday,
        withUnavailable,
        withEnd,
      ]) {
        expect(
          () => service.addSession('s1', session, from: from, to: to),
          throwsException,
        );
      }
      expect(first.sessions, isEmpty);
    });

    test('out-of-range makeup warns, requires acceptance and becomes active after range edit', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      first.endDate = DateTime(2026, 11, 20);
      final session = ClassSession(
        id: 'm1',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: DateTime(2026, 11, 21),
        startMinutes: 600,
        endMinutes: 660,
      );
      expect(
        service.previewAddSession('s1', session, from: from, to: to),
        isNotEmpty,
      );
      expect(service.addMakeup('s1', session, from: from, to: to), isFalse);
      expect(first.sessions, isEmpty);
      expect(
        service.addMakeup('s1', session, from: from, to: to, saveAnyway: true),
        isTrue,
      );
      expect(service.getClassOccurrences('s1', from, to), isEmpty);
      expect(
        service.updateSchedule(
          's1',
          from: from,
          to: to,
          name: 'Term 1',
          startDate: from,
          endDate: to,
        ),
        isTrue,
      );
      expect(
        service.getClassOccurrences('s1', from, to).single.sessionId,
        'm1',
      );
      expect(
        service.previewUpdateSchedule(
          's1',
          from: from,
          to: to,
          name: 'Term 1',
          startDate: from,
          endDate: from,
        ),
        isNotEmpty,
      );
      expect(
        service.updateSchedule(
          's1',
          from: from,
          to: to,
          name: 'Term 1',
          startDate: from,
          endDate: from,
        ),
        isFalse,
      );
      expect(first.endDate, to);
      expect(
        service.updateSchedule(
          's1',
          from: from,
          to: to,
          name: 'Term 1',
          startDate: from,
          endDate: from,
          saveAnyway: true,
        ),
        isTrue,
      );
      expect(first.sessions.single.id, 'm1');
      expect(service.getClassOccurrences('s1', from, to), isEmpty);
    });

    test('unavailable dates retain reasons and notes, omit active class, and can restore', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      service.addSession(
        's1',
        ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      final day = DateTime(2026, 11, 23);
      service.markUnavailable('s1', 'w1', day, reason: 'Lecturer unavailable');
      expect(service.getClassOccurrences('s1', from, to).length, 1);
      expect(service.getUnavailableDates('s1', 'w1', from, to), {
        day: 'Lecturer unavailable',
      });
      expect(first.sessions.single.preparationNotes, 'Review notes');
      expect(
        service.restoreUnavailable('s1', 'w1', day, confirmed: false),
        isFalse,
      );
      expect(service.previewRestoreUnavailable('s1', 'w1', day), isEmpty);
      expect(service.restoreUnavailable('s1', 'w1', day), isTrue);
      expect(service.getClassOccurrences('s1', from, to).length, 2);
      expect(service.getUnavailableDates('s1', 'w1', from, to), isEmpty);
      expect(
        () => service.restoreUnavailable('s1', 'w1', day),
        throwsException,
      );
      expect(
        () => service.markUnavailable('s1', 'w1', DateTime(2026, 11, 24)),
        throwsException,
      );
      expect(
        () => service.markUnavailable('s1', 'w1', DateTime(2026, 11, 16)),
        throwsException,
      );
      expect(
        () => service.markUnavailable('s1', 'missing', day),
        throwsException,
      );
      expect(
        () => service.getUnavailableDates('s1', 'w1', to, from),
        throwsException,
      );
    });

    test(
      'cross-timetable conflicts warn and Save Anyway keeps both occurrences',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        service.addSession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        );
        final conflicting = ClassSession(
          id: 'w2',
          courseId: 'c2',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 540,
          endMinutes: 660,
          room: 'Room A',
          preparationNotes: 'Review notes',
        );
        expect(
          service.previewAddSession('s2', conflicting, from: from, to: to),
          isNotEmpty,
        );
        expect(
          service.addSession('s2', conflicting, from: from, to: to),
          isFalse,
        );
        expect(second.sessions, isEmpty);
        expect(
          service.addSession(
            's2',
            conflicting,
            from: from,
            to: to,
            saveAnyway: true,
          ),
          isTrue,
        );
        final pairs = service.findConflicts(from, to);
        expect(pairs.length, 2);
        expect(pairs.first.map((item) => item.sessionId).toSet(), {'w1', 'w2'});
        expect(service.getClassOccurrences('s1', from, to).length, 2);
        expect(service.getClassOccurrences('s2', from, to).length, 2);
      },
    );

    test('touching classes are allowed and makeup conflicts are detected', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      service.addSession(
        's1',
        ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      expect(
        service.addSession(
          's2',
          ClassSession(
            id: 'w2',
            courseId: 'c2',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 600,
            endMinutes: 660,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        ),
        isTrue,
      );
      expect(service.findConflicts(from, to), isEmpty);
      final session = ClassSession(
        id: 'm1',
        courseId: 'c1',
        type: ClassSessionType.makeup,
        date: DateTime(2026, 11, 23),
        startMinutes: 570,
        endMinutes: 630,
      );
      expect(service.addMakeup('s1', session, from: from, to: to), isFalse);
      expect(
        service.addMakeup('s1', session, from: from, to: to, saveAnyway: true),
        isTrue,
      );
      expect(service.findConflicts(from, to).length, 2);
    });

    test(
      'restoring an unavailable class rechecks conflicts before changing data',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        service.addSession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        );
        final day = DateTime(2026, 11, 23);
        service.markUnavailable('s1', 'w1', day);
        final other = ClassSession(
          id: 'm2',
          courseId: 'c2',
          type: ClassSessionType.makeup,
          date: day,
          startMinutes: 480,
          endMinutes: 600,
        );
        expect(service.addSession('s2', other, from: from, to: to), isTrue);
        expect(service.findConflicts(from, to), isEmpty);
        expect(service.previewRestoreUnavailable('s1', 'w1', day), isNotEmpty);
        expect(service.restoreUnavailable('s1', 'w1', day), isFalse);
        expect(first.sessions.single.unavailableDates.containsKey(day), isTrue);
        expect(
          service.restoreUnavailable('s1', 'w1', day, saveAnyway: true),
          isTrue,
        );
        expect(service.findConflicts(from, to).length, 1);
      },
    );

    test('weekly edits preserve identity and require explicit clearing of mismatched dates', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      service.addSession(
        's1',
        ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );

      final day = DateTime(2026, 11, 23);
      service.markUnavailable('s1', 'w1', day, reason: 'Unavailable');
      final changed = ClassSession(
        id: 'w1',
        courseId: 'c1',
        type: ClassSessionType.weekly,
        weekday: DateTime.tuesday,
        startMinutes: 600,
        endMinutes: 660,
        room: 'Room A',
        preparationNotes: 'Review notes',
      );
      changed.room = 'Room B';
      expect(
        service.previewUpdateSession('s1', changed, from: from, to: to),
        isNotEmpty,
      );
      expect(
        service.updateWeeklySession(
          's1',
          changed,
          from: from,
          to: to,
          saveAnyway: true,
        ),
        isFalse,
      );
      expect(first.sessions.single.weekday, DateTime.monday);
      expect(first.sessions.single.unavailableDates.containsKey(day), isTrue);
      expect(
        service.updateWeeklySession(
          's1',
          changed,
          from: from,
          to: to,
          saveAnyway: true,
          clearUnavailableDates: true,
        ),
        isTrue,
      );
      expect(first.sessions.single.id, changed.id);
      expect(first.sessions.single.id, 'w1');
      expect(first.sessions.single.room, 'Room B');
      expect(first.sessions.single.unavailableDates, isEmpty);
      expect(
        service.getClassOccurrences('s1', from, to).single.start,
        DateTime(2026, 11, 24, 10),
      );
    });

    test('weekly edit validates input and overlaps before applying fields', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      service.addSession(
        's1',
        ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      service.addSession(
        's2',
        ClassSession(
          id: 'w2',
          courseId: 'c2',
          type: ClassSessionType.weekly,
          weekday: DateTime.tuesday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      final changed = ClassSession(
        id: 'w1',
        courseId: 'c1',
        type: ClassSessionType.weekly,
        weekday: DateTime.tuesday,
        startMinutes: 480,
        endMinutes: 600,
        room: 'Room A',
        preparationNotes: 'Review notes',
      );
      expect(
        service.updateWeeklySession('s1', changed, from: from, to: to),
        isFalse,
      );
      expect(first.sessions.single.weekday, DateTime.monday);
      expect(
        service.updateWeeklySession(
          's1',
          changed,
          from: from,
          to: to,
          saveAnyway: true,
        ),
        isTrue,
      );
      expect(service.findConflicts(from, to), isNotEmpty);
      expect(
        () => service.updateWeeklySession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 400,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        ),
        throwsException,
      );
      expect(
        () => service.updateWeeklySession(
          's1',
          ClassSession(
            id: 'missing',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        ),
        throwsException,
      );
      expect(
        () => service.updateWeeklySession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.makeup,
            date: from,
            startMinutes: 600,
            endMinutes: 660,
          ),
          from: from,
          to: to,
        ),
        throwsException,
      );
      expect(
        () => service.updateMakeup(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.makeup,
            date: from,
            startMinutes: 600,
            endMinutes: 660,
          ),
          from: from,
          to: to,
        ),
        throwsException,
      );
      expect(first.sessions.single.weekday, DateTime.tuesday);
    });

    test(
      'ending weekly recurrence is exclusive and preserves dated makeups',
      () {
        final first = ClassSchedule(
          id: 's1',
          name: 'Term 1',
          startDate: DateTime(2026, 11, 19),
          endDate: DateTime(2026, 12, 31),
        );
        final second = ClassSchedule(
          id: 's2',
          name: 'Evening Classes',
          startDate: first.startDate,
          endDate: first.endDate,
        );

        final service = TimetableService(
          schedules: [first, second],
          courses: [],
        );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

        service.addSession(
          's1',
          ClassSession(
            id: 'w1',
            courseId: 'c1',
            type: ClassSessionType.weekly,
            weekday: DateTime.monday,
            startMinutes: 480,
            endMinutes: 600,
            room: 'Room A',
            preparationNotes: 'Review notes',
          ),
          from: from,
          to: to,
        );
        service.addMakeup(
          's1',
          ClassSession(
            id: 'm1',
            courseId: 'c1',
            type: ClassSessionType.makeup,
            date: DateTime(2026, 11, 30),
            startMinutes: 600,
            endMinutes: 660,
          ),
          from: from,
          to: to,
        );
        expect(
          service.endWeeklySession(
            's1',
            'w1',
            DateTime(2026, 11, 30),
            confirmed: false,
          ),
          isFalse,
        );
        expect(first.sessions.first.recurrenceEndDate, isNull);
        expect(
          service.endWeeklySession('s1', 'w1', DateTime(2026, 11, 30)),
          isTrue,
        );
        final occurrences = service.getClassOccurrences('s1', from, to);
        expect(occurrences.map((item) => item.sessionId), ['w1', 'm1']);
        expect(() => service.endWeeklySession('s1', 'm1', to), throwsException);
        expect(
          () => service.endWeeklySession('s1', 'missing', to),
          throwsException,
        );
        expect(
          () => service.markUnavailable('s1', 'w1', DateTime(2026, 11, 30)),
          throwsException,
        );
      },
    );

    test('session deletion needs confirmation and preserves the course and other sessions', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      service.addSession(
        's1',
        ClassSession(
          id: 'w1',
          courseId: 'c1',
          type: ClassSessionType.weekly,
          weekday: DateTime.monday,
          startMinutes: 480,
          endMinutes: 600,
          room: 'Room A',
          preparationNotes: 'Review notes',
        ),
        from: from,
        to: to,
      );
      service.addMakeup(
        's1',
        ClassSession(
          id: 'm1',
          courseId: 'c1',
          type: ClassSessionType.makeup,
          date: DateTime(2026, 11, 21),
          startMinutes: 600,
          endMinutes: 660,
        ),
        from: from,
        to: to,
      );
      expect(service.deleteSession('s1', 'w1', confirmed: false), isFalse);
      expect(first.sessions.length, 2);
      expect(service.deleteSession('s1', 'w1', confirmed: true), isTrue);
      expect(first.sessions.single.id, 'm1');
      expect(first.courseIds, ['c1']);
      expect(service.courses.length, 2);
      expect(
        () => service.deleteSession('s1', 'missing', confirmed: true),
        throwsException,
      );
      expect(
        () => service.deleteSession('missing', 'm1', confirmed: true),
        throwsException,
      );
    });

    test('invalid timetable edits do not partially change data', () {
      final first = ClassSchedule(
        id: 's1',
        name: 'Term 1',
        startDate: DateTime(2026, 11, 19),
        endDate: DateTime(2026, 12, 31),
      );
      final second = ClassSchedule(
        id: 's2',
        name: 'Evening Classes',
        startDate: first.startDate,
        endDate: first.endDate,
      );

      final service = TimetableService(
        schedules: [first, second],
        courses: [],
      );
      final courseService = CourseService(
        schedules: service.schedules, courses: service.courses, assignments: [], assessments: [],
      );
      courseService.addCourse(id: 'c1', scheduleId: first.id, name: 'Mobile Development');
      courseService.addCourse(id: 'c2', scheduleId: second.id, name: 'Database Systems');

      expect(
        service.updateSchedule(
          's1',
          from: from,
          to: to,
          name: 'Changed',
          startDate: from,
          endDate: to,
          confirmed: false,
        ),
        isFalse,
      );
      expect(
        () => service.updateSchedule(
          's1',
          from: from,
          to: to,
          name: '',
          startDate: from,
        ),
        throwsException,
      );
      expect(
        () => service.updateSchedule(
          's1',
          from: from,
          to: to,
          name: 'Changed',
          startDate: to,
          endDate: from,
        ),
        throwsException,
      );
      expect(
        () => service.previewUpdateSchedule(
          'missing',
          from: from,
          to: to,
          name: 'Changed',
          startDate: from,
        ),
        throwsException,
      );
      expect(first.name, 'Term 1');
      expect(first.endDate, DateTime(2026, 12, 31));
    });
  });
}
