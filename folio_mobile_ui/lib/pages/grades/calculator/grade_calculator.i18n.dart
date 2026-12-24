import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "Grades": "Grades",
          "Ghost Grade": "Ghost Grade",
          "Grade Calculator": "Average calculator",
          "Add Grade": "Add Grade",
          "limit_reached": "You cannot add more Ghost Grades.",
          "all_subjects": "All subjects",
          "grade": "Grade",
          "weight": "Weight",
          "added_grades": "Added grades (%s)",
          "clear": "Clear",
        },
        "hu-HU": {
          "Grades": "Jegyek",
          "Ghost Grade": "Szellem jegy",
          "Grade Calculator": "Átlag számoló",
          "Add Grade": "Hozzáadás",
          "limit_reached": "Nem adhatsz hozzá több jegyet.",
          "all_subjects": "Összes tantárgy",
          "grade": "Jegy",
          "weight": "Súly",
          "added_grades": "Hozzáadott jegyek (%s)",
          "clear": "Törlés",
        },
        "de-DE": {
          "Grades": "Noten",
          "Ghost Grade": "Geist Noten",
          "Grade Calculator": "Mittelwert-Rechner",
          "Add Grade": "Hinzufügen",
          "limit_reached": "Sie können keine weiteren Noten hinzufügen.",
          "all_subjects": "Alle Fächer",
          "grade": "Note",
          "weight": "Gewichtung",
          "added_grades": "Hinzugefügte Noten (%s)",
          "clear": "Löschen",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}

