import 'package:folio_kreta_api/models/grade.dart';

class AverageHelper {
  static double averageEvals(List<Grade> grades, {bool finalAvg = false}) {
    double average = 0.0;

    List<String> ignoreInFinal = ["5,SzorgalomErtek", "4,MagatartasErtek"];

    final List<Grade> evalGrades = finalAvg
        ? grades
            .where((e) =>
                (e.value.value != 0) &&
                (!ignoreInFinal.contains(e.gradeType?.id)))
            .toList()
        : grades;

    for (var e in evalGrades) {
      average += e.value.value * ((finalAvg ? 100 : e.value.weight) / 100);
    }

    average = average /
        evalGrades
            .map((e) => (finalAvg ? 100 : e.value.weight) / 100)
            .fold(0.0, (a, b) => a + b);

    return average.isNaN ? 0.0 : average;
  }
}
