import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/course.dart';
import 'package:romlek/service/course_service.dart';
import 'package:romlek/service/study_service.dart';

void main(){
  test('Yesterday can be in the previous year', (){
    final course = Course(id: 'c', name: 'Math');
    final study = StudyService([course]);
    final today = DateTime(2025, 1, 1);
    study.addStudySession(course, DateTime(2024, 12, 31), 45);
    study.addStudySession(course, today, 60);
    expect(study.getYesterdayStudyMinutes(today), 45);
    expect(study.getTodayStudyMinutes(today), 60);
  });

  test('On Monday compare against all seven days of the previous week', (){
    final course = Course(id: 'c', name: 'English');
    final study = StudyService([course]);
    final monday = DateTime(2025, 1, 6);
    study.addStudySession(course, DateTime(2024, 12, 29), 100);
    study.addStudySession(course, DateTime(2024, 12, 30), 30);
    study.addStudySession(course, DateTime(2025, 1, 5), 60);
    study.addStudySession(course, monday, 20);
    expect(study.getLastWeekStudyMinutes(monday), 90);
    expect(study.getWeeklyStudyMinutes(monday), 20);
  });

  test('Count Monday through Sunday across a year boundary', (){
    final a = Course(id: 'a', name: 'Math');
    final b = Course(id: 'b', name: 'English');
    final study = StudyService([a, b]);
    study.addStudySession(a, DateTime(2024, 12, 29), 5);
    study.addStudySession(a, DateTime(2024, 12, 30), 30);
    study.addStudySession(a, DateTime(2025, 1, 5, 9), 60);
    study.addStudySession(b, DateTime(2025, 1, 5, 16), 15);
    study.addStudySession(b, DateTime(2025, 1, 6), 40);
    final sunday = DateTime(2025, 1, 5, 18);
    expect(study.getTodayStudyMinutes(sunday), 75);
    expect(study.getCourseStudyMinutes(a, sunday), 90);
    expect(study.getWeeklyStudyMinutes(sunday), 105);
    expect(study.getWeeklyStudyMinutes(DateTime(2025, 1, 6)), 40);
    expect(study.getHistory().first.date, DateTime(2025, 1, 6));
  });

  test('Reject missing courses, invalid durations and future dates', (){
    final course = Course(id: 'c', name: 'Math');
    final missing = Course(id: 'b', name: 'French');
    final study = StudyService([course]);
    final today = DateTime.now();
    expect(() => study.addStudySession(missing, today, 10), throwsException);
    expect(() => study.addStudySession(course, today, 0), throwsException);
    expect(() => study.addStudySession(course, today, 1441), throwsException);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    expect(() => study.addStudySession(course, tomorrow, 15), throwsException);
    expect(study.getHistory(), isEmpty);
    study.addStudySession(course, today, 1);
    study.addStudySession(course, today, 1440);
    expect(study.getTodayStudyMinutes(today), 1441);
  });

  test('Editing moves a session only after validation and deletion updates totals', (){
    final courses = CourseService();
    final a = courses.addCourse('Math');
    final b = courses.addCourse('French');
    final study = StudyService(courses.courses);
    final day = DateTime(2024, 4, 1);
    final session = study.addStudySession(a, day, 60);
    expect(() => study.updateStudySession(session, b, day, -1), throwsException);
    expect(study.getCourseStudyMinutes(a, day), 60);
    expect(() => courses.deleteCourse(a), throwsException);
    study.updateStudySession(session, b, day, 40, note: 'Grammar');
    expect(a.studySessions, isEmpty);
    expect(b.studySessions.single.note, 'Grammar');
    expect(study.getWeeklyStudyMinutes(day), 40);
    study.deleteStudySession(session);
    expect(study.getWeeklyStudyMinutes(day), 0);
    courses.deleteCourse(b);
    expect(courses.courses, [a]);
  });
}
