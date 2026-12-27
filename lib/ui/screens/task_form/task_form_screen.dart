import 'package:flutter/material.dart';

import '../../../model/course.dart';
import '../../../model/task.dart';
import '../../../service/task_service.dart';
import '../../widgets/course_dropdown.dart';
import '../../widgets/dialogs.dart';

class TaskFormScreen extends StatefulWidget {
  final TaskService service;
  final Course course;
  final Task? task;

  const TaskFormScreen({super.key, required this.service, required this.course, this.task});

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final formKey = GlobalKey<FormState>();
  final List<String> subTaskTitles = [];
  String title = '';
  String description = '';
  Course? course;
  DateTime? date;
  TimeOfDay? time;
  String? error;

  @override
  void initState(){
    super.initState();
    course = widget.course;
    final task = widget.task;
    if(task != null){
      title = task.title;
      description = task.description;
      date = task.dueDate;
      time = TimeOfDay.fromDateTime(task.dueDate);
    }
  }

  Future<void> chooseDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: date ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if(value != null && mounted){
      setState((){
        date = value;
      });
    }
  }

  Future<void> chooseTime() async {
    final value = await showTimePicker(
      context: context,
      initialTime: time ?? TimeOfDay.now(),
      initialEntryMode: TimePickerEntryMode.inputOnly,
    );
    if(value != null && mounted){
      setState((){
        time = value;
      });
    }
  }

  void editSubTask([int? index]){
    String dialogTitle = 'Add subtask';
    String initialName = '';
    if(index != null){
      dialogTitle = 'Edit subtask';
      initialName = subTaskTitles[index];
    }
    showDialog<void>(
      context: context,
      builder: (context) => NameDialog(
        title: dialogTitle,
        initialName: initialName,
        onSave: (name){
          widget.service.validateSubTask(name);
          setState((){
            if(index == null){
              subTaskTitles.add(name.trim());
            } else {
              subTaskTitles[index] = name.trim();
            }
          });
        },
      ),
    );
  }

  void save(){
    if(!formKey.currentState!.validate()){
      return;
    }
    final selectedCourse = course;
    final day = date;
    final clock = time;
    if(selectedCourse == null || day == null || clock == null){
      setState((){
        error = 'Select a course, due date and time.';
      });
      return;
    }
    final due = DateTime(day.year, day.month, day.day, clock.hour, clock.minute);
    final task = widget.task;
    if(task == null){
      widget.service.addTask(
        selectedCourse,
        title,
        due,
        description: description,
        subTaskTitles: subTaskTitles,
      );
    } else {
      widget.service.updateTask(task, selectedCourse, title, due, description: description);
    }
    Navigator.pop(context, selectedCourse);
  }

  @override
  Widget build(BuildContext context){
    final selectedDate = date;
    final selectedTime = time;
    String dateText = 'Select date';
    String timeText = 'Select time';
    if(selectedDate != null){
      dateText = MaterialLocalizations.of(context).formatFullDate(selectedDate);
    }
    if(selectedTime != null){
      timeText = selectedTime.format(context);
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.task == null ? 'Add task' : 'Edit task')),
      body: Form(
        key: formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                initialValue: title,
                validator: (value){
                  if(value == null || value.trim().isEmpty){
                    return 'Enter a task title.';
                  }
                  return null;
                },
                decoration: const InputDecoration(labelText: 'Task title'),
                onChanged: (value) => title = value,
              ),
              const SizedBox(height: 20),
              CourseDropdown(
                courses: widget.service.courses,
                selectedCourse: course,
                onChanged: (value) => course = value,
              ),
              const SizedBox(height: 20),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Due date'),
                      subtitle: Text(dateText),
                      trailing: const Icon(Icons.calendar_today_outlined),
                      onTap: chooseDate,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Due time'),
                      subtitle: Text(timeText),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: chooseTime,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                initialValue: description,
                decoration: const InputDecoration(labelText: 'Description (optional)'),
                maxLines: 3,
                onChanged: (value) => description = value,
              ),
              const SizedBox(height: 16),
              if(widget.task == null) ...[
                Text('Subtasks (optional)', style: Theme.of(context).textTheme.titleMedium),
                for (int i = 0; i < subTaskTitles.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(subTaskTitles[i]),
                    onTap: () => editSubTask(i),
                    trailing: IconButton(
                      tooltip: 'Remove subtask',
                      icon: const Icon(Icons.close),
                      onPressed: (){
                        setState((){
                          subTaskTitles.removeAt(i);
                        });
                      },
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => editSubTask(),
                  icon: const Icon(Icons.add),
                  label: const Text('Add subtask'),
                ),
              ],
              if(error != null)
                Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 12),
              FilledButton(onPressed: save, child: const Text('Save task')),
            ],
          ),
        ),
      ),
    );
  }
}
