import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../screens/workspace_controller.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import 'ui/discard_review_sheet.dart';
import 'work_entry_tile.dart' show formatDuration, formatEntryDuration;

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

/// Where a new entry goes, as in "Log 45m to yesterday".
String logTargetLabel(DateTime date, {DateTime? now}) {
  final today = calendarDate(now ?? DateTime.now());
  final relative = shortDayLabel(date, now: today);
  final isRelative = relative == 'Today' || relative == 'Yesterday';
  if (isRelative) return 'to ${relative.toLowerCase()}';
  return date.year == today.year
      ? 'to $relative'
      : 'to $relative, ${date.year}';
}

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
    this.recentWork = const [],
    this.onLogAgain,
    this.now,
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

  /// Work to offer for logging again. Choosing one closes the sheet without a
  /// result and passes the entry, dated to the chosen day, to [onLogAgain].
  final List<WorkEntry> recentWork;
  final ValueChanged<WorkEntry>? onLogAgain;
  final DateTime? now;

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
  TextEditingController? _secondsController;
  late bool _editingTime;
  late final TextEditingController _noteController;
  late String _category;
  late DateTime _date;
  late String _initialForm;
  late String _initialDraft;
  bool _allowPop = false;
  bool _confirmingDiscard = false;
  bool _newProject = false;
  late bool _showNote;
  final _noteFocus = FocusNode();

  DateTime get _today => calendarDate(widget.now ?? DateTime.now());

  /// Everything a new entry would lose. The day also applies to recent work.
  String get _draftValue => [
    _titleController.text,
    _projectController.text,
    _hoursController.text,
    _minutesController.text,
    _secondsController?.text,
    _noteController.text,
    _category,
  ].join('\u0000');

  String get _formValue => '$_draftValue\u0000${_date.toIso8601String()}';

  Future<bool> _confirmDiscard() async {
    if (_confirmingDiscard) return false;
    _confirmingDiscard = true;
    final discard = await showDiscardReviewSheet(
      context,
      title: 'Discard changes?',
      explanation: 'Your unsaved changes will be lost.',
      keepLabel: 'Keep editing',
      discardLabel: 'Discard changes',
    );
    _confirmingDiscard = false;
    return discard == true && mounted;
  }

  void _pop([WorkEntry? result]) {
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  Future<void> _close() async {
    if (_formValue != _initialForm && !await _confirmDiscard()) return;
    if (mounted && !_allowPop) _pop();
  }

  Future<void> _logAgain(WorkEntry work) async {
    if (_allowPop) return;
    if (_draftValue != _initialDraft && !await _confirmDiscard()) return;
    if (!mounted || _allowPop) return;
    widget.onLogAgain?.call(work.copyWith(date: _date));
    _pop();
  }

  /// Fills the form from recent work, to adjust it before saving.
  void _fillFrom(WorkEntry work) {
    HapticFeedback.selectionClick();
    _titleController.text = work.title;
    _projectController.text = work.project;
    _category = workCategories.contains(work.category)
        ? work.category
        : _category;
    _newProject = false;
    final hasSeconds =
        work.duration.inSeconds.remainder(Duration.secondsPerMinute) != 0;
    if (hasSeconds) {
      _secondsController ??= TextEditingController()
        ..addListener(_onFormChanged);
    }
    _setDuration(work.duration);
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
          (widget.isDuplicate ? _today : (entry?.date ?? _today)),
    );
    _showNote = _noteController.text.isNotEmpty;
    _initialForm = _formValue;
    _initialDraft = _draftValue;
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
    _noteFocus.dispose();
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
      lastDate: _date.isAfter(_today) ? _date : _today,
      currentDate: _today,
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
    _pop(result);
  }

  /// The save button states its result, so it can be checked at a glance.
  String get _saveLabel {
    if (_isEditing) return 'Save changes';
    final hasValidTime = _totalSeconds > 0 && _totalSeconds <= _maxSeconds;
    if (!hasValidTime) return 'Log work';
    final time = formatEntryDuration(Duration(seconds: _totalSeconds));
    return 'Log $time ${logTargetLabel(_date, now: _today)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final compact =
        MediaQuery.sizeOf(context).width >= 360 &&
        MediaQuery.textScalerOf(context).scale(14) <= 16;
    final fieldLabel = AppText.title3.copyWith(color: g.ink);
    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Inset(
            child: Row(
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
                              .copyWith(color: g.ink),
                    ),
                  ),
                ),
                const SizedBox(width: Space.s2),
                IconButton(
                  tooltip: 'Close',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: g.surfaceRaised,
                    foregroundColor: g.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.md),
                    ),
                  ),
                  onPressed: _close,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s3),
          if (widget.focusElapsed != null && widget.entry != null) ...[
            _focusBanner(theme, widget.focusElapsed!, widget.entry!.duration),
            const SizedBox(height: Space.s3),
          ],
          if (widget.recentWork.isNotEmpty) ...[
            _Inset(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.s2,
                children: [
                  Text('Log again', style: fieldLabel),
                  Text(
                    logTargetLabel(_date, now: _today),
                    style: AppText.caption.copyWith(color: g.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s2),
            _recentWork(twoColumns: compact),
            const SizedBox(height: Space.s3),
          ],
          DecoratedBox(
            decoration: BoxDecoration(
              color: g.surfaceRaised,
              borderRadius: BorderRadius.circular(Radii.lg),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Space.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _titleInput(),
                  const SizedBox(height: Space.s5),
                  if (_editingTime) ...[
                    Text('Time', style: fieldLabel),
                    const SizedBox(height: Space.s2),
                    _customDuration(),
                  ] else
                    _durationPicker(compact, fieldLabel),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s4),
          _Inset(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Category', style: fieldLabel),
                const SizedBox(height: Space.s2),
                Wrap(
                  spacing: Space.s2,
                  runSpacing: Space.s2,
                  children: [
                    for (final category in workCategories)
                      _Choice(
                        label: category,
                        selected: category == _category,
                        blockColor: g.category(category).solid,
                        color: g.surfaceRaised,
                        onTap: () => _selectCategory(category),
                      ),
                  ],
                ),
                const SizedBox(height: Space.s4),
                _projectAndDay(sideBySide: compact),
                const SizedBox(height: Space.s2),
                if (_showNote) ...[
                  Text('Note', style: fieldLabel),
                  const SizedBox(height: Space.s1),
                  TextFormField(
                    controller: _noteController,
                    focusNode: _noteFocus,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      fillColor: g.surfaceRaised,
                      hintText: 'Add details about this work',
                      isDense: true,
                    ),
                  ),
                ] else
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: () {
                        setState(() => _showNote = true);
                        _noteFocus.requestFocus();
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add a note'),
                    ),
                  ),
                const SizedBox(height: Space.s3),
              ],
            ),
          ),
        ],
      ),
    );
    final save = FilledButton(
      key: const ValueKey('save-work'),
      onPressed: _submit,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
      child: Text(
        _saveLabel,
        textAlign: TextAlign.center,
        style: AppText.title3.copyWith(color: g.onBrandFill),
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

  Widget _titleInput() {
    final g = Theme.of(context).grove;
    UnderlineInputBorder line(Color color, [double width = 2]) =>
        UnderlineInputBorder(
          borderSide: BorderSide(color: color, width: width),
        );
    // Recent work stays visible and tappable until the user chooses to type.
    final startsTyping = widget.entry == null && widget.recentWork.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            'What did you do?',
            style: AppText.caption.copyWith(color: g.inkMuted),
          ),
        ),
        Semantics(
          label: 'What did you do?',
          child: TextFormField(
            key: _titleField,
            controller: _titleController,
            autofocus: startsTyping,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            style: AppText.ledgerSection.copyWith(color: g.ink),
            decoration: InputDecoration(
              filled: false,
              contentPadding: const EdgeInsets.symmetric(vertical: Space.s3),
              hintText: 'Fixed checkout edge case',
              hintStyle: AppText.ledgerSection.copyWith(
                color: g.inkSubtle,
                fontWeight: FontWeight.w500,
                fontVariations: const [FontVariation.weight(500)],
              ),
              border: line(g.outline),
              enabledBorder: line(g.outline),
              focusedBorder: line(g.focusRing),
              errorBorder: line(g.danger),
              focusedErrorBorder: line(g.danger, 3),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Add a short description'
                : null,
          ),
        ),
      ],
    );
  }

  Widget _recentWork({required bool twoColumns}) {
    // Larger text needs the full width; keep the form itself within reach.
    final shortScreen = MediaQuery.sizeOf(context).height < 700;
    final limit = !twoColumns
        ? 3
        : shortScreen
        ? 2
        : 4;
    final visible = widget.recentWork.take(limit).toList();
    final target = logTargetLabel(_date, now: _today);
    Widget tile(WorkEntry work) => _RecentWorkTile(
      work: work,
      target: target,
      onTap: () => _logAgain(work),
      onAdjust: () => _fillFrom(work),
    );
    if (!twoColumns) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s2,
        children: [for (final work in visible) tile(work)],
      );
    }
    return Column(
      spacing: Space.s2,
      children: [
        for (var i = 0; i < visible.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s2,
              children: [
                Expanded(child: tile(visible[i])),
                Expanded(
                  child: i + 1 < visible.length
                      ? tile(visible[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _selectCategory(String category) {
    HapticFeedback.selectionClick();
    setState(() => _category = category);
  }

  Widget _projectAndDay({required bool sideBySide}) {
    final project = _projectController.text;
    const newProject = '';
    final projectTile = _MenuTile<String>(
      label: 'Project',
      value: _newProject ? 'New project' : project,
      options: {
        for (final name in {
          ...widget.projects.where((p) => p.trim().isNotEmpty),
          if (!_newProject && project.trim().isNotEmpty) project,
        })
          name: name,
        newProject: 'Create project…',
      },
      selected: _newProject ? null : project,
      onSelected: (value) => setState(() {
        _newProject = value == newProject;
        _projectController.text = value;
      }),
    );
    final yesterday = DateTime(_today.year, _today.month, _today.day - 1);
    final dayTile = _MenuTile<_DayChoice>(
      label: 'Day',
      value: _dayLabel,
      options: const {
        _DayChoice.today: 'Today',
        _DayChoice.yesterday: 'Yesterday',
        _DayChoice.other: 'Choose a date…',
      },
      selected: _date == _today
          ? _DayChoice.today
          : _date == yesterday
          ? _DayChoice.yesterday
          : null,
      onSelected: (choice) {
        switch (choice) {
          case _DayChoice.today:
            setState(() => _date = _today);
          case _DayChoice.yesterday:
            setState(() => _date = yesterday);
          case _DayChoice.other:
            _selectDate();
        }
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s2,
      children: [
        if (sideBySide)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s2,
              children: [
                Expanded(child: projectTile),
                Expanded(child: dayTile),
              ],
            ),
          )
        else ...[
          projectTile,
          dayTile,
        ],
        if (_newProject)
          TextFormField(
            key: _projectField,
            controller: _projectController,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              fillColor: Theme.of(context).grove.surfaceRaised,
              hintText: 'Project name',
            ),
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Required' : null,
          ),
      ],
    );
  }

  String get _dayLabel {
    final relative = shortDayLabel(_date, now: _today);
    if (relative == 'Today' || relative == 'Yesterday') return relative;
    return _date.year == _today.year
        ? '${shortWeekday(_date.weekday)}, $relative'
        : '$relative, ${_date.year}';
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

  Widget _customDuration() {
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

  static const _sliderStep = 15;
  static const _sliderMaximum = 240;

  Widget _durationPicker(bool compact, TextStyle labelStyle) {
    final g = Theme.of(context).grove;
    final duration = Duration(seconds: _totalSeconds);
    final readout = formatEntryDuration(duration);
    // A stored time off the slider's steps stays exact until the thumb moves.
    final sliderValue = (_totalSeconds / Duration.secondsPerMinute).clamp(
      _sliderStep.toDouble(),
      _sliderMaximum.toDouble(),
    );
    final presets = [
      for (final minutes in const [15, 30, 45, 60, 120])
        _Choice(
          label: formatDuration(Duration(minutes: minutes)),
          selected: _totalSeconds == minutes * Duration.secondsPerMinute,
          color: g.canvas,
          padding: compact ? Space.s1 : Space.s4,
          onTap: () => _applyPreset(minutes),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Time', style: labelStyle),
            const SizedBox(width: Space.s3),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: MergeSemantics(
                  child: Tooltip(
                    message: 'Enter exact time',
                    child: TextButton(
                      key: const ValueKey('edit-exact-time'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.only(left: Space.s2),
                      ),
                      onPressed: _editTime,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_outlined, size: 18, color: g.brand),
                            const SizedBox(width: Space.s2),
                            Text(
                              readout,
                              style: AppText.ledgerDisplay.copyWith(
                                color: g.ink,
                                fontSize: compact ? 42 : 32,
                                height: 1.1,
                                letterSpacing: -1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 8,
            activeTrackColor: g.category(_category).solid,
            inactiveTrackColor: g.track,
            thumbColor: g.brandFill,
            overlayColor: g.brandFill.withValues(alpha: .12),
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s3,
              vertical: Space.s3,
            ),
          ),
          child: Semantics(
            label: 'Time',
            child: Slider(
              min: _sliderStep.toDouble(),
              max: _sliderMaximum.toDouble(),
              divisions: _sliderMaximum ~/ _sliderStep - 1,
              value: sliderValue,
              semanticFormatterCallback: (_) => readout,
              onChanged: (value) {
                final minutes = value.round();
                final isNewStep =
                    _totalSeconds != minutes * Duration.secondsPerMinute;
                if (isNewStep) _applyPreset(minutes);
              },
            ),
          ),
        ),
        const SizedBox(height: Space.s1),
        if (compact)
          Row(
            spacing: Space.s1,
            children: [for (final preset in presets) Expanded(child: preset)],
          )
        else
          Wrap(spacing: Space.s2, runSpacing: Space.s2, children: presets),
      ],
    );
  }
}

enum _DayChoice { today, yesterday, other }

/// Aligns loose content with the text inside the sheet's cards.
class _Inset extends StatelessWidget {
  const _Inset({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.s2),
    child: child,
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.blockColor,
    this.padding = Space.s3,
  });

  final String label;
  final bool selected;
  final Color color;
  final Color? blockColor;
  final double padding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final ink = selected ? g.onBrandFill : g.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? g.brandFill : color,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.sm),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: padding),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (blockColor != null) ...[
                    _Block(color: selected ? ink : blockColor!),
                    const SizedBox(width: Space.s2),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: AppText.label.copyWith(color: ink, fontSize: 14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 16,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class _RecentWorkTile extends StatelessWidget {
  const _RecentWorkTile({
    required this.work,
    required this.target,
    required this.onTap,
    required this.onAdjust,
  });

  final WorkEntry work;
  final String target;
  final VoidCallback onTap, onAdjust;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final time = formatEntryDuration(work.duration);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label:
          'Log ${work.title}, $time, ${work.project}, ${work.category}, $target',
      onTap: onTap,
      onLongPressHint: 'Adjust before logging',
      onLongPress: onAdjust,
      child: Material(
        color: g.brandSoft,
        borderRadius: BorderRadius.circular(Radii.md),
        child: InkWell(
          onTap: onTap,
          onLongPress: onAdjust,
          borderRadius: BorderRadius.circular(Radii.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s3,
                vertical: Space.s2,
              ),
              child: Row(
                children: [
                  _Block(color: g.category(work.category).solid),
                  const SizedBox(width: Space.s3),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          work.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.title3.copyWith(color: g.ink),
                        ),
                        Text(
                          '$time · ${work.project}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(color: g.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuTile<T> extends StatelessWidget {
  const _MenuTile({
    required this.label,
    required this.value,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label, value;
  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    // Its own Material keeps the tile inside the form's scroll clip; ink
    // painted on the sheet would show below the save button.
    return Material(
      color: g.surfaceRaised,
      borderRadius: BorderRadius.circular(Radii.md),
      child: PopupMenuButton<T>(
        tooltip: 'Choose ${label.toLowerCase()}',
        position: PopupMenuPosition.under,
        borderRadius: BorderRadius.circular(Radii.md),
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final MapEntry(key: option, value: name) in options.entries)
            CheckedPopupMenuItem<T>(
              value: option,
              checked: option == selected,
              child: Text(name),
            ),
        ],
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s4,
              vertical: Space.s2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: AppText.caption.copyWith(color: g.inkMuted),
                      ),
                      Text(
                        value,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.title3.copyWith(color: g.ink),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: g.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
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
      56.0,
      MediaQuery.textScalerOf(context).scale(AppText.title3.fontSize!) +
          Space.s6,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: visibleHeight * .92),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            Space.s3,
            0,
            Space.s3,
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
