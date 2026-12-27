import '../model/course.dart';

class CourseService {
  final List<Course> courses = [];
  int nextId = 1;

  void validateName(String name, {Course? editing}){
    if(name.trim().isEmpty){
      throw Exception('Enter a course name.');
    }
    for (final course in courses){
      if(course != editing && course.name.toLowerCase() == name.trim().toLowerCase()){
        throw Exception('This course already exists.');
      }
    }
  }

  Course addCourse(String name){
    validateName(name);
    final course = Course(id: 'c$nextId', name: name.trim());
    nextId++;
    courses.add(course);
    return course;
  }

  void updateCourse(Course course, String name){
    validateName(name, editing: course);
    course.name = name.trim();
  }

  int getCompletedCount(Course course){
    int count = 0;
    for (final task in course.tasks){
      if(task.isCompleted){
        count++;
      }
    }
    return count;
  }

  int getCourseProgress(Course course){
    if(course.tasks.isEmpty){
      return 0;
    }
    return (100 * getCompletedCount(course) / course.tasks.length).round();
  }

  int getOverdueCount(Course course, DateTime now){
    int count = 0;
    for (final task in course.tasks){
      if(!task.isCompleted && task.dueDate.isBefore(now)){
        count++;
      }
    }
    return count;
  }

  void deleteCourse(Course course){
    if(course.tasks.isNotEmpty){
      throw Exception('Move or delete all tasks in this course first.');
    }
    if(course.studySessions.isNotEmpty){
      throw Exception('Remove the study sessions in this course first.');
    }
    courses.remove(course);
  }
}
