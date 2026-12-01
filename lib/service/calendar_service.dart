import '../model/assignment.dart';
import '../model/assessment.dart';
import '../model/class_schedule.dart';
import '../model/class_session.dart';
import 'assignment_service.dart';
import 'assessment_service.dart';
import 'timetable_service.dart';

class CalendarItem {
  final DateTime dateTime;
  final Assignment? assignment;
  final Assessment? assessment;
  final ClassOccurrence? classOccurrence;
  final bool isUnavailable;
  final String? unavailableReason;

  CalendarItem._({
    required this.dateTime,
    this.assignment,
    this.assessment,
    this.classOccurrence,
    this.isUnavailable = false,
    this.unavailableReason,
  });

  String get sortKey {
    if(assignment != null){
      return 'assignment:${assignment!.id}';
    }
    if(assessment != null){
      return 'assessment:${assessment!.id}';
    }
    return 'class:${classOccurrence!.sessionId}';
  }
}

class CalendarService {
  final AssignmentService assignmentService;
  final AssessmentService assessmentService;
  final TimetableService timetableService;

  CalendarService({
    required this.assignmentService,
    required this.assessmentService,
    required this.timetableService,
  });

  List<CalendarItem> getItems(
    DateTime from,
    DateTime to, {
    String? scheduleId,
    bool unorganizedOnly = false,
  }){
    if(to.isBefore(from)){
      throw Exception('Range end must not precede start.');
    }
    if(scheduleId != null && unorganizedOnly){
      throw Exception('Choose a timetable or Unorganized Items, not both.');
    }
    ClassSchedule? selected;
    if(scheduleId != null){
      for(final schedule in timetableService.schedules){
        if(schedule.id == scheduleId){
          selected = schedule;
        }
      }
      if(selected == null){
        throw Exception('Timetable not found.');
      }
    }
    if(from == to){
      return [];
    }
    final result = <CalendarItem>[];
    for(final assignment in assignmentService.getAssignments(
      schedule: selected, unorganizedOnly: unorganizedOnly,
    )){
      final due = assignment.dueDateTime;
      if(due != null && !due.isBefore(from) && due.isBefore(to)){
        result.add(CalendarItem._(dateTime: due, assignment: assignment));
      }
    }
    for(final assessment in assessmentService.getAssessmentsInRange(
      from, to, schedule: selected, unorganizedOnly: unorganizedOnly,
    )){
      result.add(CalendarItem._(dateTime: assessment.dateTime, assessment: assessment));
    }
    for(final occurrence in timetableService.getClassOccurrences(
      scheduleId, from, to, unorganizedOnly: unorganizedOnly,
    )){
      result.add(CalendarItem._(dateTime: occurrence.start, classOccurrence: occurrence));
    }
    if(!unorganizedOnly){
      for(final schedule in timetableService.schedules){
        if(scheduleId != null && schedule.id != scheduleId){
          continue;
        }
        _addUnavailable(result, schedule, from, to);
      }
    }
    result.sort((a, b){
      final order = a.dateTime.compareTo(b.dateTime);
      return order == 0 ? a.sortKey.compareTo(b.sortKey) : order;
    });
    return result;
  }

  void _addUnavailable(
    List<CalendarItem> result,
    ClassSchedule schedule,
    DateTime from,
    DateTime to,
  ){
    for(final session in schedule.sessions){
      if(session.type != ClassSessionType.weekly){
        continue;
      }
      final dates = timetableService.getUnavailableDates(
        schedule.id, session.id,
        DateTime(from.year, from.month, from.day),
        DateTime(to.year, to.month, to.day + 1),
      );
      for(final entry in dates.entries){
        final day = entry.key;
        if(day.weekday != session.weekday ||
            day.isBefore(DateTime(schedule.startDate.year, schedule.startDate.month, schedule.startDate.day)) ||
            (schedule.endDate != null && day.isAfter(DateTime(schedule.endDate!.year, schedule.endDate!.month, schedule.endDate!.day))) ||
            (session.recurrenceEndDate != null && !day.isBefore(session.recurrenceEndDate!))){
          continue;
        }
        final start = DateTime(day.year, day.month, day.day,
          session.startMinutes ~/ 60, session.startMinutes % 60);
        final end = DateTime(day.year, day.month, day.day,
          session.endMinutes ~/ 60, session.endMinutes % 60);
        if(!start.isBefore(to) || !end.isAfter(from)){
          continue;
        }
        result.add(CalendarItem._(
          dateTime: start,
          classOccurrence: ClassOccurrence(
            scheduleId: schedule.id, sessionId: session.id, courseId: session.courseId,
            type: session.type, start: start, end: end,
            room: session.room, preparationNotes: session.preparationNotes,
          ),
          isUnavailable: true,
          unavailableReason: entry.value,
        ));
      }
    }
  }
}
