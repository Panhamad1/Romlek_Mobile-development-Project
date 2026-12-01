import 'assignment.dart';
import 'assessment.dart';
import 'course.dart';
import 'class_session.dart';

part '../service/course_service_part.dart';
part '../service/timetable_service_part.dart';

class ClassSchedule {
  final String id;
  String name;
  String? schoolName;
  DateTime startDate;
  DateTime? endDate;
  final List<String> _courseIds = [];
  List<String> get courseIds => List.unmodifiable(_courseIds);
  final List<ClassSession> _sessions = [];
  List<ClassSession> get sessions {
    final result = <ClassSession>[];
    for(final session in _sessions){
      result.add(session.copy());
    }
    return List.unmodifiable(result);
  }

  ClassSchedule({
    required this.id,
    required this.name,
    required this.startDate,
    this.schoolName,
    this.endDate,
  });
}
