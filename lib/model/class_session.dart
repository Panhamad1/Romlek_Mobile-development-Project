enum ClassSessionType { weekly, makeup }

class ClassSession {
  final String id;
  String courseId;
  ClassSessionType type;
  int? weekday;
  DateTime? date;
  int startMinutes;
  int endMinutes;
  String? room;
  String? preparationNotes;
  DateTime? recurrenceEndDate;
  final Map<DateTime, String?> unavailableDates = {};

  ClassSession({
    required this.id,
    required this.courseId,
    required this.type,
    required this.startMinutes,
    required this.endMinutes,
    this.weekday,
    this.date,
    this.room,
    this.preparationNotes,
    this.recurrenceEndDate,
  });

  ClassSession copy(){
    final makeupDate = date;
    final stopDate = recurrenceEndDate;
    final result = ClassSession(
      id: id,
      courseId: courseId,
      type: type,
      weekday: weekday,
      date: makeupDate == null
          ? null
          : DateTime(makeupDate.year, makeupDate.month, makeupDate.day),
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      room: room,
      preparationNotes: preparationNotes,
      recurrenceEndDate: stopDate == null
          ? null
          : DateTime(stopDate.year, stopDate.month, stopDate.day),
    );
    result.unavailableDates.addAll(unavailableDates);
    return result;
  }
}
