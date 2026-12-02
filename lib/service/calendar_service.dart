import '../model/assignment.dart';
import '../model/assessment.dart';
import '../model/class_schedule.dart';
import 'assignment_service.dart';
import 'assessment_service.dart';
import 'timetable_logic.dart';
import 'timetable_service.dart';

class CalendarItem {
  final DateTime dateTime;
  final Assignment? assignment;
  final Assessment? assessment;
  final ClassOccurrence? classOccurrence;

  CalendarItem._({
    required this.dateTime,
    this.assignment,
    this.assessment,
    this.classOccurrence,
  });

  bool get isUnavailable {
    final occurrence = classOccurrence;
    if(occurrence == null){
      return false;
    }
    return occurrence.isUnavailable;
  }

  String? get unavailableReason {
    final occurrence = classOccurrence;
    if(occurrence == null){
      return null;
    }
    return occurrence.unavailableReason;
  }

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
    for(final occurrence in timetableService.getCalendarClassOccurrences(
      scheduleId, from, to, unorganizedOnly: unorganizedOnly,
    )){
      result.add(CalendarItem._(dateTime: occurrence.start, classOccurrence: occurrence));
    }
    result.sort((a, b){
      final order = a.dateTime.compareTo(b.dateTime);
      if(order != 0){
        return order;
      }
      return a.sortKey.compareTo(b.sortKey);
    });
    return result;
  }

}
