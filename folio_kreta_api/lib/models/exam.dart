import 'package:folio_kreta_api/models/subject.dart';

import 'category.dart';
import 'lesson.dart';
import 'teacher.dart';

class Exam {
  Map? json;
  DateTime date;
  DateTime writeDate;
  Category? mode;
  // int? subjectIndex;
  // String subjectName;
  GradeSubject subject;
  Teacher teacher;
  String description;
  String group;
  String id;

  Exam({
    required this.id,
    required this.date,
    required this.writeDate,
    this.mode,
    // this.subjectIndex,
    // required this.subjectName,
    required this.subject,
    required this.teacher,
    required this.description,
    required this.group,
    this.json,
  });

  /// Exam added by the user to [lesson], stored only on the device
  factory Exam.custom({
    required String id,
    required Lesson lesson,
    required String mode,
    required String description,
  }) =>
      Exam.fromJson({
        "Uid": id,
        "BejelentesDatuma": DateTime.now().toUtc().toIso8601String(),
        "Datum": lesson.date.toUtc().toIso8601String(),
        "Modja": {"Uid": "folio_custom", "Nev": mode, "Leiras": mode},
        "Tantargy": lesson.subjectJson,
        "RogzitoTanarNeve": "",
        "Temaja": description,
        "folio_custom": true,
        "folio_lesson": lesson.slotKey,
      });

  bool get isCustom => json?["folio_custom"] == true;

  /// Whether this user created exam belongs to [lesson]
  bool isForLesson(Lesson lesson) =>
      isCustom &&
      json?["folio_lesson"] == lesson.slotKey &&
      subject.id == lesson.subject.id &&
      writeDate.year == lesson.date.year &&
      writeDate.month == lesson.date.month &&
      writeDate.day == lesson.date.day;

  factory Exam.fromJson(Map json) {
    return Exam(
      id: json["Uid"] ?? "",
      date: json["BejelentesDatuma"] != null
          ? DateTime.parse(json["BejelentesDatuma"]).toLocal()
          : DateTime(0),
      writeDate: json["Datum"] != null
          ? DateTime.parse(json["Datum"]).toLocal()
          : DateTime(0),
      mode: json["Modja"] != null ? Category.fromJson(json["Modja"]) : null,
      // subjectIndex: json["OrarendiOraOraszama"],
      // subjectName: json["TantargyNeve"] ?? "",
      subject: GradeSubject.fromJson(json["Tantargy"] ?? {}),
      teacher: Teacher.fromString((json["RogzitoTanarNeve"] ?? "").trim()),
      description: (json["Temaja"] ?? "").trim(),
      group: json["OsztalyCsoport"] != null
          ? json["OsztalyCsoport"]["Uid"] ?? ""
          : "",
      json: json,
    );
  }
}
