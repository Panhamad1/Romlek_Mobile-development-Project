import 'dart:async';

import 'package:flutter/material.dart';

import '../../../model/course.dart';
import '../../../model/task.dart';
import '../../../service/course_service.dart';
import '../../../service/task_service.dart';
import '../../widgets/task_card.dart';
import '../course/course_screen.dart';
import '../task_detail/task_detail_screen.dart';
import '../task_form/task_form_screen.dart';
import 'course_filter.dart';

enum AppTab { home, courses, study, completed }

class HomeScreen extends StatefulWidget {
  final CourseService courses;
  final TaskService tasks;

  const HomeScreen({super.key, required this.courses, required this.tasks});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppTab tab = AppTab.home;
  Course? filter;
  Timer? timer;

  @override
  void initState(){
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => refresh());
  }

  @override
  void dispose(){
    timer?.cancel();
    super.dispose();
  }

  void refresh(){
    if(mounted){
      setState((){
        if(!widget.courses.courses.contains(filter)){
          filter = null;
        }
      });
    }
  }

  Future<void> add() async {
    final courses = widget.courses.courses;
    if(tab == AppTab.courses || courses.isEmpty){
      await courseDialog(context, widget.courses);
      refresh();
      if(tab == AppTab.courses || courses.isEmpty || !mounted){
        return;
      }
    }
    final saved = await Navigator.push(
      context,
      MaterialPageRoute<Course>(
        builder: (context) =>
            TaskFormScreen(service: widget.tasks, course: filter ?? courses.first),
      ),
    );
    if(saved != null && mounted){
      setState((){
        if(filter != saved){
          filter = null;
        }
      });
    }
  }

  Future<void> open(Task task) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => TaskDetailScreen(service: widget.tasks, task: task),
      ),
    );
    refresh();
  }

  Widget taskList(){
    final courses = widget.courses.courses;
    if(courses.isEmpty && tab == AppTab.home){
      return buildFirstCoursePrompt();
    }
    final pending = widget.tasks.getTasks(completed: false, filter: filter);
    final completed = widget.tasks.getTasks(completed: true, filter: filter);
    final text = Theme.of(context).textTheme;
    final showPending = tab == AppTab.home;
    final tasks = showPending ? pending : completed;
    final headings = showPending
        ? ['Overdue', 'Due today', 'Upcoming']
        : ['On time', 'Completed late'];
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Wrap(
          spacing: 20,
          runSpacing: 6,
          children: [
            Text('${pending.length} pending'),
            Text('${completed.length} completed'),
          ],
        ),
        const SizedBox(height: 12),
        if(courses.isNotEmpty)
          CourseFilter(
            courses: courses,
            selectedCourse: filter,
            onChanged: (course) => setState(() => filter = course),
          ),
        if(tasks.isEmpty)
          Column(
            children: [
              const SizedBox(height: 24),
              Text(showPending ? 'No pending tasks' : 'No completed tasks', style: text.titleMedium),
              Text(showPending ? 'New tasks will appear here.' : 'Finish a task to see it here.'),
            ],
          ),
        for (final heading in headings)
          buildTaskSection(heading, widget.tasks.getTasksByStatus(tasks, heading, now)),
      ],
    );
  }

  Widget buildFirstCoursePrompt(){
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('No pending tasks'),
          const SizedBox(height: 6),
          const Text('Create a course to add your first task.'),
          const SizedBox(height: 20),
          FilledButton(onPressed: add, child: const Text('Create course')),
        ],
      ),
    );
  }

  Widget buildTaskSection(String heading, List<Task> tasks){
    if(tasks.isEmpty){
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 10),
          child: Text(
            heading,
            style: TextStyle(color: statusColor(heading), fontWeight: FontWeight.bold),
          ),
        ),
        for (final task in tasks)
          TaskCard(
            task: task,
            courseName: widget.tasks.courseOf(task).name,
            progress: widget.tasks.getProgress(task),
            onTap: () => open(task),
          ),
      ],
    );
  }

  Widget currentScreen(){
    if(tab == AppTab.courses){
      return CourseScreen(
        service: widget.courses,
        refresh: refresh,
        viewTasks: (course) => setState((){
          filter = course;
          tab = AppTab.home;
        }),
      );
    }
    if(tab == AppTab.study){
      return const Center(child: Text('No study sessions yet.'));
    }
    return taskList();
  }

  void changeTab(int index){
    setState((){
      tab = AppTab.values[index];
    });
  }

  @override
  Widget build(BuildContext context){
    String title = 'Romlek';
    String? label;

    if(tab == AppTab.home){
      if(widget.courses.courses.isNotEmpty){
        label = 'Add task';
      }
    } else if(tab == AppTab.courses){
      title = 'Courses';
      label = 'Add course';
    } else if(tab == AppTab.study){
      title = 'Study tracker';
    } else {
      title = 'Completed';
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 2),
        actions: [
          if(label != null)
            FilledButton.icon(
              onPressed: add,
              icon: const Icon(Icons.add),
              label: Text(label),
            ),
        ],
      ),
      body: currentScreen(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: changeTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            label: 'Courses',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            label: 'Study',
          ),
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            label: 'Completed',
          ),
        ],
      ),
    );
  }
}
