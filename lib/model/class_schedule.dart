import 'class_session.dart';

class ClassSchedule {
  final String id;
  String name;
  String? schoolName;
  DateTime startDate;
  DateTime? endDate;
  final List<String> _courseIds = [];
  final List<ClassSession> _sessions = [];

  List<String> get courseIds => List.unmodifiable(_courseIds);

  List<ClassSession> get sessions {
    final result = <ClassSession>[];
    for (final session in _sessions) {
      result.add(session.copy());
    }
    return List.unmodifiable(result);
  }

  ClassSchedule({
    required this.id,
    required this.name,
    required this.startDate,
    this.schoolName,
    this.endDate,
  });

  bool hasCourseId(String courseId) {
    return _courseIds.contains(courseId);
  }

  void addCourseId(String courseId) {
    _courseIds.add(courseId);
  }

  void removeCourseId(String courseId) {
    _courseIds.remove(courseId);
  }

  void clearCourseIds() {
    _courseIds.clear();
  }

  void addSession(ClassSession session) {
    _sessions.add(session);
  }

  void removeSession(String sessionId) {
    for (int i = _sessions.length - 1; i >= 0; i--) {
      if (_sessions[i].id == sessionId) {
        _sessions.removeAt(i);
      }
    }
  }

  void removeSessionsForCourse(String courseId) {
    for (int i = _sessions.length - 1; i >= 0; i--) {
      if (_sessions[i].courseId == courseId) {
        _sessions.removeAt(i);
      }
    }
  }

  void clearSessions() {
    _sessions.clear();
  }

  ClassSession? findSession(String sessionId) {
    for (final session in _sessions) {
      if (session.id == sessionId) {
        return session;
      }
    }
    return null;
  }

  List<ClassSession> getSessionsForCourse(String courseId) {
    final result = <ClassSession>[];
    for (final session in _sessions) {
      if (session.courseId == courseId) {
        result.add(session);
      }
    }
    return result;
  }
}
