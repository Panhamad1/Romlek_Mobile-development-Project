import '../model/class_schedule.dart';
import '../model/class_session.dart';
import '../model/course.dart';

class ClassOccurrence {
  final String scheduleId;
  final String sessionId;
  final String courseId;
  final ClassSessionType type;
  final DateTime start;
  final DateTime end;
  final String? room;
  final String? preparationNotes;
  final bool isUnavailable;
  final String? unavailableReason;

  ClassOccurrence({
    required this.scheduleId,
    required this.sessionId,
    required this.courseId,
    required this.type,
    required this.start,
    required this.end,
    this.room,
    this.preparationNotes,
    this.isUnavailable = false,
    this.unavailableReason,
  });
}

class TimetableLogic {
  final List<ClassSchedule> schedules;
  final List<Course> courses;

  TimetableLogic({
    required this.schedules,
    required this.courses,
  });

  DateTime dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  ClassSchedule getSchedule(String id) {
    for (final schedule in schedules) {
      if (schedule.id == id) {
        return schedule;
      }
    }
    throw Exception('Timetable not found.');
  }

  ClassSession getSession(ClassSchedule schedule, String id) {
    final session = schedule.findSession(id);
    if (session == null) {
      throw Exception('Session not found.');
    }
    return session;
  }

  void validateRange(DateTime from, DateTime to) {
    if (to.isBefore(from)) {
      throw Exception('Range end must not precede start.');
    }
  }

  void validateSchedule(ClassSchedule schedule) {
    if (schedule.id.trim().isEmpty || schedule.name.trim().isEmpty) {
      throw Exception('Timetable ID and name must not be blank.');
    }
    if (schedule.endDate != null &&
        dateOnly(schedule.endDate!).isBefore(dateOnly(schedule.startDate))) {
      throw Exception('Timetable end must not precede start.');
    }
  }

  void validateSession(
    ClassSchedule schedule,
    ClassSession session, {
    String? replacingId,
  }) {
    validateSchedule(schedule);
    if (session.id.trim().isEmpty) {
      throw Exception('Session ID must not be blank.');
    }

    int matches = 0;
    for (final timetable in schedules) {
      for (final existing in timetable.sessions) {
        if (existing.id == session.id) {
          matches++;
          if (replacingId != session.id || timetable != schedule) {
            throw Exception('Session ID already exists.');
          }
        }
      }
    }
    if (matches > 1) {
      throw Exception('Session ID already exists.');
    }

    int membership = 0;
    for (final timetable in schedules) {
      if (timetable.hasCourseId(session.courseId)) {
        membership++;
      }
    }
    if (membership != 1 || !schedule.hasCourseId(session.courseId)) {
      throw Exception('Course must belong to this timetable only.');
    }

    bool courseExists = false;
    for (final course in courses) {
      if (course.id == session.courseId) {
        courseExists = true;
      }
    }
    if (!courseExists) {
      throw Exception('Course not found.');
    }

    if (session.startMinutes < 0 ||
        session.endMinutes > 1440 ||
        session.endMinutes <= session.startMinutes) {
      throw Exception(
        'Class times must be within one day and end after start.',
      );
    }

    if (session.type == ClassSessionType.weekly) {
      if (session.weekday == null ||
          session.weekday! < 1 ||
          session.weekday! > 7 ||
          session.date != null) {
        throw Exception(
          'Weekly class requires a valid weekday and no makeup date.',
        );
      }
      if (mismatchedDates(session).isNotEmpty) {
        throw Exception('Unavailable dates must match the weekly weekday.');
      }
    } else {
      if (session.date == null ||
          session.weekday != null ||
          session.recurrenceEndDate != null ||
          session.unavailableDates.isNotEmpty) {
        throw Exception(
          'Makeup requires one date, without weekly-only fields.',
        );
      }
    }
  }

  void validateWeeklyDate(
    ClassSchedule schedule,
    ClassSession session,
    DateTime date,
  ) {
    if (session.type != ClassSessionType.weekly ||
        session.weekday != date.weekday ||
        !insideSchedule(schedule, date) ||
        (session.recurrenceEndDate != null &&
            !dateOnly(date).isBefore(dateOnly(session.recurrenceEndDate!)))) {
      throw Exception('Date must be an existing weekly class occurrence.');
    }
  }

  List<DateTime> mismatchedDates(ClassSession session) {
    final result = <DateTime>[];
    for (final date in session.unavailableDates.keys) {
      if (session.type != ClassSessionType.weekly ||
          date.weekday != session.weekday) {
        result.add(date);
      }
    }
    return result;
  }

  bool insideSchedule(ClassSchedule schedule, DateTime date) {
    final day = dateOnly(date);
    final start = dateOnly(schedule.startDate);
    if (day.isBefore(start)) {
      return false;
    }
    if (schedule.endDate != null && day.isAfter(dateOnly(schedule.endDate!))) {
      return false;
    }
    return true;
  }

  bool isUnavailable(ClassSession session, DateTime date) {
    final target = dateOnly(date);
    for (final key in session.unavailableDates.keys) {
      if (dateOnly(key) == target) {
        return true;
      }
    }
    return false;
  }

  void removeUnavailableDate(ClassSession session, DateTime date) {
    final target = dateOnly(date);
    final keysToRemove = <DateTime>[];
    for (final key in session.unavailableDates.keys) {
      if (dateOnly(key) == target) {
        keysToRemove.add(key);
      }
    }
    for (final key in keysToRemove) {
      session.unavailableDates.remove(key);
    }
  }

  bool overlaps(ClassOccurrence first, ClassOccurrence second) {
    return first.start.isBefore(second.end) && first.end.isAfter(second.start);
  }

  List<ClassOccurrence> buildOccurrences(
    ClassSchedule schedule,
    ClassSession session,
    DateTime from,
    DateTime to,
  ) {
    final result = <ClassOccurrence>[];
    if (!from.isBefore(to)) {
      return result;
    }
    if (session.type == ClassSessionType.makeup) {
      final date = dateOnly(session.date!);
      if (insideSchedule(schedule, date)) {
        addOccurrence(result, schedule, session, date, from, to);
      }
      return result;
    }

    DateTime day = dateOnly(from);
    final scheduleStart = dateOnly(schedule.startDate);
    if (day.isBefore(scheduleStart)) {
      day = scheduleStart;
    }
    while (day.isBefore(to)) {
      if (schedule.endDate != null &&
          day.isAfter(dateOnly(schedule.endDate!))) {
        break;
      }
      if (session.recurrenceEndDate != null &&
          !day.isBefore(dateOnly(session.recurrenceEndDate!))) {
        break;
      }
      if (day.weekday == session.weekday && !isUnavailable(session, day)) {
        addOccurrence(result, schedule, session, day, from, to);
      }
      day = DateTime(day.year, day.month, day.day + 1);
    }
    return result;
  }

  void addOccurrence(
    List<ClassOccurrence> result,
    ClassSchedule schedule,
    ClassSession session,
    DateTime day,
    DateTime from,
    DateTime to, {
    bool isUnavailable = false,
    String? unavailableReason,
  }) {
    final start = DateTime(
      day.year,
      day.month,
      day.day,
      session.startMinutes ~/ 60,
      session.startMinutes % 60,
    );
    final end = DateTime(
      day.year,
      day.month,
      day.day,
      session.endMinutes ~/ 60,
      session.endMinutes % 60,
    );
    if (start.isBefore(to) && end.isAfter(from)) {
      result.add(
        ClassOccurrence(
          scheduleId: schedule.id,
          sessionId: session.id,
          courseId: session.courseId,
          type: session.type,
          start: start,
          end: end,
          room: session.room,
          preparationNotes: session.preparationNotes,
          isUnavailable: isUnavailable,
          unavailableReason: unavailableReason,
        ),
      );
    }
  }

  List<ClassOccurrence> allOccurrences(DateTime from, DateTime to) {
    validateRange(from, to);
    final result = <ClassOccurrence>[];
    for (final schedule in schedules) {
      validateSchedule(schedule);
      for (final session in schedule.sessions) {
        validateSession(schedule, session, replacingId: session.id);
        result.addAll(buildOccurrences(schedule, session, from, to));
      }
    }
    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  List<String> previewConflicts(
    ClassSchedule schedule,
    ClassSession session,
    DateTime from,
    DateTime to, {
    String? excludingId,
  }) {
    validateRange(from, to);
    final warnings = <String>[];
    if (session.type == ClassSessionType.makeup &&
        !insideSchedule(schedule, session.date!)) {
      warnings.add(
        'Makeup is outside the timetable dates and will be excluded from upcoming occurrences.',
      );
    }
    final proposed = buildOccurrences(schedule, session, from, to);
    final existing = allOccurrences(from, to);
    for (final occurrence in proposed) {
      for (final other in existing) {
        if (other.sessionId != excludingId && overlaps(occurrence, other)) {
          warnings.add(
            'Session overlaps ${other.sessionId} at ${occurrence.start}.',
          );
        }
      }
    }
    return warnings;
  }

  List<String> previewScheduleUpdate(
    ClassSchedule current,
    ClassSchedule proposed,
    DateTime from,
    DateTime to,
  ) {
    validateSchedule(proposed);
    validateRange(from, to);

    final warnings = <String>[];
    final proposedOccurrences = <ClassOccurrence>[];
    for (final session in current.sessions) {
      validateSession(current, session, replacingId: session.id);
      proposedOccurrences.addAll(
        buildOccurrences(proposed, session, from, to),
      );
      if (session.type == ClassSessionType.makeup &&
          !insideSchedule(proposed, session.date!)) {
        warnings.add(
          'Makeup ${session.id} will be outside the timetable dates.',
        );
      }
    }

    final existing = allOccurrences(from, to);
    for (int i = 0; i < proposedOccurrences.length; i++) {
      final occurrence = proposedOccurrences[i];
      for (final other in existing) {
        if (other.scheduleId != current.id && overlaps(occurrence, other)) {
          warnings.add(
            'Session ${occurrence.sessionId} overlaps ${other.sessionId} at ${occurrence.start}.',
          );
        }
      }
      for (int j = i + 1; j < proposedOccurrences.length; j++) {
        if (overlaps(occurrence, proposedOccurrences[j])) {
          warnings.add(
            'Sessions ${occurrence.sessionId} and ${proposedOccurrences[j].sessionId} overlap.',
          );
        }
      }
    }
    return warnings;
  }

  List<String> previewCourseMove(
    String courseId,
    String targetId,
    DateTime from,
    DateTime to,
  ) {
    final target = getSchedule(targetId);
    validateSchedule(target);
    ClassSchedule? owner;
    int count = 0;
    for (final schedule in schedules) {
      if (schedule.hasCourseId(courseId)) {
        owner = schedule;
        count++;
      }
    }
    if (count != 1 || owner == null) {
      throw Exception('Course must belong to exactly one timetable.');
    }
    validateRange(from, to);

    final warnings = <String>[];
    final existing = allOccurrences(from, to);
    final movedOccurrences = <ClassOccurrence>[];
    for (final session in owner.sessions) {
      if (session.courseId != courseId) {
        continue;
      }
      if (owner != target &&
          (dateOnly(owner.startDate) != dateOnly(target.startDate) ||
              owner.endDate != target.endDate)) {
        warnings.add(
          'Session ${session.id} will use the destination timetable dates.',
        );
      }
      if (session.type == ClassSessionType.makeup &&
          !insideSchedule(target, session.date!)) {
        warnings.add(
          'Makeup ${session.id} is outside the destination timetable dates.',
        );
      }
      for (final proposed in buildOccurrences(target, session, from, to)) {
        movedOccurrences.add(proposed);
        for (final other in existing) {
          if (other.courseId != courseId && overlaps(proposed, other)) {
            warnings.add(
              'Session ${session.id} overlaps ${other.sessionId} at ${proposed.start}.',
            );
          }
        }
      }
    }
    for (int i = 0; i < movedOccurrences.length; i++) {
      for (int j = i + 1; j < movedOccurrences.length; j++) {
        if (overlaps(movedOccurrences[i], movedOccurrences[j])) {
          warnings.add(
            'Moved sessions ${movedOccurrences[i].sessionId} and ${movedOccurrences[j].sessionId} overlap.',
          );
        }
      }
    }
    return warnings;
  }

  void addUnavailableOccurrences(
    List<ClassOccurrence> result,
    String? scheduleId,
    DateTime from,
    DateTime to,
  ) {
    for (final schedule in schedules) {
      if (scheduleId != null && schedule.id != scheduleId) {
        continue;
      }
      for (final session in schedule.sessions) {
        if (session.type != ClassSessionType.weekly) {
          continue;
        }
        for (final entry in session.unavailableDates.entries) {
          final day = dateOnly(entry.key);
          final stopDate = session.recurrenceEndDate;
          if (day.weekday != session.weekday ||
              !insideSchedule(schedule, day)) {
            continue;
          }
          if (stopDate != null && !day.isBefore(dateOnly(stopDate))) {
            continue;
          }
          addOccurrence(
            result,
            schedule,
            session,
            day,
            from,
            to,
            isUnavailable: true,
            unavailableReason: entry.value,
          );
        }
      }
    }
  }
}
