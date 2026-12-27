import 'package:flutter/material.dart';

Future<bool> confirm(BuildContext context, String question, String action) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(question),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          style: action == 'Delete'
              ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error)
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return answer == true;
}

class NameDialog extends StatefulWidget {
  final String title;
  final String initialName;
  final void Function(String) onSave;

  const NameDialog({super.key, required this.title, required this.onSave, this.initialName = ''});

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  String? error;
  String name = '';

  @override
  void initState(){
    super.initState();
    name = widget.initialName;
  }

  void save(){
    try {
      widget.onSave(name);
      Navigator.pop(context);
    } on Exception catch (e){
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  @override
  Widget build(BuildContext context){
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      content: TextFormField(
        autofocus: true,
        initialValue: widget.initialName,
        decoration: InputDecoration(labelText: 'Name', errorText: error),
        onChanged: (value) => name = value,
        onFieldSubmitted: (_) => save(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: save, child: const Text('Save')),
      ],
    );
  }
}
