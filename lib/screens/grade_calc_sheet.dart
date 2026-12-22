import 'package:flutter/material.dart';
import '../api.dart';
import '../services/grade_calc.dart';
import '../theme.dart';

Future<void> showGradeCalc(BuildContext context, SubjectGrades subject) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => GradeCalcSheet(subject: subject),
    );

/// Оценки предмета числами («5/4» — это две оценки).
List<int> subjectGrades(SubjectGrades s) =>
    [for (final e in s.entries) ...JournalData.gradesIn(e.grade)];

class GradeCalcSheet extends StatefulWidget {
  final SubjectGrades subject;
  const GradeCalcSheet({super.key, required this.subject});
  @override
  State<GradeCalcSheet> createState() => _GradeCalcSheetState();
}

class _GradeCalcSheetState extends State<GradeCalcSheet> {
  late final List<int> _real = subjectGrades(widget.subject);
  final List<int> _extra = []; // «а если получу…»
  int? _target;

  static String _num(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final all = [..._real, ..._extra];
    final sum = all.fold(0, (a, b) => a + b);
    final n = all.length;
    final target = _target ??= GradeCalc.nextTarget(
        _real.fold(0, (a, b) => a + b), _real.length);
    final mark = (target + 5) ~/ 10; // 45 → «5»
    final reached = n > 0 && 10 * sum >= target * n;
    final dim = TextStyle(color: AppColors.textDim, fontSize: 12.5);

    final lines = <String>[];
    if (n == 0) {
      lines.add('Оценок пока нет');
    } else if (reached) {
      for (final g in const [4, 3, 2]) {
        final s = GradeCalc.spare(sum, n, g, target);
        if (s != null && s > 0) {
          lines.add('Запас: ещё ${GradeCalc.count(s, g)}');
        }
      }
      if (lines.isEmpty) lines.add('Впритык: ниже $mark — и цель уйдёт');
    } else {
      for (final g in const [5, 4]) {
        final k = GradeCalc.needed(sum, n, g, target);
        if (k != null) lines.add(GradeCalc.need(k, g));
      }
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.subject.subject,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(n == 0 ? '—' : _num(sum / n),
                    style: const TextStyle(
                        fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      _extra.isEmpty
                          ? 'средний сейчас'
                          : 'если получить ${_extra.join(', ')}',
                      style: dim),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                for (final (t, label) in const [
                  (25, 'на 3 (2,5)'),
                  (35, 'на 4 (3,5)'),
                  (45, 'на 5 (4,5)'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: target == t,
                    onSelected: (_) => setState(() => _target = t),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (reached)
                    Text('Выходит $mark ✅',
                        style: TextStyle(
                            color: AppColors.green,
                            fontWeight: FontWeight.w700,
                            fontSize: 17)),
                  for (var i = 0; i < lines.length; i++) ...[
                    if (i > 0 && !reached) Text('или', style: dim),
                    Text(lines[i],
                        style: TextStyle(
                            fontSize: reached ? 14 : 17,
                            fontWeight: reached
                                ? FontWeight.w500
                                : FontWeight.w700)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text('Примерить оценку', style: dim),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final g in const [5, 4, 3, 2])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(52, 40),
                          padding: EdgeInsets.zero),
                      onPressed: () => setState(() => _extra.add(g)),
                      child: Text('+$g'),
                    ),
                  ),
                const Spacer(),
                if (_extra.isNotEmpty)
                  TextButton(
                      onPressed: () => setState(_extra.clear),
                      child: const Text('Сброс')),
              ],
            ),
            const SizedBox(height: 8),
            Text('Преподаватель может считать итог по-своему.', style: dim),
          ],
        ),
      ),
    );
  }
}
