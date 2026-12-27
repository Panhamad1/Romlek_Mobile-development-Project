import 'package:flutter/material.dart';

import '../../../model/course.dart';

class CourseCard extends StatelessWidget {
  final Course course;
  final VoidCallback edit;
  final VoidCallback remove;

  const CourseCard({
    super.key,
    required this.course,
    required this.edit,
    required this.remove,
  });

  @override
  Widget build(BuildContext context){
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
            if(course.tasks.isEmpty) const Text('No tasks yet'),
          ],
        ),
      ),
    );
  }
}
