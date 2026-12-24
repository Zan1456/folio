import 'lesson.dart';

enum LessonOverrideScope { once, weekly }

/// User defined start/end time for a lesson, applied on top of the
/// timetable fetched from KRÉTA.
///
/// [once] overrides match a single date, [weekly] overrides match every
/// week on the same weekday. Lessons are matched by [lessonKey].
class LessonTimeOverride {
  String id;
  LessonOverrideScope scope;
  String lessonKey;
  // yyyy-MM-dd, only for [LessonOverrideScope.once]
  String? date;
  // 1-7 (DateTime.monday...), only for [LessonOverrideScope.weekly]
  int? weekday;
  // minutes since midnight
  int start;
  int end;
  // display only (e.g. subject name at the time of saving)
  String label;

  LessonTimeOverride({
    required this.id,
    required this.scope,
    required this.lessonKey,
    this.date,
    this.weekday,
    required this.start,
    required this.end,
    this.label = "",
  });

  factory LessonTimeOverride.forLesson(
    Lesson lesson, {
    required LessonOverrideScope scope,
    required int start,
    required int end,
  }) {
    final key = keyOf(lesson);
    final date = dateKey(lesson.date);
    return LessonTimeOverride(
      id: scope == LessonOverrideScope.once
          ? "once:$date:$key"
          : "weekly:${lesson.date.weekday}:$key",
      scope: scope,
      lessonKey: key,
      date: scope == LessonOverrideScope.once ? date : null,
      weekday:
          scope == LessonOverrideScope.weekly ? lesson.date.weekday : null,
      start: start,
      end: end,
      label: lesson.subject.renamedTo ?? lesson.subject.name,
    );
  }

  factory LessonTimeOverride.fromJson(Map json) => LessonTimeOverride(
        id: json["id"] ?? "",
        scope: json["scope"] == "weekly"
            ? LessonOverrideScope.weekly
            : LessonOverrideScope.once,
        lessonKey: json["lessonKey"] ?? "",
        date: json["date"],
        weekday: json["weekday"],
        start: json["start"] ?? 0,
        end: json["end"] ?? 0,
        label: json["label"] ?? "",
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "scope": scope.name,
        "lessonKey": lessonKey,
        "date": date,
        "weekday": weekday,
        "start": start,
        "end": end,
        "label": label,
      };

  bool matches(Lesson lesson) {
    if (lessonKey != keyOf(lesson)) return false;
    return scope == LessonOverrideScope.once
        ? date == dateKey(lesson.date)
        : weekday == lesson.date.weekday;
  }

  Duration get duration => Duration(minutes: end - start);

  static String keyOf(Lesson lesson) => lesson.slotKey;

  static String dateKey(DateTime d) =>
      "${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  static int minutesOf(DateTime d) => d.hour * 60 + d.minute;

  /// Picks the override for [lesson]: a one-time override wins over a
  /// weekly one.
  static LessonTimeOverride? find(
      List<LessonTimeOverride> overrides, Lesson lesson) {
    LessonTimeOverride? weekly;
    for (final o in overrides) {
      if (!o.matches(lesson)) continue;
      if (o.scope == LessonOverrideScope.once) return o;
      weekly ??= o;
    }
    return weekly;
  }
}
