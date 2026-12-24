import 'package:i18n_extension/i18n_extension.dart';

extension Localization on String {
  static final _t = Translations.byLocale("hu-HU") +
      {
        "en-US": {
          "locked_title": "Folio is locked",
          "locked_subtitle": "Unlock with your fingerprint or screen lock",
          "unlock": "Unlock",
          "unlock_reason": "Unlock Folio",
          "change_reason": "Confirm it's you to change the lock settings",
          "page_locked_title": "This page is locked",
          "protected_title": "Protected data",
          "protected_subtitle": "Unlock with your fingerprint to see your personal data",
        },
        "hu-HU": {
          "locked_title": "A Folio zárolva van",
          "locked_subtitle": "Oldd fel ujjlenyomattal vagy a képernyőzárral",
          "unlock": "Feloldás",
          "unlock_reason": "Folio feloldása",
          "change_reason": "Erősítsd meg, hogy te vagy az, a zárolás módosításához",
          "page_locked_title": "Ez az oldal zárolva van",
          "protected_title": "Védett adatok",
          "protected_subtitle": "Oldd fel ujjlenyomattal a személyes adataid megtekintéséhez",
        },
        "de-DE": {
          "locked_title": "Folio ist gesperrt",
          "locked_subtitle": "Entsperre mit Fingerabdruck oder Displaysperre",
          "unlock": "Entsperren",
          "unlock_reason": "Folio entsperren",
          "change_reason": "Bestätige, dass du es bist, um die Sperre zu ändern",
          "page_locked_title": "Diese Seite ist gesperrt",
          "protected_title": "Geschützte Daten",
          "protected_subtitle": "Entsperre mit Fingerabdruck, um deine persönlichen Daten zu sehen",
        },
      };

  String get i18n => localize(this, _t);
  String fill(List<Object> params) => localizeFill(this, params);
  String plural(int value) => localizePlural(value, this, _t);
  String version(Object modifier) => localizeVersion(modifier, this, _t);
}
