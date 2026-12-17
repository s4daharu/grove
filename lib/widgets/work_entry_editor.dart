import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../screens/workspace_controller.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import 'ui/category_pill.dart';
import 'ui/project_picker.dart';
import 'ui/duration_stepper.dart';
import 'ui/discard_review_sheet.dart';
import 'ui/form_choice_chip.dart';
import 'work_entry_tile.dart' show formatDuration;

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
  final _projectField = GlobalKey<FormFieldState<String>>();
  final _hoursFocus = FocusNode();
  final _hoursField = GlobalKey<FormFieldState<String>>();
  final _minutesField = GlobalKey<FormFieldState<String>>();
  final _secondsField = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _titleController;
  late final TextEditingController _projectController;
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;
  // Imported entries can carry seconds; editing the title must not round them.
  late final TextEditingController? _secondsController;
  late bool _editingTime;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date;
  late String _initialForm;
  bool _allowPop = false;
  bool _confirmingDiscard = false;
  bool _newProject = false;

  String get _formValue => [
    _titleController.text,
    _projectController.text,
    _hoursController.text,
    _minutesController.text,
    _secondsController?.text,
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
    _newProject = _projectController.text.trim().isEmpty;
    _hoursController = TextEditingController(
      text: '${entry?.duration.inHours ?? 1}',
    );
    _minutesController = TextEditingController(
      text: '${entry?.duration.inMinutes.remainder(60) ?? 0}'.padLeft(2, '0'),
    );
    final seconds = entry?.duration.inSeconds.remainder(60) ?? 0;
    _secondsController = seconds == 0
        ? null
        : TextEditingController(text: '$seconds');
    _editingTime = _totalSeconds <= 0;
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
      ?_secondsController,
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
    _hoursFocus.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    _secondsController?.dispose();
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
      color: theme.grove.canvas,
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

  void _revealFirstError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _allowPop) return;
      for (final field in [
        _titleField,
        _hoursField,
        _minutesField,
        _secondsField,
        _projectField,
      ]) {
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
  }

  void _submit() {
    if (_allowPop) return;
    if (!_formKey.currentState!.validate()) {
      _revealFirstError();
      return;
    }

    HapticFeedback.selectionClick();
    final calculatedDuration = Duration(seconds: _totalSeconds);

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
    final compact =
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(14) <= 16;
    final fieldLabel = AppText.label.copyWith(
      color: theme.grove.inkMuted,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    );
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
                    style:
                        (compact
                                ? AppText.ledgerHeading
                                : AppText.ledgerSection)
                            .copyWith(color: theme.grove.ink),
                  ),
                ),
              ),
              const SizedBox(width: Space.s2),
              IconButton(
                tooltip: 'Close',
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: theme.grove.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                ),
                onPressed: _close,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          Divider(
            height: compact ? Space.s6 : Space.s3,
            color: theme.grove.hairline,
          ),
          if (widget.focusElapsed != null && widget.entry != null) ...[
            _focusBanner(theme, widget.focusElapsed!, widget.entry!.duration),
            const SizedBox(height: Space.s3),
          ],
          Text('Title', style: fieldLabel),
          const SizedBox(height: Space.s1),
          TextFormField(
            key: _titleField,
            controller: _titleController,
            autofocus: widget.entry == null,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              fillColor: theme.grove.canvas,
              hintText: 'e.g. Fixed checkout edge case',
              isDense: true,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Add a short description'
                : null,
          ),
          const SizedBox(height: 12),
          Text('Time spent', style: fieldLabel),
          const SizedBox(height: 7),
          if (_editingTime)
            _customDuration(compact)
          else
            _durationPicker(compact),
          Divider(height: Space.s7, color: theme.grove.hairline),
          if (compact)
            _pairedChoices(fieldLabel)
          else ...[
            Text('Category', style: fieldLabel),
            Wrap(
              spacing: Space.s2,
              children: [
                for (final category in workCategories)
                  CategoryPill(
                    category: category,
                    selected: category == _category,
                    onTap: () => _selectCategory(category),
                  ),
              ],
            ),
            const SizedBox(height: Space.s3),
            Text('Project', style: fieldLabel),
            ProjectPicker(
              projects: widget.projects,
              controller: _projectController,
              onChanged: (value) {
                // Carry custom entry mode across orientation / text scaling changes.
                _newProject = !widget.projects.contains(value);
              },
            ),
          ],
          const SizedBox(height: Space.s3),
          Text('Date', style: fieldLabel),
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
          Text('Notes (optional)', style: fieldLabel),
          const SizedBox(height: Space.s1),
          TextFormField(
            controller: _noteController,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              fillColor: theme.grove.canvas,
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

  void _selectCategory(String category) {
    HapticFeedback.selectionClick();
    setState(() => _category = category);
  }

  Widget _pairedChoices(TextStyle label) {
    final theme = Theme.of(context);
    Widget picker(
      String title,
      String value,
      Iterable<String> choices,
      ValueChanged<String> onSelected,
    ) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: label),
          const SizedBox(height: Space.s1),
          PopupMenuButton<String>(
            tooltip: 'Choose ${title.toLowerCase()}',
            position: PopupMenuPosition.under,
            onSelected: onSelected,
            itemBuilder: (_) => [
              for (final option in choices)
                CheckedPopupMenuItem<String>(
                  value: option,
                  checked: option.isNotEmpty && option == value,
                  child: Text(option.isEmpty ? 'Create project…' : option),
                ),
            ],
            child: InputDecorator(
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Space.s3,
                ),
                fillColor: theme.grove.canvas,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value.isEmpty ? 'New project' : value,
                        style: theme.textTheme.bodyLarge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: theme.grove.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final project = _projectController.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            picker(
              'Project',
              _newProject ? '' : project,
              {
                ...widget.projects.where((p) => p.trim().isNotEmpty),
                if (!_newProject && project.trim().isNotEmpty) project,
                '',
              },
              (value) {
                setState(() {
                  _newProject = value.isEmpty;
                  _projectController.text = value;
                });
              },
            ),
            const SizedBox(width: Space.s3),
            picker('Category', _category, workCategories, _selectCategory),
          ],
        ),
        if (_newProject) ...[
          const SizedBox(height: Space.s2),
          TextFormField(
            key: _projectField,
            controller: _projectController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Project name'),
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Required' : null,
          ),
        ],
      ],
    );
  }

  static const _maxSeconds =
      0x7fffffffffffffff ~/ Duration.microsecondsPerSecond;

  int get _totalSeconds =>
      (int.tryParse(_hoursController.text, radix: 10) ?? 0) *
          Duration.secondsPerHour +
      (int.tryParse(_minutesController.text, radix: 10) ?? 0) *
          Duration.secondsPerMinute +
      (int.tryParse(_secondsController?.text ?? '0', radix: 10) ?? 0);

  String? _validateTime(String? value, {required bool checkTotal}) {
    final part = int.tryParse(value ?? '', radix: 10);
    if (part == null || part < 0) return 'Use a whole number';
    // Check before constructing a Duration so large pasted values cannot wrap.
    if (part > _maxSeconds || (checkTotal && _totalSeconds > _maxSeconds)) {
      return 'Time is too long';
    }
    if (checkTotal && _totalSeconds == 0) return 'Add some time';
    return null;
  }

  void _setDuration(Duration duration) {
    _hoursController.text = '${duration.inHours}';
    _minutesController.text = '${duration.inMinutes.remainder(60)}'.padLeft(
      2,
      '0',
    );
    _secondsController?.text = '${duration.inSeconds.remainder(60)}';
    setState(() => _editingTime = false);
  }

  void _finishCustom() {
    for (final field in [_hoursField, _minutesField, _secondsField]) {
      if (field.currentState?.validate() == false) {
        _revealFirstError();
        return;
      }
    }
    FocusScope.of(context).unfocus();
    _setDuration(Duration(seconds: _totalSeconds));
  }

  Widget _customDuration(bool compact) {
    final fields = [
      (key: _hoursField, controller: _hoursController, label: 'Hours'),
      (key: _minutesField, controller: _minutesController, label: 'Minutes'),
      if (_secondsController != null)
        (key: _secondsField, controller: _secondsController, label: 'Seconds'),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final gaps = Space.s3 * (fields.length - 1);
        final width = (constraints.maxWidth - gaps) / fields.length;
        final stack = width < MediaQuery.textScalerOf(context).scale(100);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Wrap(
              spacing: Space.s3,
              runSpacing: Space.s3,
              children: [
                for (final field in fields)
                  SizedBox(
                    width: stack ? constraints.maxWidth : width,
                    child: TextFormField(
                      key: field.key,
                      controller: field.controller,
                      keyboardType: TextInputType.number,
                      textInputAction: field == fields.last
                          ? TextInputAction.done
                          : TextInputAction.next,
                      onFieldSubmitted: field == fields.last
                          ? (_) => _finishCustom()
                          : null,
                      focusNode: field == fields.first ? _hoursFocus : null,
                      selectAllOnFocus: true,
                      decoration: InputDecoration(
                        labelText: field.label,
                        errorMaxLines: 3,
                        isDense: true,
                      ),
                      validator: (value) => _validateTime(
                        value,
                        checkTotal: field.key == _minutesField,
                      ),
                    ),
                  ),
              ],
            ),
            TextButton(onPressed: _finishCustom, child: const Text('Done')),
            if (compact)
              Wrap(
                spacing: Space.s2,
                children: [
                  for (final minutes in const [90, 120, 180, 240])
                    _preset(minutes),
                ],
              ),
          ],
        );
      },
    );
  }

  void _editTime() {
    setState(() => _editingTime = true);
    _hoursFocus.requestFocus();
  }

  void _applyPreset(int minutes) {
    HapticFeedback.selectionClick();
    _setDuration(Duration(minutes: minutes));
  }

  Widget _preset(int minutes) => GroveFormChoiceChip(
    label: formatDuration(Duration(minutes: minutes)),
    selected: _totalSeconds == minutes * Duration.secondsPerMinute,
    showCheckmark: false,
    onSelected: () => _applyPreset(minutes),
  );

  Widget _compactPreset(int? minutes) {
    final g = Theme.of(context).grove;
    final selected =
        minutes != null && _totalSeconds == minutes * Duration.secondsPerMinute;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.xs),
          ),
          backgroundColor: selected ? g.brandSoft : g.canvas,
          foregroundColor: selected ? g.onBrandSoft : g.inkMuted,
          side: BorderSide(color: selected ? g.brand : g.outline),
          textStyle: AppText.label.copyWith(
            fontFamily: AppText.fontFamily,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        onPressed: minutes == null ? _editTime : () => _applyPreset(minutes),
        child: Text(
          minutes == null
              ? 'Custom'
              : formatDuration(Duration(minutes: minutes)),
        ),
      ),
    );
  }

  Widget _durationPicker(bool compact) {
    final duration = Duration(seconds: _totalSeconds);
    final seconds = duration.inSeconds.remainder(60);
    return Column(
      children: [
        DurationStepper(
          minutes: duration.inMinutes,
          seconds: seconds,
          inlineCustom: !compact,
          onCustomize: _editTime,
          onChanged: (minutes) {
            if (minutes * Duration.secondsPerMinute + seconds <= _maxSeconds) {
              _setDuration(Duration(minutes: minutes, seconds: seconds));
            }
          },
        ),
        const SizedBox(height: Space.s1),
        if (compact)
          Row(
            children: [
              for (final minutes in const [15, 30, 45, 60, null]) ...[
                if (minutes != 15) const SizedBox(width: Space.s1),
                Expanded(
                  flex: minutes == null ? 7 : 4,
                  child: _compactPreset(minutes),
                ),
              ],
            ],
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Space.s2,
            children: [
              for (final minutes in const [15, 30, 45, 60, 90, 120, 180, 240])
                _preset(minutes),
            ],
          ),
      ],
    );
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
          padding: EdgeInsets.fromLTRB(
            24,
            6,
            24,
            math.max(16, MediaQuery.paddingOf(context).bottom),
          ),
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
