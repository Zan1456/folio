import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "timetable": "Timetable",
          "empty": "No school this week!",
          "week": "Week",
          "error": "Failed to fetch timetable!",
          "empty_timetable": "Timetable is empty!",
          "break": "Break",
          "full_screen_timetable": "Full Screen Timetable",
          "show_breaks": "Show Breaks",
          "show_exams_homework": "Exams and Homework",
          "modified_times": "Changed times",
        },
        "hu-HU": {
          "timetable": "Órarend",
          "empty": "Ezen a héten nincs iskola.",
          "week": "hét",
          "error": "Nem sikerült lekérni az órarendet!",
          "empty_timetable": "Az órarend üres!",
          "break": "Szünet",
          "full_screen_timetable": "Teljes képernyős órarend",
          "show_breaks": "Szünetek megjelenítése",
          "show_exams_homework": "Dolgozatok és házik",
          "modified_times": "Módosított időpontok",
        },
        "de-DE": {
          "timetable": "Zeitplan",
          "empty": "Keine Schule diese Woche.",
          "week": "Woche",
          "error": "Der Fahrplan konnte nicht abgerufen werden!",
          "empty_timetable": "Der Zeitplan ist blank!",
          "break": "Pause",
          "full_screen_timetable": "Vollbildfahrplan",
          "show_breaks": "Pausen anzeigen",
          "show_exams_homework": "Referate und Hausaufgaben",
          "modified_times": "Geänderte Zeiten",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}

