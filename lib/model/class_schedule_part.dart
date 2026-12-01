part of '../service/timetable_domain.dart';

class ClassSchedule {
  final String id;
  String name;
  String? schoolName;
  DateTime startDate;
  DateTime? endDate;
  final List<String> _courseIds = [];
  List<String> get courseIds => List.unmodifiable(_courseIds);
  final List<ClassSession> _sessions = [];
  List<ClassSession> get sessions => List.unmodifiable(_sessions.map(_copySession));

  ClassSchedule({
    required this.id,
    required this.name,
    required this.startDate,
    this.schoolName,
    this.endDate,
  });
}
