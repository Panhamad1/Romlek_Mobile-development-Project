import 'package:flutter_test/flutter_test.dart';
import 'package:romlek/model/course.dart';
import 'package:romlek/service/task_service.dart';

void main(){
  test('An invalid initial subtask prevents saving a partial task', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    expect(
      () => service.addTask(course, 'Essay', DateTime(2027), subTaskTitles: ['Draft', '']),
      throwsException,
    );
    expect(course.tasks, isEmpty);
  });

  test('Require an existing course and task title', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    final missing = Course(id: 'c2', name: 'French');
    expect(() => service.addTask(missing, 'Read', DateTime(2026)), throwsException);
    expect(() => service.addTask(course, '', DateTime(2026)), throwsException);
    expect(course.tasks, isEmpty);
  });

  test('Move a task with its subtasks and delete both together', (){
    final a = Course(id: 'c1', name: 'English');
    final b = Course(id: 'c2', name: 'French');
    final service = TaskService([a, b]);
    final task = service.addTask(a, 'Read', DateTime(2026));
    service.addSubTask(task, 'Chapter 1');
    expect(() => service.updateTask(task, b, '', DateTime(2027)), throwsException);
    expect(service.courseOf(task), a);
    service.updateTask(task, b, 'Study', DateTime(2027), description: 'Book');
    expect(a.tasks, isEmpty);
    expect(b.tasks.single.title, 'Study');
    expect(task.description, 'Book');
    expect(task.subTasks.single.title, 'Chapter 1');
    service.deleteTask(task);
    expect(b.tasks, isEmpty);
    expect(task.subTasks, isEmpty);
  });

  test('A task can be completed without subtasks', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    final task = service.addTask(course, 'Read', DateTime(2026));
    expect(service.getProgress(task), 0);
    service.completeTask(task);
    expect(service.getTasks(completed: true), [task]);
    expect(service.getTasks(completed: false), isEmpty);
  });

  test('Progress can reach 100 percent without completing the task', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    final task = service.addTask(course, 'Read', DateTime(2026));
    expect(() => service.addSubTask(task, ''), throwsException);
    service.addSubTask(task, 'One');
    service.addSubTask(task, 'Two');
    final item = task.subTasks.first;
    service.updateSubTask(task, item, 'First');
    expect(item.title, 'First');
    service.toggleSubTask(task, item);
    expect(service.getProgress(task), 50);
    service.toggleSubTask(task, task.subTasks.last);
    expect(service.getProgress(task), 100);
    expect(task.isCompleted, isFalse);
    service.toggleSubTask(task, item);
    service.deleteSubTask(task, task.subTasks.last);
    expect(service.getProgress(task), 0);
  });

  test('Completed tasks and their subtasks are read-only but the task can be deleted', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    final task = service.addTask(course, 'Essay', DateTime(2027), subTaskTitles: ['Draft']);
    final item = task.subTasks.single;
    service.completeTask(task);

    expect(() => service.updateTask(task, course, 'New', DateTime(2028)), throwsException);
    expect(() => service.addSubTask(task, 'Review'), throwsException);
    expect(() => service.updateSubTask(task, item, 'New'), throwsException);
    expect(() => service.toggleSubTask(task, item), throwsException);
    expect(() => service.deleteSubTask(task, item), throwsException);
    expect(task.title, 'Essay');
    expect(task.subTasks.single.title, 'Draft');
    expect(item.isCompleted, isTrue);
    service.deleteTask(task);
    expect(course.tasks, isEmpty);
  });

  test('Completing a task finishes remaining subtasks', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    final task = service.addTask(course, 'Read', DateTime(2026));
    service.addSubTask(task, 'One');
    service.completeTask(task);
    expect(task.isCompleted, isTrue);
    expect(task.subTasks.single.isCompleted, isTrue);
  });

  test('Check before, exactly at and after the deadline', (){
    final course = Course(id: 'c1', name: 'English');
    final service = TaskService([course]);
    final due = DateTime(2026, 12, 2, 10);
    final task = service.addTask(course, 'Read', due);
    expect(service.getDeadlineStatus(task, DateTime(2026, 12, 1)), 'Upcoming');
    expect(service.getDeadlineStatus(task, DateTime(2026, 12, 2)), 'Due today');
    expect(service.getDeadlineStatus(task, due), 'Due today');
    expect(service.getDeadlineStatus(task, due.add(const Duration(seconds: 1))), 'Overdue');
    service.completeTask(task, now: due);
    expect(service.getDeadlineStatus(task, DateTime(2027)), 'On time');
    final other = service.addTask(course, 'Write', due);
    service.completeTask(other, now: due.add(const Duration(minutes: 1)));
    expect(service.getDeadlineStatus(other, DateTime(2027)), 'Completed late');
  });

  test('Sort by deadline and filter by course', (){
    final a = Course(id: 'c1', name: 'English');
    final b = Course(id: 'c2', name: 'French');
    final service = TaskService([a, b]);
    final last = service.addTask(a, 'Read', DateTime(2027));
    final first = service.addTask(b, 'Study', DateTime(2026));
    expect(service.getTasks(completed: false), [first, last]);
    expect(service.getTasks(completed: false, filter: a), [last]);
  });

  test('Task sections keep deadline order and skip other statuses', (){
    final course = Course(id: 'a', name: 'English');
    final service = TaskService([course]);
    final now = DateTime(2026, 12, 2, 9);
    final later = service.addTask(course, 'Read', DateTime(2026, 12, 2, 15));
    final first = service.addTask(course, 'Draft', now);
    final overdue = service.addTask(course, 'Study', DateTime(2026, 12, 1));
    final pending = service.getTasks(completed: false);

    expect(service.getTasksByStatus(pending, 'Due today', now), [first, later]);
    expect(service.getTasksByStatus(pending, 'Overdue', now), [overdue]);
    expect(service.getTasksByStatus(pending, 'Upcoming', now), isEmpty);
  });
}
