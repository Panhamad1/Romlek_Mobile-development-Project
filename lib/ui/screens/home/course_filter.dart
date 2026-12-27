import 'package:flutter/material.dart';

import '../../../model/course.dart';

class CourseFilter extends StatelessWidget {
  final List<Course> courses;
  final Course? selectedCourse;
  final void Function(Course?) onChanged;

  const CourseFilter({
    super.key,
    required this.courses,
    required this.selectedCourse,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context){
    return DropdownButton<Course>(
      isExpanded: true,
      value: selectedCourse,
      hint: const Text('All courses'),
      items: [
        const DropdownMenuItem<Course>(value: null, child: Text('All courses')),
        for (final course in courses)
          DropdownMenuItem(
            value: course,
            child: Text(course.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
