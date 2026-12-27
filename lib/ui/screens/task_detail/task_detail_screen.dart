import 'package:flutter/material.dart';

import '../../../model/task.dart';
import '../../../model/course.dart';
import '../../../model/sub_task.dart';
import '../../../service/task_service.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/task_card.dart';
import '../../widgets/progress_section.dart';
import '../task_form/task_form_screen.dart';

class TaskDetailScreen extends StatefulWidget {
  final Task task;
  final TaskService service;

  const TaskDetailScreen({super.key, required this.task, required this.service});

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  Task get task => widget.task;
  TaskService get service => widget.service;

  Future<void> editTask() async {
    await Navigator.push(
      context,
      MaterialPageRoute<Course>(
        builder: (context) =>
            TaskFormScreen(service: service, course: service.courseOf(task), task: task),
      ),
    );
    if(mounted){
      setState((){});
    }
  }

  Future<void> editSubTask([SubTask? item]) async {
    String title = 'Add subtask';
    String initialName = '';
    if(item != null){
      title = 'Edit subtask';
      initialName = item.title;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => NameDialog(
        title: title,
        initialName: initialName,
        onSave: (name){
          if(item == null){
            service.addSubTask(task, name);
          } else {
            service.updateSubTask(task, item, name);
          }
        },
      ),
    );
    if(mounted){
      setState((){});
    }
  }

  void toggleSubTask(SubTask item){
    setState((){
      service.toggleSubTask(task, item);
    });
  }

  void deleteSubTask(SubTask item){
    setState((){
      service.deleteSubTask(task, item);
    });
  }

  Future<void> completeTask() async {
    String question = 'Complete this task?';
    for(final item in task.subTasks){
      if(!item.isCompleted){
        question = 'Complete this task and all remaining subtasks?';
        break;
      }
    }
    final confirmed = await confirm(context, question, 'Complete');
    if(confirmed && mounted){
      service.completeTask(task);
      Navigator.pop(context);
    }
  }

  Future<void> remove() async {
    final confirmed = await confirm(context, 'Delete this task and its subtasks?', 'Delete');
    if(confirmed && mounted){
      service.deleteTask(task);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context){
    final text = Theme.of(context).textTheme;
    final status = service.getDeadlineStatus(task, DateTime.now());
    final completedAt = task.completedAt;
    final progress = service.getProgress(task);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Task details'),
        actions: [
          if(!task.isCompleted) TextButton(onPressed: editTask, child: const Text('Edit')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(service.courseOf(task).name),
          const SizedBox(height: 6),
          Text(task.title, style: text.headlineSmall),
          const SizedBox(height: 16),
          Text(
            status,
            style: TextStyle(fontWeight: FontWeight.bold, color: statusColor(status)),
          ),
          const SizedBox(height: 4),
          Text('Due ${deadlineText(context, task.dueDate)}'),
          if(completedAt != null) Text('Finished ${deadlineText(context, completedAt)}'),
          if(task.description.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Description', style: text.titleMedium),
            const SizedBox(height: 6),
            Text(task.description),
          ],
          const Divider(),
          if(task.subTasks.isEmpty) ...[
            Text('Subtasks', style: text.titleMedium),
            const Text('No subtasks'),
          ] else
            ProgressSection(
              label: 'Subtasks',
              amount: '$progress% complete',
              progress: progress / 100,
            ),
          for (final item in task.subTasks)
            Row(
              children: [
                Checkbox(
                  value: item.isCompleted,
                  onChanged: task.isCompleted ? null : (_) => toggleSubTask(item),
                ),
                Expanded(child: Text(item.title)),
                if(!task.isCompleted) ...[
                  IconButton(
                    tooltip: 'Edit subtask',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => editSubTask(item),
                  ),
                  IconButton(
                    tooltip: 'Delete subtask',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => deleteSubTask(item),
                  ),
                ],
              ],
            ),
          if(!task.isCompleted)
            TextButton.icon(
              onPressed: () => editSubTask(),
              icon: const Icon(Icons.add),
              label: const Text('Add subtask'),
            ),
          const SizedBox(height: 24),
          if(!task.isCompleted)
            FilledButton(onPressed: completeTask, child: const Text('Mark complete')),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: remove,
            child: const Text('Delete task'),
          ),
        ],
      ),
    );
  }
}
