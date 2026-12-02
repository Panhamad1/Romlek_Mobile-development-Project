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

  List<String> previewUpdateSchedule(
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
    return _logic.previewScheduleUpdate(current, proposed, from, to);
  }

  bool updateSchedule(
    String id, {
    required String name,
    required DateTime startDate,
    required DateTime from,
    required DateTime to,
    DateTime? endDate,
    String? schoolName,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    final warnings = previewUpdateSchedule(
      id,
      name: name,
      startDate: startDate,
      from: from,
      to: to,
      endDate: endDate,
      schoolName: schoolName,
    );
    if (!confirmed || (warnings.isNotEmpty && !saveAnyway)) {
      return false;
    }
    final schedule = _logic.getSchedule(id);
    schedule.name = name.trim();
    schedule.startDate = _logic.dateOnly(startDate);
    schedule.endDate = endDate == null ? null : _logic.dateOnly(endDate);
    schedule.schoolName = schoolName;
    return true;
  }

  List<String> previewAddSession(
    String scheduleId,
    ClassSession session, {
    required DateTime from,
    required DateTime to,
  }) {
    final schedule = _logic.getSchedule(scheduleId);
    _logic.validateSession(schedule, session);
    return _logic.previewConflicts(schedule, session, from, to);
  }

  bool addSession(
    String scheduleId,
    ClassSession session, {
    required DateTime from,
    required DateTime to,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    final warnings = previewAddSession(scheduleId, session, from: from, to: to);
    if (!confirmed || (warnings.isNotEmpty && !saveAnyway)) {
      return false;
    }
    final schedule = _logic.getSchedule(scheduleId);
    schedule.addSession(session.copy());
    return true;
  }

  bool addMakeup(
    String scheduleId,
    ClassSession session, {
    required DateTime from,
    required DateTime to,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    if (session.type != ClassSessionType.makeup) {
      throw Exception('A makeup session is required.');
    }
    return addSession(
      scheduleId,
      session,
      from: from,
      to: to,
      confirmed: confirmed,
      saveAnyway: saveAnyway,
    );
  }

  List<String> previewUpdateSession(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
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
    for (final date in mismatched) {
      candidate.unavailableDates.remove(date);
    }
    _logic.validateSession(schedule, candidate, replacingId: current.id);
    final warnings = _logic.previewConflicts(
      schedule,
      candidate,
      from,
      to,
      excludingId: current.id,
    );
    if (mismatched.isNotEmpty) {
      warnings.add(
        'Unavailable dates no longer match the weekday. Explicit confirmation is required before clearing them.',
      );
    }
    return warnings;
  }

  bool updateWeeklySession(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
    bool clearUnavailableDates = false,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    if (proposed.type != ClassSessionType.weekly) {
      throw Exception('A weekly session is required.');
    }
    return _updateSession(
      scheduleId,
      proposed,
      from: from,
      to: to,
      confirmed: confirmed,
      saveAnyway: saveAnyway,
      clearUnavailableDates: clearUnavailableDates,
    );
  }

  bool updateMakeup(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    if (proposed.type != ClassSessionType.makeup) {
      throw Exception('A makeup session is required.');
    }
    return _updateSession(
      scheduleId,
      proposed,
      from: from,
      to: to,
      confirmed: confirmed,
      saveAnyway: saveAnyway,
    );
  }

  bool _updateSession(
    String scheduleId,
    ClassSession proposed, {
    required DateTime from,
    required DateTime to,
    required bool confirmed,
    required bool saveAnyway,
    bool clearUnavailableDates = false,
  }) {
    final warnings = previewUpdateSession(
      scheduleId,
      proposed,
      from: from,
      to: to,
    );
    final schedule = _logic.getSchedule(scheduleId);
    final current = _logic.getSession(schedule, proposed.id);
    final candidate = proposed.copy();
    candidate.unavailableDates.clear();
    candidate.unavailableDates.addAll(current.unavailableDates);
    final mismatched = _logic.mismatchedDates(candidate);
    if (!confirmed || (mismatched.isNotEmpty && !clearUnavailableDates)) {
      return false;
    }
    for (final date in mismatched) {
      candidate.unavailableDates.remove(date);
    }
    if (warnings.isNotEmpty && !saveAnyway) {
      return false;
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

  List<String> previewRestoreUnavailable(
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
    return _logic.previewConflicts(
      schedule,
      candidate,
      day,
      DateTime(day.year, day.month, day.day + 1),
      excludingId: current.id,
    );
  }

  bool restoreUnavailable(
    String scheduleId,
    String sessionId,
    DateTime date, {
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    final warnings = previewRestoreUnavailable(scheduleId, sessionId, date);
    if (!confirmed || (warnings.isNotEmpty && !saveAnyway)) {
      return false;
    }
    final session = _logic.getSession(_logic.getSchedule(scheduleId), sessionId);
    _logic.removeUnavailableDate(session, date);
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

  List<String> previewEndWeeklySession(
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
    return _logic.previewConflicts(
      schedule,
      candidate,
      from,
      _logic.dateOnly(endDate),
      excludingId: session.id,
    );
  }

  bool endWeeklySession(
    String scheduleId,
    String sessionId,
    DateTime endDate, {
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    final warnings = previewEndWeeklySession(scheduleId, sessionId, endDate);
    final schedule = _logic.getSchedule(scheduleId);
    final session = _logic.getSession(schedule, sessionId);
    if (session.type != ClassSessionType.weekly) {
      throw Exception('Only a weekly session can be ended.');
    }
    final candidate = session.copy();
    candidate.recurrenceEndDate = _logic.dateOnly(endDate);
    _logic.validateSession(schedule, candidate, replacingId: session.id);
    if (!confirmed || (warnings.isNotEmpty && !saveAnyway)) {
      return false;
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

  List<String> previewCourseMove(
    String courseId,
    String targetId,
    DateTime from,
    DateTime to,
  ) {
    return _logic.previewCourseMove(courseId, targetId, from, to);
  }
}
