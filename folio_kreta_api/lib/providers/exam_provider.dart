import 'package:folio/api/providers/user_provider.dart';
import 'package:folio/api/providers/database_provider.dart';
import 'package:folio/models/user.dart';
import 'package:folio_kreta_api/client/api.dart';
import 'package:folio_kreta_api/client/client.dart';
import 'package:folio_kreta_api/demo/demo_data.dart';
import 'package:folio_kreta_api/models/exam.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ExamProvider with ChangeNotifier {
  late List<Exam> _exams;
  // created by the user, stored only on the device
  List<Exam> _customExams = [];
  late BuildContext _context;
  List<Exam> get exams => [..._exams, ..._customExams];
  List<Exam> get customExams => _customExams;

  ExamProvider({
    List<Exam> initialExams = const [],
    required BuildContext context,
  }) {
    _exams = List.castFrom(initialExams);
    _context = context;

    if (_exams.isEmpty) {
      restore();
    } else {
      restoreCustom();
    }
  }

  Future<void> restoreCustom() async {
    String? userId = Provider.of<UserProvider>(_context, listen: false).id;
    if (userId == null) return;

    _customExams = await Provider.of<DatabaseProvider>(_context, listen: false)
        .userQuery
        .getCustomExams(userId: userId);
    notifyListeners();
  }

  List<Exam> customForLesson(Lesson lesson) =>
      _customExams.where((e) => e.isForLesson(lesson)).toList();

  Future<void> addCustom(Exam exam) async {
    _customExams.add(exam);
    await _storeCustom();
  }

  Future<void> removeCustom(String id) async {
    _customExams.removeWhere((e) => e.id == id);
    await _storeCustom();
  }

  Future<void> _storeCustom() async {
    String? userId = Provider.of<UserProvider>(_context, listen: false).id;
    if (userId == null) return;

    await Provider.of<DatabaseProvider>(_context, listen: false)
        .userStore
        .storeCustomExams(_customExams, userId: userId);
    await convertBySettings();
  }

  Future<void> restore() async {
    String? userId = Provider.of<UserProvider>(_context, listen: false).id;

    // Load exams from the database
    if (userId != null) {
      var dbExams = await Provider.of<DatabaseProvider>(_context, listen: false)
          .userQuery
          .getExams(userId: userId);
      _exams = dbExams;
      _customExams = await Provider.of<DatabaseProvider>(_context, listen: false)
          .userQuery
          .getCustomExams(userId: userId);
      notifyListeners();
      await convertBySettings();
    }
  }

  // for renamed subjects
  Future<void> convertBySettings() async {
    final database = Provider.of<DatabaseProvider>(_context, listen: false);
    Map<String, String> renamedSubjects =
        (await database.query.getSettings(database)).renamedSubjectsEnabled
            ? await database.userQuery.renamedSubjects(
                userId:
                    // ignore: use_build_context_synchronously
                    Provider.of<UserProvider>(_context, listen: false).user!.id)
            : {};
    Map<String, String> renamedTeachers =
        (await database.query.getSettings(database)).renamedTeachersEnabled
            ? await database.userQuery.renamedTeachers(
                userId:
                    // ignore: use_build_context_synchronously
                    Provider.of<UserProvider>(_context, listen: false).user!.id)
            : {};

    for (Exam exam in exams) {
      exam.subject.renamedTo =
          renamedSubjects.isNotEmpty ? renamedSubjects[exam.subject.id] : null;
      exam.teacher.renamedTo =
          renamedTeachers.isNotEmpty ? renamedTeachers[exam.teacher.id] : null;
    }

    notifyListeners();
  }

  // Fetches Exams from the Kreta API then stores them in the database
  Future<void> fetch() async {
    User? user = Provider.of<UserProvider>(_context, listen: false).user;
    if (user == null) throw "Cannot fetch Exams for User null";

    if (DemoData.isDemo(user.id)) {
      await store(DemoData.exams);
      return;
    }

    String iss = user.instituteCode;

    List? examsJson = await Provider.of<KretaClient>(_context, listen: false)
        .getAPI(KretaAPI.exams(iss));
    if (examsJson == null) throw "Cannot fetch Exams for User ${user.id}";
    List<Exam> exams = examsJson.map((e) => Exam.fromJson(e)).toList();

    if (exams.isNotEmpty || _exams.isNotEmpty) await store(exams);
  }

  // Stores Exams in the database
  Future<void> store(List<Exam> exams) async {
    User? user = Provider.of<UserProvider>(_context, listen: false).user;
    if (user == null) throw "Cannot store Exams for User null";
    String userId = user.id;

    await Provider.of<DatabaseProvider>(_context, listen: false)
        .userStore
        .storeExams(exams, userId: userId);
    _exams = exams;
    notifyListeners();
    await convertBySettings();
  }
}
