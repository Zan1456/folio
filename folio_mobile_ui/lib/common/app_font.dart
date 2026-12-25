import 'package:flutter/widgets.dart';

/// Returns a [TextStyle] in a bundled font family. Replaces
/// `GoogleFonts.getFont(...)` / `GoogleFonts.<font>(...)`: the fonts ship with
/// the app (see folio/fonts), so there is no runtime download.
///
/// An empty [family] falls back to Montserrat, the app's default.
TextStyle appFont(
  String family, {
  TextStyle? textStyle,
  double? fontSize,
  FontWeight? fontWeight,
  Color? color,
}) {
  final base = textStyle ?? const TextStyle();
  return base.copyWith(
    fontFamily: family.isEmpty ? 'Montserrat' : family,
    fontSize: fontSize ?? base.fontSize,
    fontWeight: fontWeight ?? base.fontWeight,
    color: color ?? base.color,
  );
}
