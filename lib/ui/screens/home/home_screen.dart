import 'package:flutter/material.dart';

import '../../../service/course_service.dart';
import '../course/course_screen.dart';

enum AppTab { home, courses, study, completed }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppTab tab = AppTab.home;

  final courses = CourseService();

  void refresh(){
    if(mounted){
      setState((){});
    }
  }

  Future<void> addCourse() async {
    await courseDialog(context, courses);
    refresh();
  }

  Widget currentScreen(){
    switch(tab){
      case AppTab.home:
        return const Text('No pending tasks');
      case AppTab.courses:
        return CourseScreen(service: courses, refresh: refresh);
      case AppTab.study:
        return const Text('No study sessions yet.');
      case AppTab.completed:
        return const Text('No completed tasks');
    }
  }

  @override
  Widget build(BuildContext context){
    return Scaffold(
      appBar: AppBar(
        actions: [
          if(tab == AppTab.courses)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                onPressed: addCourse,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Add course'),
              ),
            ),
        ],
        title: Text(['Romlek', 'Courses', 'Study tracker', 'Completed'][tab.index]),
      ),
      body: Center(child: currentScreen()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: (index){
          setState((){
            tab = AppTab.values[index];
          });
        },
        destinations: const [
          NavigationDestination(
            selectedIcon: Icon(Icons.home),
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            selectedIcon: Icon(Icons.school),
            icon: Icon(Icons.school_outlined),
            label: 'Courses',
          ),
          NavigationDestination(
            selectedIcon: Icon(Icons.timer),
            icon: Icon(Icons.timer_outlined),
            label: 'Study',
          ),
          NavigationDestination(
            selectedIcon: Icon(Icons.check_circle),
            icon: Icon(Icons.check_circle_outline),
            label: 'Completed',
          ),
        ],
      ),
    );
  }
}
