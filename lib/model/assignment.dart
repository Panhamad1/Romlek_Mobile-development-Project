enum AssignmentStatus { pending, completed }

class Assignment {
  final String id;
  String? courseId;
  String? subjectName;
  String title;
  String? description;
  DateTime? dueDateTime;
  AssignmentStatus status = AssignmentStatus.pending;
  DateTime? completedAt;

  Assignment({
    required this.id,
    this.courseId,
    this.subjectName,
    required this.title,
    this.description,
    this.dueDateTime,
  });
}
