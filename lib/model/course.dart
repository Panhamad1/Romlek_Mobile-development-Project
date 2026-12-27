import 'study_session.dart';
import 'task.dart';

class Course {
  final String id;
  String name;
  final List<Task> tasks = [];
  final List<StudySession> studySessions = [];

  Course({required this.id, required this.name});
}
