import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "Room": "Room",
          "Description": "Description",
          "Lesson Number": "Lesson Number",
          "Group": "Group",
          "edit_lesson": "Edit Lesson",
          "l_desc": "Description...",
          "done": "Done",
          "cancel": "Cancel",
          "year_index": "Lesson Number",
          "edit_time": "Edit time",
          "add_exam": "Add exam",
          "add_homework": "Add homework",
        },
        "hu-HU": {
          "Room": "Terem",
          "Description": "Leírás",
          "Lesson Number": "Éves óraszám",
          "Group": "Csoport",
          "edit_lesson": "Óra szerkesztése",
          "l_desc": "Leírás...",
          "done": "Kész",
          "cancel": "Mégse",
          "year_index": "Éves óraszám",
          "edit_time": "Időpont módosítása",
          "add_exam": "Dolgozat hozzáadása",
          "add_homework": "Házi feladat hozzáadása",
        },
        "de-DE": {
          "Room": "Raum",
          "Description": "Bezeichnung",
          "Lesson Number": "Ordinalzahl",
          "Group": "Gruppe",
          "edit_lesson": "Lektion bearbeiten",
          "l_desc": "Beschreibung...",
          "done": "Erledigt",
          "cancel": "Abbrechen",
          "year_index": "Ordinalzahl",
          "edit_time": "Zeit bearbeiten",
          "add_exam": "Prüfung hinzufügen",
          "add_homework": "Hausaufgabe hinzufügen",
        }
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}

