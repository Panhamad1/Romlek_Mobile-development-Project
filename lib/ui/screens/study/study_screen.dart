import 'package:flutter/material.dart';

import '../../../model/course.dart';
import '../../../model/study_session.dart';
import '../../../service/study_service.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/progress_section.dart';
import 'study_comparison.dart';
import 'study_session_card.dart';

class StudyScreen extends StatelessWidget {
  final StudyService service;
  final void Function(StudySession) edit;
  final VoidCallback refresh;

  const StudyScreen({super.key, required this.service, required this.edit, required this.refresh});

  Future<void> remove(BuildContext context, StudySession session) async {
    final confirmed = await confirm(context, 'Delete this study session?', 'Delete');
    if(confirmed){
      service.deleteStudySession(session);
      refresh();
    }
  }

  @override
  Widget build(BuildContext context){
    final now = DateTime.now();
    final weekly = service.getWeeklyStudyMinutes(now);
    final history = service.getHistory();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        buildSummary(now, weekly),
        if(weekly > 0) ...[
          const SizedBox(height: 24),
          Text('Study time this week', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final course in service.courses) courseTime(course, now, weekly),
        ],
        const SizedBox(height: 20),
        Text('Study history', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if(history.isEmpty)
          Text(
            service.courses.isEmpty
                ? 'Create a course to log study time.'
                : 'No study sessions yet.',
          ),
        for (final session in history)
          StudySessionCard(
            session: session,
            courseName: service.courseOf(session).name,
            onEdit: () => edit(session),
            onDelete: () => remove(context, session),
          ),
      ],
    );
  }

  Widget buildSummary(DateTime now, int weekly){
    final today = service.getTodayStudyMinutes(now);
    final yesterday = service.getYesterdayStudyMinutes(now);
    final lastWeek = service.getLastWeekStudyMinutes(now);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StudyComparison(
                label: 'Today',
                minutes: today,
                previous: yesterday,
                period: 'vs yesterday',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StudyComparison(
                label: 'This week',
                minutes: weekly,
                previous: lastWeek,
                period: 'vs last full week',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget courseTime(Course course, DateTime now, int weekly){
    final minutes = service.getCourseStudyMinutes(course, now);
    return ProgressSection(
      label: course.name,
      amount: studyTime(minutes),
      progress: minutes / weekly,
    );
  }
}
