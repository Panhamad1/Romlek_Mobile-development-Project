import 'package:flutter/material.dart';

import '../../../model/course.dart';
import '../../widgets/progress_section.dart';

class CourseCard extends StatelessWidget {
  final Course course;
  final int completed;
  final int progress;
  final int overdue;
  final int minutes;
  final VoidCallback edit;
  final VoidCallback remove;
  final VoidCallback viewTasks;
  final VoidCallback logStudy;

  const CourseCard({
    super.key,
    required this.course,
    required this.completed,
    required this.progress,
    required this.overdue,
    required this.minutes,
    required this.edit,
    required this.remove,
    required this.viewTasks,
    required this.logStudy,
  });

  @override
  Widget build(BuildContext context){
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(course.name, style: Theme.of(context).textTheme.titleMedium)),
                PopupMenuButton<String>(
                  tooltip: 'Course options',
                  onSelected: (action){
                    if(action == 'edit'){
                      edit();
                    } else {
                      remove();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit course')),
                    PopupMenuItem(value: 'delete', child: Text('Delete course')),
                  ],
                ),
              ],
            ),
            if(course.tasks.isEmpty)
              const Text('No tasks yet')
            else ...[
              ProgressSection(
                label: '$completed of ${course.tasks.length} completed',
                amount: '$progress%',
                progress: progress / 100,
              ),
              Wrap(
                spacing: 16,
                children: [
                  Text('${course.tasks.length - completed} pending'),
                  Text(
                    '$overdue overdue',
                    style: TextStyle(
                      color: overdue > 0 ? Theme.of(context).colorScheme.error : null,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            Text('Study this week: ${studyTime(minutes)}'),
            const Divider(),
            Wrap(
              spacing: 10,
              children: [
                TextButton(onPressed: viewTasks, child: const Text('View tasks')),
                TextButton(onPressed: logStudy, child: const Text('Log study')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
