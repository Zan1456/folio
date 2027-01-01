import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/models/user.dart';
import 'package:folio_kreta_api/client/api.dart';
import 'package:folio_kreta_api/client/client.dart';
import 'package:folio_kreta_api/demo/demo_data.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/lesson_time_override.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:flutter/foundation.dart';

class TimetableProvider with ChangeNotifier {
  Map<Week, List<Lesson>> lessons = {};
  List<LessonTimeOverride> timeOverrides = [];
  // bumped whenever the user edits lesson times
  final ValueNotifier<int> timeOverridesVersion = ValueNotifier(0);
  String? _activeUserId;
  late final UserProvider _user;
  late final DatabaseProvider _database;
  late final KretaClient _kreta;

  TimetableProvider({
    required UserProvider user,
    required DatabaseProvider database,
    required KretaClient kreta,
  })  : _user = user,
        _database = database,
        _kreta = kreta {
    _user.addListener(_onUserChanged);
    restoreUser();
  }

  @override
  void dispose() {
    _user.removeListener(_onUserChanged);
    timeOverridesVersion.dispose();
    super.dispose();
  }

  void _onUserChanged() {
    final userId = _user.id;
    if (userId == _activeUserId) return;

    _activeUserId = userId;
    lessons = {};
    timeOverrides = [];
    notifyListeners();
    restoreUser();
  }

  Future<void> restoreUser() async {
    String? userId = _user.id;
    _activeUserId = userId;

    // Load lessons from the database
    if (userId != null) {
      var dbLessons = await _database.userQuery.getLessons(userId: userId);
      lessons = dbLessons;
      await convertBySettings();
    } else {
      lessons = {};
      notifyListeners();
    }
  }

  // for renamed subjects
  Future<void> convertBySettings() async {
    final userId = _user.id;
    if (userId == null) return;

    Map<String, String> renamedSubjects =
        (await _database.query.getSettings(_database)).renamedSubjectsEnabled
            ? await _database.userQuery.renamedSubjects(userId: userId)
            : {};
    Map<String, String> renamedTeachers =
        (await _database.query.getSettings(_database)).renamedTeachersEnabled
            ? await _database.userQuery.renamedTeachers(userId: userId)
            : {};

    // v5
    Map<String, String> customRoundings =
        await _database.userQuery.getRoundings(userId: userId);

    timeOverrides =
        await _database.userQuery.getLessonTimeOverrides(userId: userId);

    for (Lesson lesson in lessons.values.expand((e) => e)) {
      lesson.subject.renamedTo = renamedSubjects.isNotEmpty
          ? renamedSubjects[lesson.subject.id]
          : null;
      lesson.teacher.renamedTo = renamedTeachers.isNotEmpty
          ? renamedTeachers[lesson.teacher.id]
          : null;

      // v5
      final rounding = customRoundings[lesson.subject.id];
      lesson.subject.customRounding =
          rounding != null ? double.tryParse(rounding) : null;
    }

    _applyTimeOverrides();

    notifyListeners();
  }

  // Resets every lesson to its original time, then applies user overrides
  void _applyTimeOverrides() {
    for (Lesson lesson in lessons.values.expand((e) => e)) {
      lesson.start = lesson.originalStart;
      lesson.end = lesson.originalEnd;
      lesson.timeOverrideId = null;

      if (lesson.isEmpty || lesson.subject.id == '') continue;

      final override = LessonTimeOverride.find(timeOverrides, lesson);
      if (override == null) continue;

      final day = DateTime(lesson.date.year, lesson.date.month, lesson.date.day);
      lesson.start = day.add(Duration(minutes: override.start));
      lesson.end = day.add(Duration(minutes: override.end));
      lesson.timeOverrideId = override.id;
    }
  }

  /// Sets new start/end times (minutes since midnight) for the given lessons.
  ///
  /// A weekly change also clears one-time changes of the edited lessons on
  /// that date. Changes matching the time the lesson would have anyway are
  /// removed instead of stored.
  Future<void> setLessonTimes(
    List<({Lesson lesson, int start, int end})> changes, {
    required LessonOverrideScope scope,
  }) async {
    for (final change in changes) {
      final lesson = change.lesson;
      final override = LessonTimeOverride.forLesson(lesson,
          scope: scope, start: change.start, end: change.end);

      timeOverrides.removeWhere((o) => o.id == override.id);

      int baseStart = LessonTimeOverride.minutesOf(lesson.originalStart);
      int baseEnd = LessonTimeOverride.minutesOf(lesson.originalEnd);

      if (scope == LessonOverrideScope.weekly) {
        timeOverrides.removeWhere((o) =>
            o.scope == LessonOverrideScope.once && o.matches(lesson));
      } else {
        final weekly = LessonTimeOverride.find(timeOverrides, lesson);
        if (weekly != null) {
          baseStart = weekly.start;
          baseEnd = weekly.end;
        }
      }

      if (change.start != baseStart || change.end != baseEnd) {
        timeOverrides.add(override);
      }
    }

    await _storeTimeOverrides();
  }

  Future<void> removeTimeOverrides(Iterable<String> ids) async {
    final remove = ids.toSet();
    timeOverrides.removeWhere((o) => remove.contains(o.id));
    await _storeTimeOverrides();
  }

  Future<void> _storeTimeOverrides() async {
    final userId = _user.id;
    if (userId == null) return;

    await _database.userStore
        .storeLessonTimeOverrides(timeOverrides, userId: userId);

    _applyTimeOverrides();
    timeOverridesVersion.value++;
    notifyListeners();
  }

  List<Lesson>? getWeek(Week week) => lessons[week];

  // Fetches Lessons from the Kreta API then stores them in the database
  Future<void> fetch({Week? week}) async {
    if (week == null) return;

    if (_activeUserId != _user.id) {
      _activeUserId = _user.id;
      await restoreUser();
    }

    User? user = _user.user;
    if (user == null) throw "Cannot fetch Lessons for User null";

    if (DemoData.isDemo(user.id)) {
      lessons = DemoData.timetable;
      _applyTimeOverrides();
      notifyListeners();
      return;
    }

    String iss = user.instituteCode;

    List? lessonsJson;
    try {
      lessonsJson = await _kreta
          .getAPI(KretaAPI.timetable(iss, start: week.start, end: week.end));
    } catch (e) {
      lessonsJson = null;
    }

    if (lessonsJson == null) {
      if (kDebugMode) print('Cannot fetch Lessons for User ${user.id}');

      return;
      // throw "Cannot fetch Lessons for User ${user.id}";
    } else {
      // fiókváltás esetén ne írjuk felül az új felhasználó órarendjét
      if (_user.user?.id != user.id) return;

      List<Lesson> lessonsList =
          lessonsJson.map((e) => Lesson.fromJson(e)).toList();

      lessons[week] = lessonsList;

      await store();
      await convertBySettings();
    }
  }

  // Stores Lessons in the database
  Future<void> store() async {
    User? user = _user.user;
    if (user == null) throw "Cannot store Lessons for User null";
    String userId = user.id;

    // -TODO: clear indexes with weeks outside of the current school year
    await _database.userStore.storeLessons(lessons, userId: userId);
  }

  // Future<void> setLessonCount(SubjectLessonCount lessonCount, {bool store = true}) async {
  //   _subjectLessonCount = lessonCount;

  //   if (store) {
  //     User? user = Provider.of<UserProvider>(_context, listen: false).user;
  //     if (user == null) throw "Cannot store Lesson Count for User null";
  //     String userId = user.id;

  //     await Provider.of<DatabaseProvider>(_context, listen: false).userStore.storeSubjectLessonCount(lessonCount, userId: userId);
  //   }

  //   notifyListeners();
  // }
}
