import 'package:flutter/material.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/widgets/week_card.dart';

/// Timeline as Grove opens on it, with a fixed date and no shell.
class StartPage extends StatefulWidget {
  const StartPage({
    required this.entries,
    required this.now,
    this.projects = const ['Grove'],
    this.weekStartsMonday = true,
    this.goalHours = 0,
    this.hasActiveTimer = false,
    this.onLogDay,
    this.onOpenInsights,
    this.onStartFocus,
    this.onLogSession,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final DateTime now;
  final bool weekStartsMonday, hasActiveTimer;
  final int goalHours;
  final ValueChanged<DateTime>? onLogDay;
  final VoidCallback? onOpenInsights, onStartFocus, onLogSession;

  @override
  State<StartPage> createState() => _StartPageState();
}

class _StartPageState extends State<StartPage> {
  final _timeline = GlobalKey<TimelineScreenState>();

  @override
  Widget build(BuildContext context) => TimelineScreen(
    key: _timeline,
    entries: widget.entries,
    projects: widget.projects,
    weekStartsMonday: widget.weekStartsMonday,
    dayLabelNow: widget.now,
    lead: WeekCard(
      entries: widget.entries,
      weekStartsMonday: widget.weekStartsMonday,
      goalHours: widget.goalHours,
      hasActiveTimer: widget.hasActiveTimer,
      now: widget.now,
      onOpenDay: (day) => _timeline.currentState?.showDay(day),
      onLogDay: widget.onLogDay ?? (_) {},
      onOpenInsights: widget.onOpenInsights ?? () {},
      onStartFocus: widget.onStartFocus ?? () {},
      onLogSession: widget.onLogSession ?? () {},
    ),
    onEditEntry: (_) {},
    onDeleteEntry: (_) {},
  );
}
