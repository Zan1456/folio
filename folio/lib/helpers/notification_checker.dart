// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
// hide Message: it clashes with folio_kreta_api's Message model below
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    hide Message;
import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/api/providers/status_provider.dart';
import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/models/user.dart';
import 'package:folio_kreta_api/client/api.dart';
import 'package:folio_kreta_api/client/client.dart';
import 'package:folio_kreta_api/models/absence.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/models/message.dart';
import 'package:folio_kreta_api/models/week.dart';
import 'package:path_provider/path_provider.dart';

/// Runs on every wakeup push: fetches the new data from KRÉTA for every
/// signed in account and shows a local notification for what is new.
///
/// Something counts as new when it is neither in the app's database (the user
/// has already seen it in the app) nor among the ids seen at the previous
/// check. The first check of a category only records what is there, so
/// installing or updating doesn't flood the user with old grades.
class NotificationChecker {
  static bool _running = false;

  static Future<void> run() async {
    if (_running) return;
    _running = true;
    try {
      await _run();
    } catch (e, st) {
      print('NotificationChecker: $e\n$st');
    } finally {
      _running = false;
    }
  }

  /// When the last wakeup was handled, for the status dialog in settings.
  static Future<DateTime?> lastRun() async => (await _SeenState.load()).lastRun;

  static Future<void> _run() async {
    final database = DatabaseProvider();
    await database.init();
    final settings = await database.query.getSettings(database);

    final state = await _SeenState.load();
    state.lastRun = DateTime.now();

    if (settings.notificationsEnabled) {
      final users = await database.query.getUserList();
      for (final user in users) {
        if (user.isDemo) continue;
        try {
          await _checkUser(user, settings, database, state);
        } catch (e, st) {
          print('NotificationChecker: ${user.id} failed: $e\n$st');
        }
      }
    }

    await state.save();
  }

  static Future<void> _checkUser(User user, SettingsProvider settings,
      DatabaseProvider database, _SeenState state) async {
    final userProvider = UserProvider(settings: settings)..addUser(user);
    // don't save it as the selected account, this isn't the user switching
    userProvider.setUser(user.id, save: false);
    final kreta = KretaClient(
      user: userProvider,
      settings: settings,
      database: database,
      status: StatusProvider(),
    );

    if (user.accessTokenExpire.isBefore(DateTime.now())) {
      if (await kreta.refreshLogin() != 'success') {
        print('NotificationChecker: ${user.id} login refresh failed');
        return;
      }
    }

    final renamed = settings.renamedSubjectsEnabled
        ? await database.userQuery.renamedSubjects(userId: user.id)
        : <String, String>{};
    String subjectName(String id, String name) => renamed[id] ?? name;

    final text = _Strings(settings.language);
    final multiUser = (await database.query.getUserList()).length > 1;
    final who = multiUser ? user.displayName : null;
    final iss = user.instituteCode;

    if (settings.notificationsGradesEnabled) {
      final json = await kreta.getAPI(KretaAPI.grades(iss));
      if (json is List) {
        final grades = json.cast<Map>().map(Grade.fromJson).toList();
        final known = (await database.userQuery.getGrades(userId: user.id))
            .map((g) => g.id)
            .toSet();
        final fresh =
            state.diff(user.id, 'grade', grades.map((g) => g.id), known);
        await _notify(
          user.id,
          'grade',
          grades.where((g) => fresh.contains(g.id)).map((g) => _Item(
                g.id,
                text.grade(subjectName(g.subject.id, g.subject.name),
                    _gradeText(g)),
                g.description,
              )),
          text.grades,
          who,
        );
      }
    }

    if (settings.notificationsAbsencesEnabled) {
      final json = await kreta.getAPI(KretaAPI.absences(iss));
      if (json is List) {
        final absences = json.cast<Map>().map(Absence.fromJson).toList();
        final known = (await database.userQuery.getAbsences(userId: user.id))
            .map((a) => a.id)
            .toSet();
        final fresh =
            state.diff(user.id, 'absence', absences.map((a) => a.id), known);
        await _notify(
          user.id,
          'absence',
          absences.where((a) => fresh.contains(a.id)).map((a) => _Item(
                a.id,
                a.delay > 0 ? text.late(a.delay) : text.absence,
                text.lessonAt(
                    subjectName(a.subject.id, a.subject.name), a.date,
                    a.lessonIndex?.toString()),
              )),
          text.absences,
          who,
        );
      }
    }

    if (settings.notificationsMessagesEnabled) {
      final json = await kreta.getAPI(KretaAPI.messages('beerkezett'));
      if (json is List) {
        final list = json.cast<Map>();
        final known = (await database.userQuery.getMessages(userId: user.id))
            .map((m) => m.id.toString())
            .toSet();
        final fresh = state.diff(user.id, 'message',
            list.map((m) => m['azonosito'].toString()), known);
        final items = <_Item>[];
        for (final m in list) {
          final id = m['azonosito'].toString();
          if (!fresh.contains(id)) continue;
          String author = (m['uzenetFeladoNev'] ?? '').toString().trim();
          String subject = (m['uzenetTargy'] ?? '').toString();
          if (items.length < _maxSingle) {
            final detail = await kreta.getAPI(KretaAPI.message(id));
            if (detail is Map) {
              final message = Message.fromJson(detail);
              author = message.author;
              subject = message.subject;
            }
          }
          items.add(_Item(id, text.message(author), subject));
        }
        await _notify(user.id, 'message', items, text.messages, who);
      }
    }

    if (settings.notificationsLessonsEnabled) {
      final week = Week.current();
      final json = await kreta.getAPI(
          KretaAPI.timetable(iss, start: week.start, end: week.next().end));
      if (json is List) {
        final now = DateTime.now();
        final changed = json
            .cast<Map>()
            .map(Lesson.fromJson)
            .where((l) => l.isChanged && l.end.isAfter(now))
            .toList();
        final known = (await database.userQuery.getLessons(userId: user.id))
            .values
            .expand((l) => l)
            .where((l) => l.isChanged)
            .map(_lessonKey)
            .toSet();
        final fresh =
            state.diff(user.id, 'lesson', changed.map(_lessonKey), known);
        await _notify(
          user.id,
          'lesson',
          changed.where((l) => fresh.contains(_lessonKey(l))).map((l) {
            final name = subjectName(l.subject.id, l.subject.name);
            final cancelled = l.status?.name == 'Elmaradt';
            return _Item(
              _lessonKey(l),
              cancelled ? text.cancelled : text.substitution,
              cancelled || l.substituteTeacher == null
                  ? text.lessonAt(name, l.date, l.lessonIndex)
                  : '${text.lessonAt(name, l.date, l.lessonIndex)}'
                      ' · ${l.substituteTeacher!.name}',
            );
          }),
          text.lessons,
          who,
        );
      }
    }
  }

  // a lesson can be substituted first and cancelled later, both are news
  static String _lessonKey(Lesson l) =>
      '${l.id}|${l.status?.name ?? ''}|${l.substituteTeacher?.name ?? ''}';

  static String _gradeText(Grade g) {
    final v = g.value;
    if (v.percentage) return v.valueName.trim();
    if (v.value > 0) return v.value.toString();
    return v.valueName.trim();
  }

  // more new items than this in one category become one summary notification
  static const _maxSingle = 3;

  static Future<void> _notify(String userId, String kind,
      Iterable<_Item> items, String summaryTitle, String? who) async {
    final list = items.toList();
    if (list.isEmpty) return;

    if (list.length > _maxSingle) {
      await LocalNotifications.show(
        id: '$userId|$kind|summary|${DateTime.now().millisecondsSinceEpoch}',
        title: '${list.length} $summaryTitle',
        body: list.map((e) => e.title).join('\n'),
        who: who,
      );
      return;
    }
    for (final item in list) {
      await LocalNotifications.show(
        id: '$userId|$kind|${item.key}',
        title: item.title,
        body: item.body,
        who: who,
      );
    }
  }
}

class _Item {
  final String key;
  final String title;
  final String body;
  _Item(this.key, this.title, this.body);
}

/// The ids seen at the previous check, per account and category. Kept in a
/// small file rather than the database, so a background check never touches
/// the app's own tables.
class _SeenState {
  _SeenState(this._data, this.lastRun);

  final Map<String, Map<String, List<String>>> _data;
  DateTime? lastRun;

  static Future<File> _file() async =>
      File('${(await getApplicationSupportDirectory()).path}/push_seen.json');

  static Future<_SeenState> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return _SeenState({}, null);
      final json = jsonDecode(await file.readAsString()) as Map;
      final users = (json['users'] as Map? ?? {}).map((user, kinds) =>
          MapEntry(
              user.toString(),
              (kinds as Map).map((kind, ids) => MapEntry(kind.toString(),
                  (ids as List).map((e) => e.toString()).toList()))));
      return _SeenState(
          users, DateTime.tryParse(json['lastRun']?.toString() ?? ''));
    } catch (e) {
      print('NotificationChecker: state unreadable, starting over: $e');
      return _SeenState({}, null);
    }
  }

  Future<void> save() async {
    final file = await _file();
    await file.writeAsString(jsonEncode({
      'lastRun': lastRun?.toIso8601String(),
      'users': _data,
    }));
  }

  /// Returns the ids that are new, and remembers [current] for next time.
  /// Nothing is new on the first check of a category.
  Set<String> diff(
      String userId, String kind, Iterable<String> current, Set<String> known) {
    final ids = current.toSet();
    final seen = _data[userId]?[kind];
    (_data[userId] ??= {})[kind] = ids.toList();
    if (seen == null) return {};
    final seenSet = seen.toSet();
    return ids.where((id) => !seenSet.contains(id) && !known.contains(id)).toSet();
  }
}

/// The notification texts. The background isolate has no BuildContext and
/// no i18n setup, so they are kept here.
class _Strings {
  _Strings(String language) : _hu = language != 'en' && language != 'de';
  final bool _hu;

  String grade(String subject, String value) =>
      _hu ? 'Új jegy: $subject $value' : 'New grade: $subject $value';
  String get absence => _hu ? 'Új hiányzás' : 'New absence';
  String late(int minutes) =>
      _hu ? 'Új késés ($minutes perc)' : 'New late ($minutes min)';
  String message(String author) =>
      _hu ? 'Új üzenet: $author' : 'New message: $author';
  String get cancelled => _hu ? 'Elmarad egy órád' : 'Lesson cancelled';
  String get substitution => _hu ? 'Helyettesítés' : 'Substitution';

  String get grades => _hu ? 'új jegy' : 'new grades';
  String get absences => _hu ? 'új hiányzás' : 'new absences';
  String get messages => _hu ? 'új üzenet' : 'new messages';
  String get lessons => _hu ? 'órarendváltozás' : 'timetable changes';

  static const _daysHu = ['hétfő', 'kedd', 'szerda', 'csütörtök', 'péntek',
    'szombat', 'vasárnap'];
  static const _daysEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday',
    'Friday', 'Saturday', 'Sunday'];

  String lessonAt(String subject, DateTime date, String? index) {
    final day = (_hu ? _daysHu : _daysEn)[date.weekday - 1];
    final d = '${date.month.toString().padLeft(2, '0')}.'
        '${date.day.toString().padLeft(2, '0')}.';
    final i = index == null || index == '+'
        ? ''
        : (_hu ? ', $index. óra' : ', lesson $index');
    return '$subject · $d $day$i';
  }
}

/// Shows the notifications, from the app and from the background isolate.
class LocalNotifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const _channelId = 'kreta_updates';
  static const _channelName = 'KRÉTA';
  static const _channelDescription = 'Új jegyek, hiányzások, üzenetek és '
      'órarendváltozások';

  static Future<void> init() async {
    if (_initialized || kIsWeb || !Platform.isAndroid) return;
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('ic_notification'),
    ));
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
        ));
    _initialized = true;
  }

  static Future<void> show({
    required String id,
    required String title,
    required String body,
    String? who,
  }) async {
    await init();
    if (!_initialized) return;
    await _plugin.show(
      id.hashCode & 0x7fffffff,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          subText: who,
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
    );
  }
}
