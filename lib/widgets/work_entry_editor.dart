import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../screens/workspace_controller.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import 'ui/category_pill.dart';
import 'ui/chip_row.dart';
import 'ui/project_picker.dart';
import 'ui/duration_stepper.dart';
import 'ui/discard_review_sheet.dart';
import 'ui/form_choice_chip.dart';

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

/// Opens the same durable timer review from Today, Focus, or notifications.
Future<void> showLiveTimerLogReview(
  BuildContext context,
  WorkspaceController workspace,
) => workspace.logTimer((entry) {
  HapticFeedback.selectionClick();
  final focusElapsed = workspace.timerElapsed;
  return showWorkEntryEditorSheet(
    context: context,
    builder: (_) => WorkEntryEditor(
      projects: workspace.projects,
      entry: entry,
      isDuplicate: true,
      focusElapsed: focusElapsed,
    ),
  );
});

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
    this.focusElapsed,
    super.key,
  });

  final List<String> projects;
  final WorkEntry? entry;
  final DateTime? initialDate;
  final String? suggestedProject;
  final String? suggestedCategory;
  final bool isDuplicate;

  /// The elapsed time captured for a Focus draft, before form edits.
  final Duration? focusElapsed;

  @override
  State<WorkEntryEditor> createState() => _WorkEntryEditorState();
}

class _WorkEntryEditorState extends State<WorkEntryEditor> {
  final _formKey = GlobalKey<FormState>();
  final _titleField = GlobalKey<FormFieldState<String>>();
  final _hoursField = GlobalKey<FormFieldState<String>>();
  final _minutesField = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _titleController;
  late final TextEditingController _projectController;
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date;
  late String _initialForm;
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
      final discard = await showDiscardReviewSheet(
        context,
        title: 'Discard changes?',
        explanation: 'Your unsaved changes will be lost.',
        keepLabel: 'Keep editing',
        discardLabel: 'Discard changes',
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

  Widget _dateTile(ThemeData theme) {
    return Material(
      color: theme.grove.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      child: InkWell(
        onTap: _selectDate,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s3,
            vertical: Space.s2,
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: theme.grove.brand,
              ),
              const SizedBox(width: Space.s2),
              Expanded(
                child: Text(
                  '${shortWeekday(_date.weekday)}, ${shortMonth(_date.month)} '
                  '${_date.day}, ${_date.year}',
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              const SizedBox(width: Space.s2),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: theme.grove.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _focusBanner(ThemeData theme, Duration elapsed, Duration draft) {
    final duration = formatLiveTimer(elapsed);
    final minutes = draft.inMinutes;
    final source = elapsed.inSeconds == draft.inSeconds
        ? 'From Focus · $duration'
        : 'From Focus · $duration rounded to $minutes min';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.grove.brandSoft,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.s3),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, size: 17, color: theme.grove.brand),
            const SizedBox(width: Space.s2),
            Expanded(
              child: Text(
                source,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.grove.brand,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _submit() {
    if (_allowPop) return;
    if (!_formKey.currentState!.validate()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _allowPop) return;
        for (final field in [_titleField, _hoursField, _minutesField]) {
          final fieldContext = field.currentContext;
          if (fieldContext != null && field.currentState?.hasError == true) {
            Scrollable.ensureVisible(
              fieldContext,
              alignment: 0.15,
              duration: Motion.duration(context),
            );
            break;
          }
        }
      });
      return;
    }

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
    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    _isEditing ? 'Edit work' : 'Log work',
                    style: AppText.title1.copyWith(color: theme.grove.ink),
                  ),
                ),
              ),
              const SizedBox(width: Space.s2),
              IconButton.outlined(
                tooltip: 'Close',
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: theme.grove.ink,
                  side: BorderSide(color: theme.grove.hairline),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                ),
                onPressed: _close,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: Space.s2),
          if (widget.focusElapsed != null && widget.entry != null) ...[
            _focusBanner(theme, widget.focusElapsed!, widget.entry!.duration),
            const SizedBox(height: Space.s3),
          ],
          Text('Title', style: theme.textTheme.labelLarge),
          const SizedBox(height: Space.s1),
          TextFormField(
            key: _titleField,
            controller: _titleController,
            autofocus: !_isEditing,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: const InputDecoration(
              hintText: 'e.g. Fixed checkout edge case',
              isDense: true,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Add a short description'
                : null,
          ),
          const SizedBox(height: 12),
          Text('Time spent', style: theme.textTheme.labelLarge),
          const SizedBox(height: 7),
          DurationStepper(
            minutes: currentMinutes,
            onChanged: (minutes) => _setDuration(minutes ~/ 60, minutes % 60),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: _hoursField,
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
                  key: _minutesField,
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
          Text('Date', style: theme.textTheme.labelLarge),
          const SizedBox(height: Space.s1),
          _dateTile(theme),
          Wrap(
            spacing: Space.s2,
            children: [
              TextButton(
                onPressed: () =>
                    setState(() => _date = calendarDate(DateTime.now())),
                child: const Text('Today'),
              ),
              TextButton(
                onPressed: () {
                  final now = DateTime.now();
                  setState(
                    () => _date = DateTime(now.year, now.month, now.day - 1),
                  );
                },
                child: const Text('Yesterday'),
              ),
            ],
          ),
          Text('Notes (optional)', style: theme.textTheme.labelLarge),
          const SizedBox(height: Space.s1),
          TextFormField(
            controller: _noteController,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Add details about this work',
              isDense: true,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
    final save = FilledButton(
      onPressed: _submit,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.check_rounded, size: 18),
          const SizedBox(width: Space.s2),
          Flexible(
            child: Text(
              _isEditing ? 'Save changes' : 'Save entry',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
    return PopScope<WorkEntry>(
      canPop: _allowPop || _formValue == _initialForm,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _EntryEditorViewport(form: form, save: save),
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
}

class _EntryEditorViewport extends StatelessWidget {
  const _EntryEditorViewport({required this.form, required this.save});

  final Widget form;
  final Widget save;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    final visibleHeight = math.max(
      0.0,
      MediaQuery.sizeOf(context).height - inset,
    );
    final saveHeight = math.max(
      54.0,
      MediaQuery.textScalerOf(context).scale(AppText.label.fontSize!) +
          Space.s6,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: visibleHeight * .92),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Keep Save fixed when there is room to edit. When the keyboard
              // leaves a sliver, scroll the whole editor instead of hiding fields.
              final stickyThreshold = saveHeight + 3 * kMinInteractiveDimension;
              final scrollSave = constraints.maxHeight < stickyThreshold;
              // Decoration must not displace the usable Save action on the
              // borderline supported IME height.
              final footer =
                  !scrollSave &&
                      constraints.maxHeight >= stickyThreshold + Space.s3
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(
                          height: Space.s3,
                          color: Theme.of(context).grove.hairline,
                        ),
                        save,
                      ],
                    )
                  : save;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [form, if (scrollSave) footer],
                      ),
                    ),
                  ),
                  if (!scrollSave) footer,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: Space.s2),
    child: GroveFormChoiceChip(
      label: label,
      selected: selected,
      onSelected: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      showCheckmark: false,
    ),
  );
}
