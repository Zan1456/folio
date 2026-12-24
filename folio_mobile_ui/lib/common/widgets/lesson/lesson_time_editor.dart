import 'dart:math';

import 'package:flutter/material.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/lesson_time_override.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:folio_mobile_ui/common/bottom_sheet_menu/rounded_bottom_sheet.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:i18n_extension/i18n_extension.dart' show I18n;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'lesson_time_editor.i18n.dart';

const int _dayMinutes = 24 * 60;

String _fmt(int minutes) =>
    "${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}";

int _min(DateTime d) => LessonTimeOverride.minutesOf(d);

/// Bottom sheet for changing the time of a lesson, or of the break between
/// two lessons ([breakAfter] set), once or every week.
class LessonTimeEditor extends StatefulWidget {
  const LessonTimeEditor._({required this.lesson, this.breakAfter});

  /// The edited lesson, or the lesson before the break.
  final Lesson lesson;

  /// The lesson after the break, only when editing a break.
  final Lesson? breakAfter;

  bool get isBreak => breakAfter != null;

  static Future<void> showLesson(BuildContext context, Lesson lesson) =>
      showRoundedModalBottomSheet(context,
          child: LessonTimeEditor._(lesson: lesson));

  static Future<void> showBreak(BuildContext context,
          {required Lesson before, required Lesson after}) =>
      showRoundedModalBottomSheet(context,
          child: LessonTimeEditor._(lesson: before, breakAfter: after));

  @override
  State<LessonTimeEditor> createState() => _LessonTimeEditorState();
}

class _LessonTimeEditorState extends State<LessonTimeEditor> {
  late LessonOverrideScope _scope;
  late int _start;
  late int _duration;
  bool _shift = false;
  bool _saving = false;

  Lesson get _before => widget.lesson;
  Lesson get _after => widget.breakAfter!;

  List<Lesson> get _edited =>
      widget.isBreak ? [_before, _after] : [widget.lesson];

  int get _originalStart => widget.isBreak
      ? _min(_before.originalEnd)
      : _min(widget.lesson.originalStart);
  int get _originalEnd => widget.isBreak
      ? _min(_after.originalStart)
      : _min(widget.lesson.originalEnd);

  @override
  void initState() {
    super.initState();

    _scope = _edited.any((l) => l.timeOverrideId?.startsWith("weekly") ?? false)
        ? LessonOverrideScope.weekly
        : LessonOverrideScope.once;

    if (widget.isBreak) {
      _start = _min(_before.end);
      _duration = max(0, _min(_after.start) - _start);
    } else {
      _start = _min(widget.lesson.start);
      _duration = max(1, _min(widget.lesson.end) - _start);
    }
  }

  String? get _error {
    final end = _start + _duration;
    if (end > _dayMinutes) return "invalid_time".i18n;
    if (widget.isBreak) {
      if (_start <= _min(_before.start)) return "invalid_time".i18n;
      final afterLength = _min(_after.end) - _min(_after.start);
      if (end + afterLength > _dayMinutes) return "invalid_time".i18n;
    } else if (_duration <= 0) {
      return "invalid_time".i18n;
    }
    return null;
  }

  // Real lessons of the edited day, ordered by their current start time
  List<Lesson> _dayLessons(TimetableProvider provider) {
    final date = widget.lesson.date;
    return (provider.getWeek(Week.fromDate(date)) ?? [])
        .where((l) =>
            !l.isEmpty &&
            l.subject.id != '' &&
            l.date.year == date.year &&
            l.date.month == date.month &&
            l.date.day == date.day)
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
  }

  Future<void> _save() async {
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    final changes = <({Lesson lesson, int start, int end})>[];

    final Lesson anchor;
    final int delta;

    if (widget.isBreak) {
      final afterStart = _start + _duration;
      final afterLength = _min(_after.end) - _min(_after.start);
      changes.add((lesson: _before, start: _min(_before.start), end: _start));
      changes.add(
          (lesson: _after, start: afterStart, end: afterStart + afterLength));
      anchor = _after;
      delta = afterStart - _min(_after.start);
    } else {
      final end = _start + _duration;
      changes.add((lesson: widget.lesson, start: _start, end: end));
      anchor = widget.lesson;
      delta = end - _min(widget.lesson.end);
    }

    if (_shift && delta != 0) {
      for (final l in _dayLessons(provider)) {
        if (_edited.contains(l) || !l.start.isAfter(anchor.start)) continue;
        final start = (_min(l.start) + delta).clamp(0, _dayMinutes);
        final end = (_min(l.end) + delta).clamp(0, _dayMinutes);
        changes.add((lesson: l, start: start, end: end));
      }
    }

    setState(() => _saving = true);
    await provider.setLessonTimes(changes, scope: _scope);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _removeChanges() async {
    final provider = Provider.of<TimetableProvider>(context, listen: false);
    setState(() => _saving = true);
    await provider.removeTimeOverrides(
        _edited.map((l) => l.timeOverrideId).whereType<String>());
    if (mounted) Navigator.of(context).pop();
  }

  Future<int?> _pickTime(int initial) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  void _haptic() => performHapticFeedback(
      Provider.of<SettingsProvider>(context, listen: false).vibrate);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppColors.of(context).text;
    final locale = I18n.of(context).locale.toString();
    final error = _error;
    final isModified = _edited.any((l) => l.isTimeModified);
    final presets = widget.isBreak
        ? const [5, 10, 15, 20, 30]
        : const [30, 35, 40, 45, 60, 90];

    final title = widget.isBreak
        ? "break".i18n
        : (widget.lesson.subject.renamedTo ?? widget.lesson.subject.name)
            .capital();
    final subtitle = DateFormat("MMMM d., EEEE", locale)
        .format(widget.lesson.date)
        .capital();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10.0),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14.0),
                ),
                child: Icon(
                  widget.isBreak
                      ? Icons.local_cafe_rounded
                      : Icons.edit_calendar_rounded,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20.0,
                        fontWeight: FontWeight.w700,
                        color: text,
                      ),
                    ),
                    Text(
                      "$subtitle · ${"original".i18n.fill([
                            "${_fmt(_originalStart)} - ${_fmt(_originalEnd)}"
                          ])}",
                      style: TextStyle(
                        fontSize: 13.0,
                        fontWeight: FontWeight.w500,
                        color: text.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18.0),

          // Once / weekly
          SegmentedButton<LessonOverrideScope>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: LessonOverrideScope.once,
                icon: const Icon(Icons.today_rounded, size: 18.0),
                label: Text("scope_once".i18n),
              ),
              ButtonSegment(
                value: LessonOverrideScope.weekly,
                icon: const Icon(Icons.event_repeat_rounded, size: 18.0),
                label: Text("scope_weekly".i18n),
              ),
            ],
            selected: {_scope},
            onSelectionChanged: (s) {
              _haptic();
              setState(() => _scope = s.first);
            },
          ),
          const SizedBox(height: 12.0),

          // Times
          _Card(
            children: [
              _TimeRow(
                icon: Icons.play_arrow_rounded,
                label: widget.isBreak ? "break_start".i18n : "start".i18n,
                value: _fmt(_start),
                onTap: () async {
                  final picked = await _pickTime(_start);
                  if (picked != null) setState(() => _start = picked);
                },
              ),
              _divider(context),
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 12.0, 8.0, 4.0),
                child: Row(
                  children: [
                    Icon(Icons.timelapse_rounded,
                        size: 20.0, color: text.withValues(alpha: 0.7)),
                    const SizedBox(width: 12.0),
                    Expanded(
                      child: Text(
                        "duration".i18n,
                        style: TextStyle(
                            fontSize: 15.0,
                            fontWeight: FontWeight.w500,
                            color: text),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: _duration > 0
                          ? () {
                              _haptic();
                              setState(() => _duration--);
                            }
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    SizedBox(
                      width: 64.0,
                      child: Text(
                        "$_duration ${"minutes".i18n}",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.0,
                          fontWeight: FontWeight.w700,
                          color: text,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        _haptic();
                        setState(() => _duration++);
                      },
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 12.0),
                child: Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: presets
                      .map((m) => ChoiceChip(
                            label: Text("$m"),
                            selected: _duration == m,
                            showCheckmark: false,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) {
                              _haptic();
                              setState(() => _duration = m);
                            },
                          ))
                      .toList(),
                ),
              ),
              _divider(context),
              _TimeRow(
                icon: Icons.stop_rounded,
                label: "end".i18n,
                value: _fmt(_start + _duration),
                onTap: () async {
                  final picked = await _pickTime(_start + _duration);
                  if (picked != null && picked >= _start) {
                    setState(() => _duration = picked - _start);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8.0),

          _Card(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.only(left: 16.0, right: 10.0),
                secondary: Icon(Icons.low_priority_rounded,
                    color: text.withValues(alpha: 0.7)),
                title: Text("shift_following".i18n,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                subtitle: Text("shift_following_desc".i18n,
                    style: TextStyle(
                        fontSize: 12.5, color: text.withValues(alpha: 0.6))),
                value: _shift,
                onChanged: (v) {
                  _haptic();
                  setState(() => _shift = v);
                },
              ),
            ],
          ),

          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10.0),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.of(context).red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(height: 12.0),

          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _saving
                    ? null
                    : () {
                        _haptic();
                        setState(() {
                          _start = _originalStart;
                          _duration = max(0, _originalEnd - _originalStart);
                        });
                      },
                icon: const Icon(Icons.restore_rounded, size: 18.0),
                label: Text("restore_original".i18n),
              ),
              if (isModified)
                TextButton.icon(
                  onPressed: _saving ? null : _removeChanges,
                  style: TextButton.styleFrom(
                      foregroundColor: AppColors.of(context).red),
                  icon: const Icon(Icons.delete_outline_rounded, size: 18.0),
                  label: Text("remove_change".i18n),
                ),
            ],
          ),
          const SizedBox(height: 4.0),
          FilledButton(
            onPressed: error != null || _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50.0),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.0)),
            ),
            child: Text("save".i18n,
                style: const TextStyle(
                    fontSize: 16.0, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

/// Lists every saved lesson time change, with the option to remove them.
class LessonTimeOverridesSheet extends StatelessWidget {
  const LessonTimeOverridesSheet({super.key});

  static Future<void> show(BuildContext context) => showRoundedModalBottomSheet(
      context,
      child: const LessonTimeOverridesSheet());

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TimetableProvider>(context);
    final text = AppColors.of(context).text;
    final locale = I18n.of(context).locale.toString();

    final weekly = provider.timeOverrides
        .where((o) => o.scope == LessonOverrideScope.weekly)
        .toList()
      ..sort((a, b) {
        final c = (a.weekday ?? 0).compareTo(b.weekday ?? 0);
        return c != 0 ? c : a.start.compareTo(b.start);
      });
    final once = provider.timeOverrides
        .where((o) => o.scope == LessonOverrideScope.once)
        .toList()
      ..sort((a, b) {
        final c = (a.date ?? "").compareTo(b.date ?? "");
        return c != 0 ? c : a.start.compareTo(b.start);
      });

    String when(LessonTimeOverride o) {
      if (o.scope == LessonOverrideScope.weekly) {
        // 2024-01-01 is a monday
        final day = DateTime(2024, 1, 1).add(Duration(days: (o.weekday ?? 1) - 1));
        return DateFormat("EEEE", locale).format(day).capital();
      }
      final date = DateTime.tryParse(o.date ?? "");
      return date == null
          ? (o.date ?? "")
          : DateFormat("MMM d., EEEE", locale).format(date).capital();
    }

    Widget tile(LessonTimeOverride o) {
      final index = int.tryParse(o.lessonKey);
      return ListTile(
        contentPadding: const EdgeInsets.only(left: 16.0, right: 4.0),
        title: Text(
          [
            if (index != null) "lesson_n".i18n.fill([index]),
            if (o.label.isNotEmpty) o.label.capital(),
          ].join(" · "),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text("${when(o)} · ${_fmt(o.start)} - ${_fmt(o.end)}"),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () => provider.removeTimeOverrides([o.id]),
        ),
      );
    }

    Widget section(String title, List<LessonTimeOverride> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8.0, 12.0, 8.0, 6.0),
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13.0,
                  fontWeight: FontWeight.w700,
                  color: text.withValues(alpha: 0.6),
                ),
              ),
            ),
            _Card(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) _divider(context),
                  tile(items[i]),
                ],
              ],
            ),
          ],
        );

    return ConstrainedBox(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    "modified_times".i18n,
                    style: TextStyle(
                      fontSize: 20.0,
                      fontWeight: FontWeight.w700,
                      color: text,
                    ),
                  ),
                ),
                if (provider.timeOverrides.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.of(context).red),
                    onPressed: () => provider.removeTimeOverrides(
                        provider.timeOverrides.map((o) => o.id).toList()),
                    child: Text("delete_all".i18n),
                  ),
              ],
            ),
            if (provider.timeOverrides.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32.0),
                child: Text(
                  "no_modified_times".i18n,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: text.withValues(alpha: 0.6)),
                ),
              ),
            if (weekly.isNotEmpty) section("weekly_changes".i18n, weekly),
            if (once.isNotEmpty) section("once_changes".i18n, once),
          ],
        ),
      ),
    );
  }
}

Widget _divider(BuildContext context) => Divider(
      height: 1.0,
      indent: 16.0,
      endIndent: 16.0,
      color: AppColors.of(context).text.withValues(alpha: 0.08),
    );

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(16.0),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = AppColors.of(context).text;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
        child: Row(
          children: [
            Icon(icon, size: 20.0, color: text.withValues(alpha: 0.7)),
            const SizedBox(width: 12.0),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 15.0, fontWeight: FontWeight.w500, color: text)),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .secondary
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10.0),
              ),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 16.0,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
