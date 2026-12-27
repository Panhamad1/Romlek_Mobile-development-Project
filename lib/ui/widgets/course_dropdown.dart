import 'package:flutter/material.dart';

import '../../model/course.dart';

class CourseDropdown extends StatelessWidget {
  final List<Course> courses;
  final Course? selectedCourse;
  final void Function(Course?) onChanged;

  const CourseDropdown({
    super.key,
    required this.courses,
    required this.selectedCourse,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context){
    return DropdownButtonFormField<Course>(
      initialValue: selectedCourse,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Course'),
      validator: (course){
        if(course == null || !courses.contains(course)){
          return 'Select an existing course.';
        }
        return null;
      },
      items: [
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
