import '../model/course.dart';
import '../model/task.dart';
import '../model/sub_task.dart';

class TaskService {
  final List<Course> courses;
  int nextId = 1;

  TaskService(this.courses);

  void validateTask(Course course, String title){
    if(!courses.contains(course)){
      throw Exception('Select an existing course.');
    }
    if(title.trim().isEmpty){
      throw Exception('Enter a task title.');
    }
  }

  Task addTask(
    Course course,
    String title,
    DateTime dueDate, {
    String description = '',
    List<String> subTaskTitles = const [],
  }){
    validateTask(course, title);
    final task = Task(
      id: 't$nextId',
      title: title.trim(),
      dueDate: dueDate,
      description: description.trim(),
    );
    for(final name in subTaskTitles){
      addSubTask(task, name);
    }
    nextId++;
    course.tasks.add(task);
    return task;
  }

  Course courseOf(Task task){
    for (final course in courses){
      if(course.tasks.contains(task)){
        return course;
      }
    }
    throw Exception('Task not found.');
  }

  void checkEditable(Task task, [SubTask? item]){
    if(task.isCompleted){
      throw Exception('Completed tasks cannot be edited.');
    }
    if(item != null && !task.subTasks.contains(item)){
      throw Exception('This subtask does not belong to the task.');
    }
  }

  void updateTask(
    Task task,
    Course course,
    String title,
    DateTime dueDate, {
    String description = '',
  }){
    checkEditable(task);
    validateTask(course, title);
    final oldCourse = courseOf(task);
    if(oldCourse != course){
      oldCourse.tasks.remove(task);
      course.tasks.add(task);
    }
    task.title = title.trim();
    task.dueDate = dueDate;
    task.description = description.trim();
  }

  void deleteTask(Task task){
    courseOf(task).tasks.remove(task);
    task.subTasks.clear();
  }

  void completeTask(Task task, {DateTime? now}){
    if(task.isCompleted){
      return;
    }
    for (final item in task.subTasks){
      item.isCompleted = true;
    }
    task.completedAt = now ?? DateTime.now();
  }

  bool isCompletedLate(Task task){
    return task.isCompleted && task.completedAt!.isAfter(task.dueDate);
  }

  void validateSubTask(String title){
    if(title.trim().isEmpty){
      throw Exception('Enter a subtask title.');
    }
  }

  void addSubTask(Task task, String title){
    checkEditable(task);
    validateSubTask(title);
    task.subTasks.add(SubTask(title.trim()));
  }

  void updateSubTask(Task task, SubTask item, String title){
    checkEditable(task, item);
    validateSubTask(title);
    item.title = title.trim();
  }

  void deleteSubTask(Task task, SubTask item){
    checkEditable(task, item);
    task.subTasks.remove(item);
  }

  void toggleSubTask(Task task, SubTask item){
    checkEditable(task, item);
    item.isCompleted = !item.isCompleted;
  }

  int getProgress(Task task){
    if(task.subTasks.isEmpty){
      return 0;
    }
    int done = 0;
    for (final item in task.subTasks){
      if(item.isCompleted){
        done++;
      }
    }
    return (done * 100 / task.subTasks.length).round();
  }

  String getDeadlineStatus(Task task, DateTime now){
    if(task.isCompleted){
      return isCompletedLate(task) ? 'Completed late' : 'On time';
    }
    final due = task.dueDate;
    if(due.isBefore(now)){
      return 'Overdue';
    }
    if(due.year == now.year && due.month == now.month && due.day == now.day){
      return 'Due today';
    }
    return 'Upcoming';
  }

  List<Task> getTasksByStatus(List<Task> tasks, String status, DateTime now){
    final List<Task> result = [];
    for(final task in tasks){
      if(getDeadlineStatus(task, now) == status){
        result.add(task);
      }
    }
    return result;
  }

  List<Task> getTasks({required bool completed, Course? filter}){
    final List<Task> result = [];
    for (final course in courses){
      if(filter == null || course == filter){
        for (final task in course.tasks){
          if(task.isCompleted == completed){
            result.add(task);
          }
        }
      }
    }
    result.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return result;
  }
}
