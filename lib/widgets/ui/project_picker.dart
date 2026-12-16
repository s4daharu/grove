import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';
import 'chip_row.dart';
import 'form_choice_chip.dart';

class ProjectPicker extends StatefulWidget {
  const ProjectPicker({
    required this.projects,
    required this.controller,
    this.onChanged,
    this.focusNode,
    super.key,
  });
  final List<String> projects;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  @override
  State<ProjectPicker> createState() => _ProjectPickerState();
}

class _ProjectPickerState extends State<ProjectPicker> {
  bool _creating = false;
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: widget.controller,
        builder: (context, value, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChipRow(
              selectedIndex: widget.projects.indexOf(value.text),
              children: [
                for (final project in widget.projects)
                  GroveFormChoiceChip(
                    label: project,
                    selected: value.text == project,
                    onSelected: () {
                      widget.controller.text = project;
                      widget.onChanged?.call(project);
                      setState(() => _creating = false);
                    },
                  ),
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New'),
                  backgroundColor: Theme.of(context).grove.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: const StadiumBorder(),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onPressed: () {
                    widget.controller.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: widget.controller.text.length,
                    );
                    setState(() => _creating = true);
                  },
                ),
              ],
            ),
            if (_creating || !widget.projects.contains(value.text))
              TextFormField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                autofocus: _creating,
                textCapitalization: TextCapitalization.words,
                onChanged: widget.onChanged,
                decoration: const InputDecoration(hintText: 'Project name'),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Required' : null,
              ),
          ],
        ),
      );
}
