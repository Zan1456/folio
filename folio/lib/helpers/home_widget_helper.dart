import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:folio/helpers/subject.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:folio_kreta_api/providers/timetable_provider.dart';
import 'package:intl/intl.dart';
import 'home_widget.i18n.dart';

/// Pushes timetable data and the current app theme to the native
/// Android home screen widgets.
///
/// Payloads are only sent when they actually changed, so it is safe to call
/// [updateTimetable] from frequently running code like the live card ticker.
class HomeWidgetHelper {
  static const _channel = MethodChannel('app.zan1456.folio/home_widget');

  static String? _lastData;
  static String? _lastTheme;
  static bool _listening = false;

  static bool get _supported => Platform.isAndroid;

  // ── Timetable ─────────────────────────────────────────────────────────────

  static Future<void> updateTimetable(
    TimetableProvider timetable,
    SettingsProvider settings,
  ) async {
    if (!_supported) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = Week.current();

    final lessons = <Lesson>[
      ...?timetable.getWeek(current),
      ...?timetable.getWeek(current.next()),
    ]
        .where((l) =>
            !l.isEmpty &&
            l.subject.id != '' &&
            !DateTime(l.date.year, l.date.month, l.date.day).isBefore(today))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    final days = <DateTime, List<Map<String, dynamic>>>{};
    for (final lesson in lessons) {
      final day = DateTime(lesson.date.year, lesson.date.month, lesson.date.day);
      days.putIfAbsent(day, () => []).add(_lessonToMap(lesson, settings));
    }

    DateFormat dayFormat;
    try {
      dayFormat = DateFormat("EEEE, MMM d.", _locale(settings));
    } catch (_) {
      // Locale data is loaded by the MaterialApp localizations, which may not
      // have happened yet on the very first call.
      dayFormat = DateFormat("yyyy. MM. dd.");
    }
    final payload = jsonEncode({
      "bellDelay": settings.bellDelayEnabled ? settings.bellDelay * 1000 : 0,
      "days": days.entries
          .map((e) => {
                "date": e.key.millisecondsSinceEpoch,
                "label": dayFormat.format(e.key).capital(),
                "lessons": e.value,
              })
          .toList(),
      "strings": {
        for (final key in const [
          "today",
          "tomorrow",
          "now",
          "next",
          "break",
          "no_lessons",
          "no_lessons_sub",
          "no_data",
          "cancelled",
          "substitute",
          "last_lesson",
          "first_lesson",
          "more",
          "min_left",
        ])
          key: "widget_$key".i18n,
      },
    });

    if (payload == _lastData) return;
    _lastData = payload;

    try {
      await _channel.invokeMethod('updateTimetable', {"data": payload});
    } on PlatformException catch (e) {
      debugPrint("HomeWidgetHelper.updateTimetable error: $e");
    } on MissingPluginException {
      // Native side not available (e.g. tests)
    }
  }

  static Map<String, dynamic> _lessonToMap(
      Lesson lesson, SettingsProvider settings) {
    final name = (settings.renamedSubjectsEnabled
            ? lesson.subject.renamedTo
            : null) ??
        lesson.subject.name.capital();
    final cleanDesc = lesson.description
        .replaceAll(lesson.subject.name.specialChars().toLowerCase(), '')
        .trim();

    return {
      "index": lesson.lessonIndex,
      "subject": name,
      "short": (settings.renamedSubjectsEnabled
              ? lesson.subject.renamedTo
              : null) ??
          ShortSubject.resolve(subject: lesson.subject).capital(),
      "room": lesson.room.replaceAll("_", " "),
      "description": cleanDesc,
      "teacher": lesson.substituteTeacher?.name.isNotEmpty == true
          ? lesson.substituteTeacher!.name
          : lesson.teacher.name,
      "start": lesson.start.millisecondsSinceEpoch,
      "end": lesson.end.millisecondsSinceEpoch,
      "cancelled": lesson.status?.name == "Elmaradt",
      "substitute": lesson.substituteTeacher != null &&
          lesson.substituteTeacher?.name != "",
      "icon": SubjectIcon.resolveName(subject: lesson.subject),
    };
  }

  static String _locale(SettingsProvider settings) {
    switch (settings.language) {
      case "en":
        return "en_US";
      case "de":
        return "de_DE";
      default:
        return "hu_HU";
    }
  }

  // ── Theme ─────────────────────────────────────────────────────────────────

  /// Mirrors the colors of the app's light and dark theme to the widgets.
  static void updateTheme({
    required ThemeData light,
    required ThemeData dark,
    required ThemeMode mode,
  }) {
    if (!_supported) return;

    Map<String, String> palette(ThemeData t) => {
          "accent": _hex(t.colorScheme.secondary),
          "background": _hex(t.scaffoldBackgroundColor),
          "card": _hex(t.colorScheme.surfaceContainerHigh),
          "text": _hex(t.colorScheme.onSurface.withValues(alpha: 1)),
          "error": _hex(t.colorScheme.error),
        };

    final payload = jsonEncode({
      "mode": mode.name, // system | light | dark
      "light": palette(light),
      "dark": palette(dark),
    });

    if (payload == _lastTheme) return;
    _lastTheme = payload;

    // Called from build(), so defer the platform call
    Future.microtask(() async {
      try {
        await _channel.invokeMethod('updateTheme', {"theme": payload});
      } on PlatformException catch (e) {
        debugPrint("HomeWidgetHelper.updateTheme error: $e");
      } on MissingPluginException {
        // Native side not available (e.g. tests)
      }
    });
  }

  static String _hex(Color c) =>
      '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

  // ── Launching pages from widgets ──────────────────────────────────────────

  /// Calls [onPage] with the page a widget tap requested, both for cold
  /// starts and while the app is already running.
  static void listenForPageRequests(void Function(String page) onPage) {
    if (!_supported) return;

    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'openPage' && call.arguments is String) {
          _onPage?.call(call.arguments as String);
        }
      });
    }
    _onPage = onPage;

    _channel.invokeMethod<String>('consumeLaunchPage').then((page) {
      if (page != null && page.isNotEmpty) onPage(page);
    }).catchError((_) {});
  }

  static void Function(String page)? _onPage;
}
