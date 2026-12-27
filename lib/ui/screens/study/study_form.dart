import 'package:flutter/material.dart';

import '../../../model/course.dart';
import '../../../model/study_session.dart';
import '../../../service/study_service.dart';
import '../../widgets/course_dropdown.dart';

class StudyForm extends StatefulWidget {
  final StudyService service;
  final Course course;
  final StudySession? session;

  const StudyForm({super.key, required this.service, required this.course, this.session});

  @override
  State<StudyForm> createState() => _StudyFormState();
}

class _StudyFormState extends State<StudyForm> {
  final formKey = GlobalKey<FormState>();
  String duration = '';
  String notes = '';
  Course? course;
  DateTime date = DateTime.now();

  @override
  void initState(){
    super.initState();
    course = widget.course;
    final session = widget.session;
    if(session != null){
      date = session.date;
      duration = session.durationMinutes.toString();
      notes = session.note;
    }
  }

  Future<void> chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if(selected != null && mounted){
      setState((){
        date = selected;
      });
    }
  }

  void save(){
    final selectedCourse = course;
    if(!formKey.currentState!.validate() || selectedCourse == null){
      return;
    }
    final minutes = int.parse(duration, radix: 10);
    final session = widget.session;
    if(session == null){
      widget.service.addStudySession(selectedCourse, date, minutes, note: notes);
    } else {
      widget.service.updateStudySession(session, selectedCourse, date, minutes, note: notes);
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context){
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.session == null ? 'Log study' : 'Edit study session',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 20),
            CourseDropdown(
              courses: widget.service.courses,
              selectedCourse: course,
              onChanged: (value) => course = value,
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Study date'),
              subtitle: Text(MaterialLocalizations.of(context).formatFullDate(date)),
              onTap: chooseDate,
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: duration,
              onChanged: (value) => duration = value,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Duration (minutes)'),
              validator: (value){
                final minutes = int.tryParse(value ?? '', radix: 10);
                if(minutes == null || minutes < 1 || minutes > 1440){
                  return 'Enter a whole number from 1 to 1440.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: notes,
              onChanged: (value) => notes = value,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                const SizedBox(width: 12),
                FilledButton(onPressed: save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
