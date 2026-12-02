import '../model/class_schedule.dart';
import '../model/class_session.dart';
import '../model/course.dart';
import 'timetable_logic.dart';

class TimetableService {
  final List<ClassSchedule> schedules;
  final List<Course> courses;
  late final TimetableLogic _logic;

  TimetableService({required this.schedules, required this.courses}) {
    _logic = TimetableLogic(schedules: schedules, courses: courses);
  }

  ClassSchedule addSchedule({
    required String id,
    required String name,
    required DateTime startDate,
    DateTime? endDate,
    String? schoolName,
  }) {
    for (final existing in schedules) {
      if (existing.id == id) {
        throw Exception('Timetable ID already exists.');
      }
    }
    final schedule = ClassSchedule(
      id: id,
      name: name.trim(),
      startDate: _logic.dateOnly(startDate),
      endDate: endDate == null ? null : _logic.dateOnly(endDate),
      schoolName: schoolName,
    );
    _logic.validateSchedule(schedule);
    schedules.add(schedule);
    return schedule;
  }

  bool updateSchedule(
    String id, {
    required String name,
    required DateTime startDate,
    required DateTime from,
    required DateTime to,
    DateTime? endDate,
    String? schoolName,
  }) {
    final current = _logic.getSchedule(id);
    final proposed = ClassSchedule(
      id: id,
      name: name.trim(),
      startDate: _logic.dateOnly(startDate),
      endDate: endDate == null ? null : _logic.dateOnly(endDate),
      schoolName: schoolName,
    );
    _logic.ensureNoScheduleConflicts(current, proposed, from, to);

    current.name = name.trim();
    current.startDate = _logic.dateOnly(startDate);
    current.endDate = endDate == null ? null : _logic.dateOnly(endDate);
    current.schoolName = schoolName;
    return true;
  }

  bool addSession(
    String scheduleId,
    ClassSession session, {
    required DateTime from,
    required DateTime to,
  }) {
    final schedule = _logic.getSchedule(scheduleId);
    _logic.validateSession(schedule, session);
    final warnings = _logic.findSessionWarnings(schedule, session, from, to);
    if (warnings.isNotEmpty) {
      throw Exception(warnings.first);
    }
    schedule.addSession(session.copy());
    return true;
  }

  List<String> previewAddMakeup(
    String scheduleId,
    ClassSession session, {
    required DateTime from,
    required DateTime to,
  }) {
    if (session.type != ClassSessionType.makeup) {
      throw Exception('A makeup session is required.');
    }
    final schedule = _logic.getSchedule(scheduleId);
    _logic.validateSession(schedule, session);
    return _logic.findSessionWarnings(schedule, session, from, to);
  }

  bool addMakeup(
    String scheduleId,
    ClassSession session, {
    required DateTime from,
    required DateTime to,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    final warnings = previewAddMakeup(
      scheduleId,
      session,
      from: from,
      to: to,
    );
    if (!confirmed || (warnings.isNotEmpty && !saveAnyway)) {
      return false;
    }
    final schedule = _logic.getSchedule(scheduleId);
    schedule.addSession(session.copy());
    return true;
  }

  bool updateWeeklySession(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
    bool clearUnavailableDates = false,
  }) {
    if (proposed.type != ClassSessionType.weekly) {
      throw Exception('A weekly session is required.');
    }
    return _updateSession(
      scheduleId,
      proposed,
      from: from,
      to: to,
      clearUnavailableDates: clearUnavailableDates,
    );
  }

  bool updateMakeup(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
  }) {
    if (proposed.type != ClassSessionType.makeup) {
      throw Exception('A makeup session is required.');
    }
    return _updateSession(
      scheduleId,
      proposed,
      from: from,
      to: to,
    );
  }

  bool _updateSession(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
    bool clearUnavailableDates = false,
  }) {
    final schedule = _logic.getSchedule(scheduleId);
    final current = _logic.getSession(schedule, proposed.id);
    if (current.type != proposed.type) {
      throw Exception('Session type cannot change.');
    }
    final candidate = proposed.copy();
    candidate.unavailableDates.clear();
    candidate.unavailableDates.addAll(current.unavailableDates);
    final mismatched = _logic.mismatchedDates(candidate);
    if (mismatched.isNotEmpty && !clearUnavailableDates) {
      throw Exception(
        'Unavailable dates no longer match the weekday. Confirm clearing them first.',
      );
    }
    for (final date in mismatched) {
      candidate.unavailableDates.remove(date);
    }
    _logic.validateSession(schedule, candidate, replacingId: current.id);
    final warnings = _logic.findSessionWarnings(
      schedule,
      candidate,
      from,
      to,
      excludingId: current.id,
    );
    if (warnings.isNotEmpty) {
      throw Exception(warnings.first);
    }

    current.courseId = candidate.courseId;
    current.weekday = candidate.weekday;
    current.date =
        candidate.date == null ? null : _logic.dateOnly(candidate.date!);
    current.startMinutes = candidate.startMinutes;
    current.endMinutes = candidate.endMinutes;
    current.room = candidate.room;
    current.preparationNotes = candidate.preparationNotes;
    current.recurrenceEndDate = candidate.recurrenceEndDate == null
        ? null
        : _logic.dateOnly(candidate.recurrenceEndDate!);
    current.unavailableDates.clear();
    current.unavailableDates.addAll(candidate.unavailableDates);
    return true;
  }

  bool deleteSession(
    String scheduleId,
    String sessionId, {
    required bool confirmed,
  }) {
    final schedule = _logic.getSchedule(scheduleId);
    _logic.getSession(schedule, sessionId);
    if (!confirmed) {
      return false;
    }
    schedule.removeSession(sessionId);
    return true;
  }

  void markUnavailable(
    String scheduleId,
    String sessionId,
    DateTime date, {
    String? reason,
  }) {
    final schedule = _logic.getSchedule(scheduleId);
    final session = _logic.getSession(schedule, sessionId);
    _logic.validateSession(schedule, session, replacingId: session.id);
    _logic.validateWeeklyDate(schedule, session, date);
    session.unavailableDates[_logic.dateOnly(date)] = reason;
  }

  bool restoreUnavailable(
    String scheduleId,
    String sessionId,
    DateTime date,
  ) {
    final schedule = _logic.getSchedule(scheduleId);
    final current = _logic.getSession(schedule, sessionId);
    _logic.validateWeeklyDate(schedule, current, date);
    if (!_logic.isUnavailable(current, date)) {
      throw Exception('This class date is not unavailable.');
    }
    final candidate = current.copy();
    _logic.removeUnavailableDate(candidate, date);
    _logic.validateSession(schedule, candidate, replacingId: current.id);
    final day = _logic.dateOnly(date);
    final warnings = _logic.findSessionWarnings(
      schedule,
      candidate,
      day,
      DateTime(day.year, day.month, day.day + 1),
      excludingId: current.id,
    );
    if (warnings.isNotEmpty) {
      throw Exception(warnings.first);
    }
    _logic.removeUnavailableDate(current, date);
    return true;
  }

  Map<DateTime, String?> getUnavailableDates(
    String scheduleId,
    String sessionId,
    DateTime from,
    DateTime to,
  ) {
    _logic.validateRange(from, to);
    final schedule = _logic.getSchedule(scheduleId);
    final session = _logic.getSession(schedule, sessionId);
    _logic.validateSession(schedule, session, replacingId: session.id);
    final result = <DateTime, String?>{};
    for (final entry in session.unavailableDates.entries) {
      final date = _logic.dateOnly(entry.key);
      if (!date.isBefore(from) && date.isBefore(to)) {
        result[date] = entry.value;
      }
    }
    return result;
  }

  bool endWeeklySession(
    String scheduleId,
    String sessionId,
    DateTime endDate,
  ) {
    final schedule = _logic.getSchedule(scheduleId);
    final session = _logic.getSession(schedule, sessionId);
    if (session.type != ClassSessionType.weekly) {
      throw Exception('Only a weekly session can be ended.');
    }
    final candidate = session.copy();
    candidate.recurrenceEndDate = _logic.dateOnly(endDate);
    _logic.validateSession(schedule, candidate, replacingId: session.id);
    DateTime from = _logic.dateOnly(endDate);
    if (session.recurrenceEndDate != null &&
        _logic.dateOnly(session.recurrenceEndDate!).isBefore(from)) {
      from = _logic.dateOnly(session.recurrenceEndDate!);
    }
    final warnings = _logic.findSessionWarnings(
      schedule,
      candidate,
      from,
      _logic.dateOnly(endDate),
      excludingId: session.id,
    );
    if (warnings.isNotEmpty) {
      throw Exception(warnings.first);
    }
    session.recurrenceEndDate = _logic.dateOnly(endDate);
    return true;
  }

  List<ClassOccurrence> getClassOccurrences(
    String? scheduleId,
    DateTime from,
    DateTime to, {
    bool unorganizedOnly = false,
  }) {
    _logic.validateRange(from, to);
    if (unorganizedOnly) {
      if (scheduleId != null) {
        throw Exception('Choose a timetable or Unorganized Items, not both.');
      }
      return [];
    }
    if (scheduleId == null) {
      return _logic.allOccurrences(from, to);
    }
    final schedule = _logic.getSchedule(scheduleId);
    _logic.validateSchedule(schedule);
    final result = <ClassOccurrence>[];
    for (final session in schedule.sessions) {
      _logic.validateSession(schedule, session, replacingId: session.id);
      result.addAll(_logic.buildOccurrences(schedule, session, from, to));
    }
    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  List<ClassOccurrence> getCalendarClassOccurrences(
    String? scheduleId,
    DateTime from,
    DateTime to, {
    bool unorganizedOnly = false,
  }) {
    final result = getClassOccurrences(
      scheduleId,
      from,
      to,
      unorganizedOnly: unorganizedOnly,
    );
    if (unorganizedOnly || !from.isBefore(to)) {
      return result;
    }
    _logic.addUnavailableOccurrences(result, scheduleId, from, to);
    result.sort((a, b) {
      final order = a.start.compareTo(b.start);
      if (order != 0) {
        return order;
      }
      return a.sessionId.compareTo(b.sessionId);
    });
    return result;
  }

  List<List<ClassOccurrence>> findConflicts(DateTime from, DateTime to) {
    final occurrences = _logic.allOccurrences(from, to);
    final conflicts = <List<ClassOccurrence>>[];
    for (int i = 0; i < occurrences.length; i++) {
      for (int j = i + 1; j < occurrences.length; j++) {
        if (_logic.overlaps(occurrences[i], occurrences[j])) {
          conflicts.add([occurrences[i], occurrences[j]]);
        }
      }
    }
    return conflicts;
  }

  void checkCourseMoveConflicts(
    String courseId,
    String targetId,
    DateTime from,
    DateTime to,
  ) {
    _logic.ensureNoCourseMoveConflicts(courseId, targetId, from, to);
  }
}
