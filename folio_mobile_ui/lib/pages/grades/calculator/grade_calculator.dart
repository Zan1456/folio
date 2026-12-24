import 'dart:math';

import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio_kreta_api/models/category.dart';
import 'package:folio_kreta_api/models/grade.dart';
import 'package:folio_kreta_api/models/subject.dart';
import 'package:folio_kreta_api/models/teacher.dart';
import 'package:folio_mobile_ui/common/custom_snack_bar.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:folio/ui/widgets/grade/grade_tile.dart';
import 'package:folio_mobile_ui/pages/grades/calculator/grade_calculator_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'grade_calculator.i18n.dart';

class GradeCalculator extends StatefulWidget {
  const GradeCalculator(this.subject, {super.key});

  final GradeSubject? subject;

  /// Height of the open calculator sheet, so the grade list can leave room
  /// for it. 0 when closed.
  static final ValueNotifier<double> sheetHeight = ValueNotifier(0);

  @override
  GradeCalculatorState createState() => GradeCalculatorState();
}

class GradeCalculatorState extends State<GradeCalculator> {
  late GradeCalculatorProvider calculatorProvider;

  static const _weights = [50, 100, 200, 400];

  int newValue = 5;
  int newWeight = 100;

  @override
  void dispose() {
    GradeCalculator.sheetHeight.value = 0;
    super.dispose();
  }

  void _haptic() => performHapticFeedback(
      Provider.of<SettingsProvider>(context, listen: false).vibrate);

  bool _inScope(Grade g) =>
      widget.subject == null || g.subject == widget.subject;

  void _reportHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final h = context.size?.height ?? 0;
      if (h != GradeCalculator.sheetHeight.value) {
        GradeCalculator.sheetHeight.value = h;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    calculatorProvider = Provider.of<GradeCalculatorProvider>(context);
    final scheme = Theme.of(context).colorScheme;
    final text = AppColors.of(context).text;
    // room for the floating navbar
    final bottom = MediaQuery.of(context).padding.bottom + 82;
    final weightIndex = _weights.indexOf(newWeight);

    _reportHeight();

    return Padding(
      padding: EdgeInsets.fromLTRB(20.0, 8.0, 20.0, 12.0 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Grade value
          Row(
            children: List.generate(5, (i) {
              final grade = i + 1;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6.0),
                  child: _GradeButton(
                    value: grade,
                    selected: newValue == grade,
                    onTap: () {
                      _haptic();
                      setState(() => newValue = grade);
                    },
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12.0),

          // Weight, snapping to the common values
          Slider(
            value: weightIndex.toDouble(),
            min: 0,
            max: (_weights.length - 1).toDouble(),
            divisions: _weights.length - 1,
            label: "$newWeight%",
            activeColor: scheme.secondary,
            onChanged: (v) {
              final w = _weights[v.round()];
              if (w == newWeight) return;
              _haptic();
              setState(() => newWeight = w);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _weights
                  .map((w) => Text(
                        "$w%",
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              w == newWeight ? FontWeight.w700 : FontWeight.w500,
                          color: w == newWeight
                              ? scheme.secondary
                              : text.withValues(alpha: 0.5),
                        ),
                      ))
                  .toList(),
            ),
          ),
          const SizedBox(height: 16.0),

          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50.0),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16.0)),
            ),
            onPressed: _addGhost,
            icon: const Icon(Icons.add_rounded),
            label: Text(
              "Add Grade".i18n,
              style:
                  const TextStyle(fontSize: 16.0, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  void _addGhost() {
    _haptic();
    if (calculatorProvider.ghosts.length >= 50) {
      ScaffoldMessenger.of(context).showSnackBar(CustomSnackBar(
          content: Text("limit_reached".i18n), context: context));
      return;
    }

    DateTime date;
    if (calculatorProvider.ghosts.isNotEmpty) {
      final g = List<Grade>.from(calculatorProvider.ghosts)
        ..sort((a, b) => -a.writeDate.compareTo(b.writeDate));
      date = g.first.date.add(const Duration(days: 7));
    } else {
      final g = calculatorProvider.grades
          .where((e) => e.type == GradeType.midYear && _inScope(e))
          .toList()
        ..sort((a, b) => -a.writeDate.compareTo(b.writeDate));
      date = g.isNotEmpty ? g.first.date : DateTime.now();
    }

    calculatorProvider.addGhost(Grade(
      id: _randomId(),
      date: date,
      writeDate: date,
      description: "Ghost Grade".i18n,
      value: GradeValue(newValue, "", "", newWeight),
      teacher: Teacher.fromString("Ghost"),
      type: GradeType.ghost,
      form: "",
      subject: widget.subject ??
          GradeSubject(
            id: _randomId(),
            category: Category(id: _randomId()),
            name: 'All',
          ),
      mode: Category.fromJson({}),
      seenDate: DateTime(0),
      groupId: "",
    ));
  }

  String _randomId() => Random().nextInt(1000000000).toString();
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = gradeColor(context: context, value: value.toDouble());
    return Material(
      color: selected ? color : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14.0),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.0),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 48.0,
          alignment: Alignment.center,
          child: Text(
            value.toString(),
            style: TextStyle(
              fontSize: selected ? 22.0 : 18.0,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : color,
            ),
          ),
        ),
      ),
    );
  }
}
