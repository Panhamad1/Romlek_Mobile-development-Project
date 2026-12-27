import 'package:flutter/material.dart';

import 'ui/screens/home/home_screen.dart';
import 'service/course_service.dart';
import 'service/task_service.dart';
import 'service/study_service.dart';

void main(){
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  final courseService = CourseService();

  MyApp({super.key});

  @override
  Widget build(BuildContext context){
    return MaterialApp(
      title: 'Romlek',
      debugShowCheckedModeBanner: false,
      home: HomeScreen(
        courses: courseService,
        tasks: TaskService(courseService.courses),
        study: StudyService(courseService.courses),
      ),
    );
  }
}
