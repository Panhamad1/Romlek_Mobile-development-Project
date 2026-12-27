import 'package:flutter/material.dart';

enum AppTab { home, courses, study, completed }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppTab tab = AppTab.home;

  Widget currentScreen(){
    switch(tab){
      case AppTab.home:
        return const Text('No pending tasks');
      case AppTab.courses:
        return const Text('No courses yet');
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
