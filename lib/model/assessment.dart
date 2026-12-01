enum AssessmentType { quiz, exam }

class Assessment {
  final String id;
  String? courseId;
  String? subjectName;
  String title;
  AssessmentType type;
  DateTime dateTime;
  String? notes;
  String? preparationNotes;

  Assessment({
    required this.id,
    this.courseId,
    this.subjectName,
    required this.title,
    required this.type,
    required this.dateTime,
    this.notes,
    this.preparationNotes,
  });
}
