// import 'package:folio_mobile_ui/pages/absences/absences_page.dart';
import 'package:folio_mobile_ui/pages/absences/absences_page.dart';
import 'package:folio_mobile_ui/pages/grades/grades_page.dart';
import 'package:folio_mobile_ui/pages/home/home_page.dart';
import 'package:folio_mobile_ui/pages/messages/messages_page.dart';
import 'package:folio_mobile_ui/pages/notes/notes_page.dart';
// import 'package:folio_mobile_ui/pages/messages/messages_page.dart';
import 'package:folio_mobile_ui/pages/timetable/timetable_page.dart';
import 'package:flutter/material.dart';
import 'package:folio/ui/app_lock.dart';
import 'package:animations/animations.dart';

Route navigationRouteHandler(RouteSettings settings) {
  final route = _pageRoute(settings);
  final name = settings.name ?? "home";
  return navigationPageRoute(
      (context) => AppLockPageGate(page: name, child: route(context)));
}

Widget Function(BuildContext) _pageRoute(RouteSettings settings) {
  switch (settings.name) {
    case "home":
      return (context) => const HomePage();
    case "grades":
      return (context) => const GradesPage();
    case "timetable":
      return (context) => const TimetablePage();
    case "notes":
      return (context) => const NotesPage();
    case "absences":
      return (context) => const AbsencesPage();
    case "messages":
      return (context) => const MessagesPage();
    // case "absences":
    //   return (context) => const AbsencesPage();
    default:
      return (context) => const HomePage();
  }
}

Route navigationPageRoute(Widget Function(BuildContext) builder) {
  return PageRouteBuilder(
    pageBuilder: (context, _, __) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeThroughTransition(
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        child: child,
      );
    },
  );
}
