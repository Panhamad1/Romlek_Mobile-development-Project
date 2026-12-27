import 'package:flutter/material.dart';

class ProgressSection extends StatelessWidget {
  final String label;
  final String amount;
  final double progress;

  const ProgressSection({
    super.key,
    required this.label,
    required this.amount,
    required this.progress,
  });

  @override
  Widget build(BuildContext context){
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              Text(amount),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: progress),
        ],
      ),
    );
  }
}
