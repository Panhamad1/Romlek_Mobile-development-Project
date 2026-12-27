import 'package:flutter/material.dart';

import '../../../model/study_session.dart';
import '../../widgets/progress_section.dart';

class StudySessionCard extends StatelessWidget {
  final StudySession session;
  final String courseName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const StudySessionCard({
    super.key,
    required this.session,
    required this.courseName,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context){
    return Card(
      child: ListTile(
        title: Text(courseName),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if(session.note.isNotEmpty) Text(session.note),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              children: [
                Text(MaterialLocalizations.of(context).formatShortDate(session.date)),
                Text(studyTime(session.durationMinutes)),
              ],
            ),
          ],
        ),
        onTap: onEdit,
        trailing: PopupMenuButton<String>(
          tooltip: 'Session options',
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
          onSelected: (value){
            if(value == 'edit'){
              onEdit();
            } else {
              onDelete();
            }
          },
        ),
      ),
    );
  }
}
