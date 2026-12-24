import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "widget_today": "Today",
          "widget_tomorrow": "Tomorrow",
          "widget_now": "Now",
          "widget_next": "Next",
          "widget_break": "Break",
          "widget_no_lessons": "No more lessons",
          "widget_no_lessons_sub": "Enjoy your free time!",
          "widget_no_data": "Open Folio to load your timetable",
          "widget_cancelled": "Cancelled",
          "widget_substitute": "Substitute",
          "widget_last_lesson": "Last lesson of the day",
          "widget_first_lesson": "First lesson",
          "widget_more": "+%d more",
          "widget_min_left": "min left",
        },
        "hu-HU": {
          "widget_today": "Ma",
          "widget_tomorrow": "Holnap",
          "widget_now": "Most",
          "widget_next": "Következő",
          "widget_break": "Szünet",
          "widget_no_lessons": "Nincs több órád",
          "widget_no_lessons_sub": "Élvezd a szabadidőt!",
          "widget_no_data": "Nyisd meg a Foliót az órarend betöltéséhez",
          "widget_cancelled": "Elmarad",
          "widget_substitute": "Helyettesítés",
          "widget_last_lesson": "Ez a nap utolsó órája",
          "widget_first_lesson": "Első óra",
          "widget_more": "+%d további",
          "widget_min_left": "perc van hátra",
        },
        "de-DE": {
          "widget_today": "Heute",
          "widget_tomorrow": "Morgen",
          "widget_now": "Jetzt",
          "widget_next": "Nächste",
          "widget_break": "Pause",
          "widget_no_lessons": "Keine Stunden mehr",
          "widget_no_lessons_sub": "Genieße deine Freizeit!",
          "widget_no_data": "Öffne Folio, um den Stundenplan zu laden",
          "widget_cancelled": "Entfällt",
          "widget_substitute": "Vertretung",
          "widget_last_lesson": "Letzte Stunde des Tages",
          "widget_first_lesson": "Erste Stunde",
          "widget_more": "+%d weitere",
          "widget_min_left": "Min. übrig",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
}
