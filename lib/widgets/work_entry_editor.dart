import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'ui/category_pill.dart';
import 'ui/chip_row.dart';
import 'ui/project_picker.dart';
import 'ui/duration_stepper.dart';

/// All editor entry points use this route so drag dismissal, not just system
/// back and barrier taps, respects the editor's PopScope.
Future<WorkEntry?> showWorkEntryEditorSheet({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
}) => Navigator.of(context).push(
  _WorkEntryEditorRoute(
    builder: builder,
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    ),
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    backgroundColor: backgroundColor,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: AnimationStyle(
      duration: Motion.duration(context, Motion.slow),
      reverseDuration: Motion.duration(context),
    ),
  ),
);

class _WorkEntryEditorRoute extends ModalBottomSheetRoute<WorkEntry> {
  _WorkEntryEditorRoute({
    required super.builder,
    required super.capturedThemes,
    required super.barrierLabel,
    super.backgroundColor,
    required super.isScrollControlled,
    required super.useSafeArea,
    required super.sheetAnimationStyle,
  });

  @override
  bool didPop(WorkEntry? result) {
    if (popDisposition == RoutePopDisposition.doNotPop) {
      // BottomSheet calls Navigator.pop directly after a drag, bypassing
      // maybePop. Restore its animation before asking about unsaved changes.
      controller?.forward();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isCurrent) onPopInvokedWithResult(false, result);
      });
      return false;
    }
    return super.didPop(result);
  }
}

class WorkEntryEditor extends StatefulWidget {
  const WorkEntryEditor({
    required this.projects,
    this.entry,
    this.initialDate,
    this.suggestedProject,
    this.suggestedCategory,
    this.isDuplicate = false,
    super.key,
  });

  final List<String> projects;
  final WorkEntry? entry;
  final DateTime? initialDate;
  final String? suggestedProject;
  final String? suggestedCategory;
  final bool isDuplicate;

  @override
  State<WorkEntryEditor> createState() => _WorkEntryEditorState();
}

class _WorkEntryEditorState extends State<WorkEntryEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _projectController;
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date;
  late String _initialForm;
  bool _showNote = false;
  bool _allowPop = false;
  bool _confirmingDiscard = false;

  String get _formValue => [
    _titleController.text,
    _projectController.text,
    _hoursController.text,
    _minutesController.text,
    _noteController.text,
    _category,
    _date.toIso8601String(),
  ].join('\u0000');

  Future<void> _close() async {
    if (_confirmingDiscard) return;
    if (_formValue != _initialForm) {
      _confirmingDiscard = true;
      final discard = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        builder: (context) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Discard changes?',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const Text('Your unsaved changes will be lost.'),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard changes'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep editing'),
              ),
            ],
          ),
        ),
      );
      _confirmingDiscard = false;
      if (discard != true || !mounted) return;
    }
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  bool get _isEditing => widget.entry != null && !widget.isDuplicate;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _titleController = TextEditingController(text: entry?.title ?? '');
    _projectController = TextEditingController(
      text:
          entry?.project ??
          widget.suggestedProject ??
          (widget.projects.isEmpty ? 'Grove' : widget.projects.first),
    );
    _hoursController = TextEditingController(
      text: '${entry?.duration.inHours ?? 1}',
    );
    _minutesController = TextEditingController(
      text: '${entry?.duration.inMinutes.remainder(60) ?? 0}'.padLeft(2, '0'),
    );
    _noteController = TextEditingController(text: entry?.note ?? '');
    _category = workCategories.contains(entry?.category)
        ? entry!.category
        : widget.suggestedCategory != null &&
              workCategories.contains(widget.suggestedCategory)
        ? widget.suggestedCategory!
        : workCategories.first;
    _date = calendarDate(
      widget.initialDate ??
          (widget.isDuplicate
              ? DateTime.now()
              : (entry?.date ?? DateTime.now())),
    );
    _initialForm = _formValue;
    _showNote = _noteController.text.isNotEmpty;
    for (final controller in [
      _titleController,
      _projectController,
      _hoursController,
      _minutesController,
      _noteController,
    ]) {
      controller.addListener(_onFormChanged);
    }
  }

  void _onFormChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController.dispose();
    _projectController.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(DateTime(2020)) ? _date : DateTime(2020),
      lastDate: _date.isAfter(DateTime.now()) ? _date : DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: Theme.of(context).appForest),
        ),
        child: child!,
      ),
    );
    if (!mounted || selected == null) return;
    HapticFeedback.selectionClick();
    setState(() => _date = selected);
  }

  Widget _dateChip(ThemeData theme) {
    return InkWell(
      onTap: _selectDate,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.appLine),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 15,
              color: theme.appForest,
            ),
            const SizedBox(width: 6),
            Text(_formatDate(_date), style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );
  }

  void _submit() {
    if (_allowPop) return;
    if (!_formKey.currentState!.validate()) return;

    HapticFeedback.selectionClick();
    final hours = int.tryParse(_hoursController.text) ?? 0;
    final minutes = int.tryParse(_minutesController.text) ?? 0;
    final calculatedDuration = Duration(hours: hours, minutes: minutes);

    setState(() => _allowPop = true);
    final result =
        (_isEditing
                ? widget.entry!
                : WorkEntry(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    title: '',
                    project: '',
                    duration: Duration.zero,
                    date: _date,
                    category: _category,
                  ))
            .copyWith(
              title: _titleController.text.trim(),
              project: _projectController.text.trim(),
              duration: calculatedDuration,
              date: _date,
              category: _category,
              note: _noteController.text.trim(),
            );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentMinutes =
        (int.tryParse(_hoursController.text) ?? 0) * 60 +
        (int.tryParse(_minutesController.text) ?? 0);
    return PopScope<WorkEntry>(
      canPop: _allowPop || _formValue == _initialForm,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                (MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom) *
                .92,
          ),
          child: Padding(
            padding: EdgeInsets.only(left: 20, right: 20, top: 6, bottom: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _isEditing ? 'Edit work' : 'Log work',
                                  style: theme.textTheme.headlineSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Close',
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                onPressed: _close,
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _titleController,
                            autofocus: !_isEditing,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: const InputDecoration(
                              hintText: 'e.g. Fixed checkout edge case',
                              isDense: true,
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Add a short description'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          Text('Time spent', style: theme.textTheme.labelLarge),
                          const SizedBox(height: 7),
                          DurationStepper(
                            minutes: currentMinutes,
                            onChanged: (minutes) =>
                                _setDuration(minutes ~/ 60, minutes % 60),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _hoursController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Hours',
                                    isDense: true,
                                  ),
                                  validator: _hoursValidator,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _minutesController,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    labelText: 'Minutes',
                                    isDense: true,
                                  ),
                                  validator: _minutesValidator,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _DurationChip(
                                  label: '15m',
                                  selected: currentMinutes == 15,
                                  onTap: () => _setDuration(0, 15),
                                ),
                                _DurationChip(
                                  label: '30m',
                                  selected: currentMinutes == 30,
                                  onTap: () => _setDuration(0, 30),
                                ),
                                _DurationChip(
                                  label: '45m',
                                  selected: currentMinutes == 45,
                                  onTap: () => _setDuration(0, 45),
                                ),
                                _DurationChip(
                                  label: '1h',
                                  selected: currentMinutes == 60,
                                  onTap: () => _setDuration(1, 0),
                                ),
                                _DurationChip(
                                  label: '1h 30m',
                                  selected: currentMinutes == 90,
                                  onTap: () => _setDuration(1, 30),
                                ),
                                _DurationChip(
                                  label: '2h',
                                  selected: currentMinutes == 120,
                                  onTap: () => _setDuration(2, 0),
                                ),
                                _DurationChip(
                                  label: '3h',
                                  selected: currentMinutes == 180,
                                  onTap: () => _setDuration(3, 0),
                                ),
                                _DurationChip(
                                  label: '4h',
                                  selected: currentMinutes == 240,
                                  onTap: () => _setDuration(4, 0),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('Category', style: theme.textTheme.labelLarge),
                          ChipRow(
                            selectedIndex: workCategories.indexOf(_category),
                            children: [
                              for (final category in workCategories)
                                CategoryPill(
                                  category: category,
                                  selected: category == _category,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _category = category);
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text('Project', style: theme.textTheme.labelLarge),
                          ProjectPicker(
                            projects: widget.projects,
                            controller: _projectController,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _dateChip(theme),
                              TextButton(
                                onPressed: () => setState(
                                  () => _date = calendarDate(DateTime.now()),
                                ),
                                child: const Text('Today'),
                              ),
                              TextButton(
                                onPressed: () {
                                  final now = DateTime.now();
                                  setState(
                                    () => _date = DateTime(
                                      now.year,
                                      now.month,
                                      now.day - 1,
                                    ),
                                  );
                                },
                                child: const Text('Yesterday'),
                              ),
                            ],
                          ),
                          if (!_showNote)
                            TextButton.icon(
                              onPressed: () => setState(() => _showNote = true),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add a note'),
                            ),
                          if (_showNote)
                            Text(
                              'Note (optional)',
                              style: theme.textTheme.labelLarge,
                            ),
                          const SizedBox(height: 7),
                          if (_showNote)
                            TextFormField(
                              controller: _noteController,
                              maxLines: 2,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: const InputDecoration(
                                hintText: 'A detail worth remembering',
                                isDense: true,
                              ),
                            ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.appAccentFill,
                    foregroundColor: theme.appOnAccentFill,
                    minimumSize: const Size.fromHeight(54),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(_isEditing ? 'Save changes' : 'Save entry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? _hoursValidator(String? value) {
    final hours = int.tryParse(value ?? '');
    if (hours == null || hours < 0) return 'Use a whole number';
    final minutes = int.tryParse(_minutesController.text) ?? 0;
    if (hours == 0 && minutes <= 0) {
      return 'Add some time';
    }
    return null;
  }

  void _setDuration(int hours, int minutes) {
    setState(() {
      _hoursController.text = '$hours';
      _minutesController.text = '$minutes'.padLeft(2, '0');
    });
  }

  String? _minutesValidator(String? value) {
    final minutes = int.tryParse(value ?? '');
    if (minutes == null || minutes < 0) return '0 or more';
    final hours = int.tryParse(_hoursController.text) ?? 0;
    if (hours == 0 && minutes <= 0) {
      return 'Add some time';
    }
    return null;
  }

  String _formatDate(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';
}

class _DurationChip extends StatelessWidget {
  const _DurationChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: AnimatedScale(
        scale: selected ? 1.05 : 1,
        duration: Motion.duration(context, Motion.fast),
        curve: Curves.easeOutBack,
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) {
            HapticFeedback.selectionClick();
            onTap();
          },
          showCheckmark: false,
          selectedColor: theme.appAccentFill,
          backgroundColor: theme.appSurface,
          side: BorderSide(color: theme.appLine),
          labelStyle: TextStyle(
            color: selected ? theme.appOnAccentFill : theme.appInk,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
          labelPadding: const EdgeInsets.symmetric(horizontal: 4),
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}
