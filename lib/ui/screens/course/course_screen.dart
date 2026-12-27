import 'package:flutter/material.dart';

import '../../../model/course.dart';
import '../../../service/course_service.dart';
import '../../widgets/dialogs.dart';
import 'course_card.dart';
import '../../../service/study_service.dart';

Future<void> courseDialog(BuildContext context, CourseService service, {Course? course}){
  String title = 'Create course';
  String initialName = '';
  if(course != null){
    title = 'Edit course';
    initialName = course.name;
  }
  return showDialog<void>(
    context: context,
    builder: (context) => NameDialog(
      title: title,
      initialName: initialName,
      onSave: (name){
        if(course == null){
          service.addCourse(name);
        } else {
          service.updateCourse(course, name);
        }
      },
    ),
  );
}

class CourseScreen extends StatelessWidget {
  final CourseService service;
  final VoidCallback refresh;

  final StudyService study;
  final void Function(Course) viewTasks;
  final void Function(Course) logStudy;

  const CourseScreen({
    super.key,
    required this.service,
    required this.refresh,
    required this.study,
    required this.viewTasks,
    required this.logStudy,
  });

  Future<void> remove(BuildContext context, Course course) async {
    final confirmed = await confirm(context, 'Delete ${course.name}?', 'Delete');
    if(!confirmed){
      return;
    }
    try {
      service.deleteCourse(course);
      refresh();
    } on Exception catch (e){
      if(context.mounted){
        final message = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  @override
  Widget build(BuildContext context){
    if(service.courses.isEmpty){
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Create a course to start adding tasks.', textAlign: TextAlign.center),
        ),
      );
    }
    final now = DateTime.now();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      itemCount: service.courses.length,
      itemBuilder: (context, index){
        final course = service.courses[index];
        return CourseCard(
          course: course,
          completed: service.getCompletedCount(course),
          progress: service.getCourseProgress(course),
          overdue: service.getOverdueCount(course, now),
          minutes: study.getCourseStudyMinutes(course, now),
          edit: () async {
            await courseDialog(context, service, course: course);
            refresh();
          },
          remove: () => remove(context, course),
          viewTasks: () => viewTasks(course),
          logStudy: () => logStudy(course),
        );
      },
    );
  }
}
