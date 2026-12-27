import 'package:flutter/material.dart';

import '../../widgets/progress_section.dart';

class StudyComparison extends StatelessWidget {
  final String label;
  final int minutes;
  final int previous;
  final String period;

  const StudyComparison({
    super.key,
    required this.label,
    required this.minutes,
    required this.previous,
    required this.period,
  });

  @override
  Widget build(BuildContext context){
    final difference = minutes - previous;
    String change = 'No change';

    if(difference > 0){
      change = '${studyTime(difference)} more';
    } else if(difference < 0){
      change = '${studyTime(-difference)} less';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 6),
        Text(studyTime(minutes), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(change),
        Text(period),
      ],
    );
  }
}
