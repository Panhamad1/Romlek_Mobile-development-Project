import '../model/course.dart';
import '../model/study_session.dart';

class StudyService {
  final List<Course> courses;
  int nextId = 1;

  StudyService(this.courses);

  void validate(Course course, DateTime date, int minutes){
    if(!courses.contains(course)){
      throw Exception('Select an existing course.');
    }
    if(minutes < 1 || minutes > 1440){
      throw Exception('Enter between 1 and 1440 minutes.');
    }
    if(DateTime(date.year, date.month, date.day).isAfter(DateTime.now())){
      throw Exception('Choose today or an earlier date.');
    }
  }

  StudySession addStudySession(Course course, DateTime date, int minutes, {String note = ''}){
    validate(course, date, minutes);
    final session = StudySession(
      id: 's$nextId',
      date: DateTime(date.year, date.month, date.day),
      durationMinutes: minutes,
      note: note.trim(),
    );
    nextId++;
    course.studySessions.add(session);
    return session;
  }

  Course courseOf(StudySession session){
    for (final course in courses){
      if(course.studySessions.contains(session)){
        return course;
      }
    }
    throw Exception('Study session not found.');
  }

  void updateStudySession(
    StudySession session,
    Course course,
    DateTime date,
    int minutes, {
    String note = '',
  }){
    validate(course, date, minutes);
    final previous = courseOf(session);
    if(previous != course){
      previous.studySessions.remove(session);
      course.studySessions.add(session);
    }
    session.date = DateTime(date.year, date.month, date.day);
    session.durationMinutes = minutes;
    session.note = note.trim();
  }

  void deleteStudySession(StudySession session){
    courseOf(session).studySessions.remove(session);
  }

  List<StudySession> getHistory(){
    final List<StudySession> history = [];
    for (final course in courses){
      history.addAll(course.studySessions);
    }
    history.sort((a, b) => b.date.compareTo(a.date));
    return history;
  }

  int getTodayStudyMinutes(DateTime now){
    final today = DateTime(now.year, now.month, now.day);
    int total = 0;
    for (final course in courses){
      for (final session in course.studySessions){
        if(session.date == today){
          total += session.durationMinutes;
        }
      }
    }
    return total;
  }

  int getYesterdayStudyMinutes(DateTime now){
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    return getTodayStudyMinutes(yesterday);
  }

  int getCourseStudyMinutes(Course course, DateTime now){
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    int total = 0;
    for (final session in course.studySessions){
      if(!session.date.isBefore(monday) && session.date.isBefore(nextMonday)){
        total += session.durationMinutes;
      }
    }
    return total;
  }

  int getWeeklyStudyMinutes(DateTime now){
    int total = 0;
    for (final course in courses){
      total += getCourseStudyMinutes(course, now);
    }
    return total;
  }

  int getLastWeekStudyMinutes(DateTime now){
    final lastWeek = DateTime(now.year, now.month, now.day - 7);
    return getWeeklyStudyMinutes(lastWeek);
  }
}
