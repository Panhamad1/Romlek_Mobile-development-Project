part of '../model/class_schedule.dart';

class CourseService {
  final List<ClassSchedule> schedules;
  final List<Course> courses;
  final List<Assignment> assignments;
  final List<Assessment> assessments;

  CourseService({
    required this.schedules,
    required this.courses,
    required this.assignments,
    required this.assessments,
  });

  Course addCourse({
    required String id,
    required String scheduleId,
    required String name,
  }){
    final schedule = _getSchedule(scheduleId);
    if(id.trim().isEmpty){
      throw Exception('Course ID must not be blank.');
    }
    for(final course in courses){
      if(course.id == id){
        throw Exception('Course ID already exists.');
      }
    }
    for(final timetable in schedules){
      if(timetable._courseIds.contains(id)){
        throw Exception('Course ID already belongs to a timetable.');
      }
    }
    _validateName(schedule, name);

    final course = Course(id: id, name: name);
    courses.add(course);
    schedule._courseIds.add(course.id);
    return course;
  }

  void renameCourse(String courseId, String newName){
    final course = _getCourse(courseId);
    final owner = _getOwner(courseId);
    _validateName(owner, newName, excludingId: courseId);
    course.rename(newName);
  }

  List<Course> getCoursesForSchedule(String scheduleId){
    final schedule = _getSchedule(scheduleId);
    final result = <Course>[];
    for(final courseId in schedule._courseIds){
      final course = _getCourse(courseId);
      _getOwner(courseId);
      result.add(course);
    }
    return result;
  }

  bool deleteCourse(String courseId, {required bool confirmed}){
    final course = _getCourse(courseId);
    final owner = _getOwner(courseId);
    if(!confirmed){
      return false;
    }

    owner._sessions.removeWhere((session) => session.courseId == courseId);
    _detachCourseItems(course);
    owner._courseIds.remove(courseId);
    courses.remove(course);
    return true;
  }

  List<String> previewMoveCourse(
    String courseId,
    String targetScheduleId, {
    required DateTime from,
    required DateTime to,
  }){
    _getCourse(courseId);
    _getOwner(courseId);
    final target = _getSchedule(targetScheduleId);
    _validateName(target, _getCourse(courseId).name, excludingId: courseId);
    return TimetableService(
      schedules: schedules,
      courses: courses,
    ).previewCourseMove(courseId, targetScheduleId, from, to);
  }

  bool moveCourse(
    String courseId,
    String targetScheduleId, {
    required DateTime from,
    required DateTime to,
    bool confirmed = true,
    bool saveAnyway = false,
  }){
    final warnings = previewMoveCourse(
      courseId,
      targetScheduleId,
      from: from,
      to: to,
    );
    if(!confirmed || (warnings.isNotEmpty && !saveAnyway)){
      return false;
    }
    final owner = _getOwner(courseId);
    final target = _getSchedule(targetScheduleId);
    if(owner == target){
      return true;
    }
    final sessions = owner._sessions
        .where((session) => session.courseId == courseId)
        .toList();
    owner._sessions.removeWhere((session) => session.courseId == courseId);
    owner._courseIds.remove(courseId);
    target._courseIds.add(courseId);
    target._sessions.addAll(sessions);
    return true;
  }

  bool deleteSchedule(String scheduleId, {required bool confirmed}){
    final schedule = _getSchedule(scheduleId);
    for(final courseId in schedule._courseIds){
      _getCourse(courseId);
      _getOwner(courseId);
    }
    for(final session in schedule._sessions){
      if(!schedule._courseIds.contains(session.courseId)){
        throw Exception('Timetable contains a session without its Course.');
      }
    }
    if(!confirmed){
      return false;
    }
    final ids = List<String>.from(schedule._courseIds);
    for(final courseId in ids){
      _detachCourseItems(_getCourse(courseId));
    }
    courses.removeWhere((course) => ids.contains(course.id));
    schedule._sessions.clear();
    schedule._courseIds.clear();
    schedules.remove(schedule);
    return true;
  }

  void _detachCourseItems(Course course){
    for(final assignment in assignments){
      if(assignment.courseId == course.id){
        assignment.courseId = null;
        assignment.subjectName = course.name;
      }
    }
    for(final assessment in assessments){
      if(assessment.courseId == course.id){
        assessment.courseId = null;
        assessment.subjectName = course.name;
      }
    }
  }

  ClassSchedule _getSchedule(String scheduleId){
    for(final schedule in schedules){
      if(schedule.id == scheduleId){
        return schedule;
      }
    }
    throw Exception('Timetable not found.');
  }

  Course _getCourse(String courseId){
    for(final course in courses){
      if(course.id == courseId){
        return course;
      }
    }
    throw Exception('Course not found.');
  }

  ClassSchedule _getOwner(String courseId){
    ClassSchedule? owner;
    int membershipCount = 0;
    for(final schedule in schedules){
      for(final id in schedule._courseIds){
        if(id == courseId){
          owner = schedule;
          membershipCount++;
        }
      }
    }
    if(membershipCount != 1 || owner == null){
      throw Exception('Course must belong to exactly one timetable.');
    }
    for(final schedule in schedules){
      for(final session in schedule._sessions){
        if(session.courseId == courseId && schedule != owner){
          throw Exception('Course session is in the wrong timetable.');
        }
      }
    }
    return owner;
  }

  void _validateName(ClassSchedule schedule, String name, {String? excludingId}){
    final comparisonName = name.trim().toLowerCase();
    if(comparisonName.isEmpty){
      throw Exception('Course name must not be blank.');
    }
    for(final course in courses){
      if(schedule._courseIds.contains(course.id) && course.id != excludingId &&
          course.name.trim().toLowerCase() == comparisonName){
        throw Exception('Course name already exists.');
      }
    }
  }
}

