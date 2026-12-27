class StudySession {
  final String id;
  DateTime date;
  int durationMinutes;
  String note;

  StudySession({
    required this.id,
    required this.date,
    required this.durationMinutes,
    this.note = '',
  });
}
