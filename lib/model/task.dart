import 'sub_task.dart';

class Task {
  final String id;
  String title;
  String description;
  DateTime dueDate;
  DateTime? completedAt;
  bool get isCompleted => completedAt != null;
  final List<SubTask> subTasks = [];

  Task({required this.id, required this.title, required this.dueDate, this.description = ''});
}
