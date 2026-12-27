import 'package:flutter/material.dart';

import '../../model/task.dart';
import 'progress_section.dart';

Color statusColor(String status){
  switch (status){
    case 'Overdue':
      return Colors.red.shade800;
    case 'Due today':
      return Colors.orange.shade900;
    default:
      return Colors.blue.shade800;
  }
}

String deadlineText(BuildContext context, DateTime date){
  final day = MaterialLocalizations.of(context).formatMediumDate(date);
  final time = TimeOfDay.fromDateTime(date).format(context);
  return '$day, ${date.year} at $time';
}

class TaskCard extends StatelessWidget {
  final Task task;
  final String courseName;
  final int progress;

  const TaskCard({
    super.key,
    required this.task,
    required this.courseName,
    required this.progress,
  });

  @override
  Widget build(BuildContext context){
    return Card(
      child: ListTile(
        title: Text(task.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(courseName),
            Text('Due ${deadlineText(context, task.dueDate)}'),
            if(task.subTasks.isNotEmpty)
              ProgressSection(label: 'Subtasks', amount: '$progress%', progress: progress / 100),
          ],
        ),
      ),
    );
  }
}
