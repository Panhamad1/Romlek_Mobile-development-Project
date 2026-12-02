import '../model/assessment.dart';
import '../model/assignment.dart';
import '../model/class_schedule.dart';
import '../model/course.dart';
import 'timetable_service.dart';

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
  }) {
    final schedule = _getSchedule(scheduleId);
    if (id.trim().isEmpty) {
      throw Exception('Course ID must not be blank.');
    }
    for (final course in courses) {
      if (course.id == id) {
        throw Exception('Course ID already exists.');
      }
    }
    for (final timetable in schedules) {
      if (timetable.hasCourseId(id)) {
        throw Exception('Course ID already belongs to a timetable.');
      }
    }
    _validateName(schedule, name);

    final course = Course(id: id, name: name);
    courses.add(course);
    schedule.addCourseId(course.id);
    return course;
  }

  void renameCourse(String courseId, String newName) {
    final course = _getCourse(courseId);
    final owner = _getOwner(courseId);
    _validateName(owner, newName, excludingId: courseId);
    course.rename(newName);
  }

  List<Course> getCoursesForSchedule(String scheduleId) {
    final schedule = _getSchedule(scheduleId);
    final result = <Course>[];
    for (final courseId in schedule.courseIds) {
      final course = _getCourse(courseId);
      _getOwner(courseId);
      result.add(course);
    }
    return result;
  }

  bool deleteCourse(String courseId, {required bool confirmed}) {
    final course = _getCourse(courseId);
    final owner = _getOwner(courseId);
    if (!confirmed) {
      return false;
    }

    owner.removeSessionsForCourse(courseId);
    _detachCourseItems(course);
    owner.removeCourseId(courseId);
    courses.remove(course);
    return true;
  }

  List<String> previewMoveCourse(
    String courseId,
    String targetScheduleId, {
    required DateTime from,
    required DateTime to,
  }) {
    final course = _getCourse(courseId);
    _getOwner(courseId);
    final target = _getSchedule(targetScheduleId);
    _validateName(target, course.name, excludingId: courseId);
    final timetableService = TimetableService(
      schedules: schedules,
      courses: courses,
    );
    return timetableService.previewCourseMove(
      courseId,
      targetScheduleId,
      from,
      to,
    );
  }

  bool moveCourse(
    String courseId,
    String targetScheduleId, {
    required DateTime from,
    required DateTime to,
    bool confirmed = true,
    bool saveAnyway = false,
  }) {
    final warnings = previewMoveCourse(
      courseId,
      targetScheduleId,
      from: from,
      to: to,
    );
    if (!confirmed || (warnings.isNotEmpty && !saveAnyway)) {
      return false;
    }
    final owner = _getOwner(courseId);
    final target = _getSchedule(targetScheduleId);
    if (owner == target) {
      return true;
    }

    final sessions = owner.getSessionsForCourse(courseId);
    owner.removeSessionsForCourse(courseId);
    owner.removeCourseId(courseId);
    target.addCourseId(courseId);
    for (final session in sessions) {
      target.addSession(session);
    }
    return true;
  }

  bool deleteSchedule(String scheduleId, {required bool confirmed}) {
    final schedule = _getSchedule(scheduleId);
    for (final courseId in schedule.courseIds) {
      _getCourse(courseId);
      _getOwner(courseId);
    }
    for (final session in schedule.sessions) {
      if (!schedule.hasCourseId(session.courseId)) {
        throw Exception('Timetable contains a session without its Course.');
      }
    }
    if (!confirmed) {
      return false;
    }

    final ids = List<String>.from(schedule.courseIds);
    for (final courseId in ids) {
      _detachCourseItems(_getCourse(courseId));
    }
    for (final courseId in ids) {
      final course = _getCourse(courseId);
      courses.remove(course);
    }
    schedule.clearSessions();
    schedule.clearCourseIds();
    schedules.remove(schedule);
    return true;
  }

  void _detachCourseItems(Course course) {
    for (final assignment in assignments) {
      if (assignment.courseId == course.id) {
        assignment.courseId = null;
        assignment.subjectName = course.name;
      }
    }
    for (final assessment in assessments) {
      if (assessment.courseId == course.id) {
        assessment.courseId = null;
        assessment.subjectName = course.name;
      }
    }
  }

  ClassSchedule _getSchedule(String scheduleId) {
    for (final schedule in schedules) {
      if (schedule.id == scheduleId) {
        return schedule;
      }
    }
    throw Exception('Timetable not found.');
  }

  Course _getCourse(String courseId) {
    for (final course in courses) {
      if (course.id == courseId) {
        return course;
      }
    }
    throw Exception('Course not found.');
  }

  ClassSchedule _getOwner(String courseId) {
    ClassSchedule? owner;
    int membershipCount = 0;
    for (final schedule in schedules) {
      if (schedule.hasCourseId(courseId)) {
        owner = schedule;
        membershipCount++;
      }
    }
    if (membershipCount != 1 || owner == null) {
      throw Exception('Course must belong to exactly one timetable.');
    }
    for (final schedule in schedules) {
      for (final session in schedule.sessions) {
        if (session.courseId == courseId && schedule != owner) {
          throw Exception('Course session is in the wrong timetable.');
        }
      }
    }
    return owner;
  }

  void _validateName(
    ClassSchedule schedule,
    String name, {
    String? excludingId,
  }) {
    final comparisonName = name.trim().toLowerCase();
    if (comparisonName.isEmpty) {
      throw Exception('Course name must not be blank.');
    }
    for (final course in courses) {
      if (schedule.hasCourseId(course.id) &&
          course.id != excludingId &&
          course.name.trim().toLowerCase() == comparisonName) {
        throw Exception('Course name already exists.');
      }
    }
  }
}
