import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "add_exam": "Add exam",
          "add_homework": "Add homework",
          "exam_type": "Type",
          "exam_topic": "Topic (optional)",
          "homework_text": "What's the homework?",
          "type_test": "Test",
          "type_final": "Final test",
          "type_quiz": "Quiz",
          "type_oral": "Oral exam",
          "type_project": "Project",
          "type_other": "Other",
          "save": "Save",
          "due_at_lesson": "Due at this lesson",
          "own": "Added by you",
          "delete": "Delete",
        },
        "hu-HU": {
          "add_exam": "Dolgozat hozzáadása",
          "add_homework": "Házi hozzáadása",
          "exam_type": "Típus",
          "exam_topic": "Téma (nem kötelező)",
          "homework_text": "Mi a házi feladat?",
          "type_test": "Dolgozat",
          "type_final": "Témazáró",
          "type_quiz": "Röpdolgozat",
          "type_oral": "Felelés",
          "type_project": "Beadandó",
          "type_other": "Egyéb",
          "save": "Mentés",
          "due_at_lesson": "Erre az órára kell elkészíteni",
          "own": "Saját bejegyzés",
          "delete": "Törlés",
        },
        "de-DE": {
          "add_exam": "Prüfung hinzufügen",
          "add_homework": "Hausaufgabe hinzufügen",
          "exam_type": "Art",
          "exam_topic": "Thema (optional)",
          "homework_text": "Was ist die Hausaufgabe?",
          "type_test": "Test",
          "type_final": "Abschlusstest",
          "type_quiz": "Kurztest",
          "type_oral": "Mündliche Prüfung",
          "type_project": "Projekt",
          "type_other": "Sonstiges",
          "save": "Speichern",
          "due_at_lesson": "Fällig zu dieser Stunde",
          "own": "Von dir hinzugefügt",
          "delete": "Löschen",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}
