import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/service/course_service.dart';
import 'package:romlek/service/task_service.dart';

void main(){
  test('Create, rename and remove an empty course', (){
    final service = CourseService();
    final course = service.addCourse('English');
    service.updateCourse(course, 'Writing');
    expect(course.name, 'Writing');
    service.deleteCourse(course);
    expect(service.courses, isEmpty);
  });

  test('Reject empty and duplicate names when creating or editing', (){
    final service = CourseService();
    service.addCourse('Mobile');
    final course = service.addCourse('SQL');
    expect(() => service.addCourse(''), throwsException);
    expect(() => service.addCourse('mobile'), throwsException);
    expect(() => service.updateCourse(course, 'MOBILE'), throwsException);
    expect(course.name, 'SQL');
  });

  test('Even a completed task prevents course deletion', (){
    final service = CourseService();
    final course = service.addCourse('Mobile');
    final tasks = TaskService(service.courses);
    final task = tasks.addTask(course, 'Report', DateTime(2026));
    expect(() => service.deleteCourse(course), throwsException);
    tasks.completeTask(task);
    expect(() => service.deleteCourse(course), throwsException);
    expect(service.courses, contains(course));
  });

  test('Course progress counts tasks and excludes completed work from overdue', (){
    final courses = CourseService();
    final course = courses.addCourse('Mobile');
    final tasks = TaskService(courses.courses);
    final now = DateTime(2025, 1, 2);
    expect(courses.getCourseProgress(course), 0);
    final task = tasks.addTask(course, 'Report', DateTime(2025));
    tasks.addTask(course, 'Quiz', now);
    expect(courses.getOverdueCount(course, now), 1);
    tasks.completeTask(task, now: now);
    expect(courses.getCourseProgress(course), 50);
    expect(courses.getOverdueCount(course, now), 0);
  });
}
