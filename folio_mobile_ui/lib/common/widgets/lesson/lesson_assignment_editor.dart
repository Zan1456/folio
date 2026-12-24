import 'package:flutter/material.dart';
import 'package:folio/models/settings.dart';
import 'package:folio/theme/colors/colors.dart';
import 'package:folio/utils/format.dart';
import 'package:folio_kreta_api/models/exam.dart';
import 'package:folio_kreta_api/models/homework.dart';
import 'package:folio_kreta_api/models/lesson.dart';
import 'package:folio_kreta_api/providers/exam_provider.dart';
import 'package:folio_kreta_api/providers/homework_provider.dart';
import 'package:folio_mobile_ui/common/bottom_sheet_menu/rounded_bottom_sheet.dart';
import 'package:folio_mobile_ui/common/haptic.dart';
import 'package:i18n_extension/i18n_extension.dart' show I18n;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import 'lesson_assignment_editor.i18n.dart';

enum LessonAssignmentType { exam, homework }

/// Bottom sheet for adding a user created exam or homework to a lesson.
class LessonAssignmentEditor extends StatefulWidget {
  const LessonAssignmentEditor._({required this.lesson, required this.type});

  final Lesson lesson;
  final LessonAssignmentType type;

  static Future<void> show(BuildContext context,
          {required Lesson lesson, required LessonAssignmentType type}) =>
      showRoundedModalBottomSheet(context,
          child: LessonAssignmentEditor._(lesson: lesson, type: type));

  @override
  State<LessonAssignmentEditor> createState() => _LessonAssignmentEditorState();
}

class _LessonAssignmentEditorState extends State<LessonAssignmentEditor> {
  static const _examTypes = [
    "type_test",
    "type_final",
    "type_quiz",
    "type_oral",
    "type_project",
    "type_other",
  ];

  final _text = TextEditingController();
  String _examType = _examTypes.first;
  bool _saving = false;

  bool get _isExam => widget.type == LessonAssignmentType.exam;

  bool get _canSave =>
      !_saving && (_isExam || _text.text.trim().isNotEmpty);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    performHapticFeedback(
        Provider.of<SettingsProvider>(context, listen: false).vibrate);
    setState(() => _saving = true);

    final id = "folio-${const Uuid().v4()}";
    if (_isExam) {
      await Provider.of<ExamProvider>(context, listen: false).addCustom(
        Exam.custom(
          id: id,
          lesson: widget.lesson,
          mode: _examType.i18n,
          description: _text.text.trim(),
        ),
      );
    } else {
      await Provider.of<HomeworkProvider>(context, listen: false).addCustom(
        Homework.custom(
          id: id,
          lesson: widget.lesson,
          content: _text.text.trim(),
        ),
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = AppColors.of(context).text;
    final lesson = widget.lesson;
    final subject = (lesson.subject.renamedTo ?? lesson.subject.name).capital();
    final date = DateFormat("MMMM d., EEEE", I18n.of(context).locale.toString())
        .format(lesson.date)
        .capital();
    final index =
        int.tryParse(lesson.lessonIndex) != null ? "${lesson.lessonIndex}. · " : "";

    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20.0, 12.0, 20.0, 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10.0),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                  child: Icon(
                    _isExam
                        ? Icons.assignment_rounded
                        : Icons.home_work_rounded,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isExam ? "add_exam".i18n : "add_homework".i18n,
                        style: TextStyle(
                          fontSize: 20.0,
                          fontWeight: FontWeight.w700,
                          color: text,
                        ),
                      ),
                      Text(
                        "$index$subject · $date",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.0,
                          fontWeight: FontWeight.w500,
                          color: text.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18.0),

            if (_isExam) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
                child: Text(
                  "exam_type".i18n,
                  style: TextStyle(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w700,
                    color: text.withValues(alpha: 0.6),
                  ),
                ),
              ),
              Wrap(
                spacing: 6.0,
                runSpacing: 6.0,
                children: _examTypes
                    .map((t) => ChoiceChip(
                          label: Text(t.i18n),
                          selected: _examType == t,
                          showCheckmark: false,
                          onSelected: (_) {
                            performHapticFeedback(
                                Provider.of<SettingsProvider>(context,
                                        listen: false)
                                    .vibrate);
                            setState(() => _examType = t);
                          },
                        ))
                    .toList(),
              ),
              const SizedBox(height: 14.0),
            ],

            TextField(
              controller: _text,
              autofocus: !_isExam,
              minLines: _isExam ? 1 : 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: _isExam ? "exam_topic".i18n : "homework_text".i18n,
                filled: true,
                fillColor: theme.colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16.0),
                  borderSide: BorderSide.none,
                ),
              ),
            ),

            if (!_isExam)
              Padding(
                padding: const EdgeInsets.only(left: 4.0, top: 8.0),
                child: Row(
                  children: [
                    Icon(Icons.event_rounded,
                        size: 16.0, color: text.withValues(alpha: 0.6)),
                    const SizedBox(width: 6.0),
                    Text(
                      "due_at_lesson".i18n,
                      style: TextStyle(
                        fontSize: 13.0,
                        color: text.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16.0),

            FilledButton(
              onPressed: _canSave ? _save : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50.0),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16.0)),
              ),
              child: Text("save".i18n,
                  style: const TextStyle(
                      fontSize: 16.0, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Delete button shown in exam/homework popups for user created entries.
class CustomAssignmentDeleteButton extends StatelessWidget {
  const CustomAssignmentDeleteButton({super.key, required this.onDelete});

  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12.0),
      child: Row(
        children: [
          Icon(Icons.person_rounded,
              size: 16.0,
              color: AppColors.of(context).text.withValues(alpha: 0.6)),
          const SizedBox(width: 6.0),
          Expanded(
            child: Text(
              "own".i18n,
              style: TextStyle(
                fontSize: 13.0,
                fontWeight: FontWeight.w500,
                color: AppColors.of(context).text.withValues(alpha: 0.6),
              ),
            ),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
                foregroundColor: AppColors.of(context).red),
            onPressed: () async {
              await onDelete();
              if (context.mounted) Navigator.of(context).pop();
            },
            icon: const Icon(Icons.delete_outline_rounded, size: 18.0),
            label: Text("delete".i18n),
          ),
        ],
      ),
    );
  }
}
