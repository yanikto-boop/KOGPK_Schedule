import 'package:flutter/material.dart';
import 'theme.dart';
import 'api.dart';
import 'winter.dart';
import 'screens/note_sheet.dart';

String _todayIso() {
  final n = DateTime.now();
  return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

const _weekdayShort = {
  'понедельник': 'Пн',
  'вторник': 'Вт',
  'среда': 'Ср',
  'четверг': 'Чт',
  'пятница': 'Пт',
  'суббота': 'Сб',
  'воскресенье': 'Вс',
};

String _chipWeekday(DaySchedule d) {
  final parts = d.title.split(',');
  if (parts.length >= 2) {
    final wd = parts[1].trim().toLowerCase();
    return _weekdayShort[wd] ?? wd;
  }
  return '';
}

String _chipDayNum(DaySchedule d) {
  if (d.date != null) {
    final p = d.date!.split('-');
    if (p.length == 3) return p[2];
  }
  final left = d.title.split(' ');
  return left.isNotEmpty ? left[0] : '';
}

/// Расписание с выбором дня: горизонтальные чипы-даты + один выбранный день.
class ScheduleDayList extends StatefulWidget {
  final ScheduleData data;
  final bool teacherMode;
  final Future<void> Function() onRefresh;
  const ScheduleDayList({
    super.key,
    required this.data,
    required this.onRefresh,
    this.teacherMode = false,
  });

  @override
  State<ScheduleDayList> createState() => _ScheduleDayListState();
}

class _ScheduleDayListState extends State<ScheduleDayList> {
  late int _selected;

  @override
  void initState() {
    super.initState();
    _selected = _defaultIndex();
  }

  @override
  void didUpdateWidget(ScheduleDayList old) {
    super.didUpdateWidget(old);
    if (old.data == widget.data) return;
    // обновили то же расписание — остаёмся на выбранном дне
    final days = old.data.days;
    final date = (old.data.title == widget.data.title &&
            _selected >= 0 &&
            _selected < days.length)
        ? days[_selected].date
        : null;
    final keep =
        date == null ? -1 : widget.data.days.indexWhere((d) => d.date == date);
    _selected = keep >= 0 ? keep : _defaultIndex();
  }

  int _defaultIndex() {
    final days = widget.data.days;
    final today = _todayIso();
    // сегодня, если есть; иначе первый будущий день; иначе 0
    final idxToday = days.indexWhere((d) => d.date == today);
    if (idxToday >= 0) return idxToday;
    final idxFuture =
        days.indexWhere((d) => d.date != null && d.date!.compareTo(today) >= 0);
    return idxFuture >= 0 ? idxFuture : 0;
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.data.days;
    if (days.isEmpty) {
      return _EmptyState(
        icon: Icons.event_busy,
        text: 'Расписание не найдено',
        onRefresh: widget.onRefresh,
      );
    }
    final today = _todayIso();
    final sel = days[_selected.clamp(0, days.length - 1)];
    return Column(
      children: [
        SizedBox(
          height: 66,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            itemCount: days.length,
            itemBuilder: (_, i) {
              final d = days[i];
              final isSel = i == _selected;
              final isToday = d.date == today;
              final hasLessons =
                  d.lessons.any((l) => l.subgroups.isNotEmpty);
              return GestureDetector(
                onTap: () => setState(() => _selected = i),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                  child: SnowCap(
                    seed: i + 40,
                    depth: 4,
                    drip: 1,
                    child: Container(
                  width: 50,
                  decoration: BoxDecoration(
                    color: isSel ? AppColors.primary : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: isToday && !isSel
                            ? AppColors.primary
                            : AppColors.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(_chipWeekday(d),
                          style: TextStyle(
                              height: 1.1,
                              fontSize: 11,
                              color: isSel ? Colors.white70 : AppColors.textDim)),
                      const SizedBox(height: 1),
                      Text(_chipDayNum(d),
                          style: TextStyle(
                              height: 1.15,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: isSel ? Colors.white : AppColors.text)),
                      const SizedBox(height: 3),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasLessons
                              ? (isSel ? Colors.white : AppColors.primary)
                              : Colors.transparent,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            backgroundColor: AppColors.surface,
            onRefresh: widget.onRefresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
              children: [
                _DayCard(
                    day: sel,
                    isToday: sel.date == today,
                    teacherMode: widget.teacherMode),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  final DaySchedule day;
  final bool isToday;
  final bool teacherMode;
  const _DayCard(
      {required this.day, required this.isToday, required this.teacherMode});

  @override
  Widget build(BuildContext context) {
    final lessons = day.lessons.where((l) => l.subgroups.isNotEmpty).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Row(
              children: [
                Text(
                  _capitalize(day.title),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isToday ? AppColors.primary : AppColors.text,
                  ),
                ),
                if (isToday) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('сегодня',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600)),
                  ),
                ],
              ],
            ),
          ),
          if (lessons.isEmpty)
            _noLessons()
          else
            for (final (i, l) in lessons.indexed)
              _LessonTile(
                  lesson: l,
                  date: day.date,
                  seed: i + 1,
                  teacherMode: teacherMode),
        ],
      ),
    );
  }

  Widget _noLessons() => SnowCap(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Text('Нет пар 🎉',
              style: TextStyle(color: AppColors.textDim)),
        ),
      );
}

class _LessonTile extends StatelessWidget {
  final Lesson lesson;
  final String? date;
  final int seed;
  final bool teacherMode;
  const _LessonTile(
      {required this.lesson,
      required this.date,
      required this.seed,
      required this.teacherMode});

  @override
  Widget build(BuildContext context) {
    // у подгрупп бывают разные предметы — у каждого своя заметка
    final subjects = <String>{};
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SnowCap(
        seed: seed,
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () =>
                editNote(context, date, lesson.subgroups.first.subject),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(lesson.num,
                        style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(lesson.time,
                                  style: TextStyle(
                                      color: AppColors.textDim, fontSize: 12)),
                            ),
                            // подсказка: по нажатию можно оставить заметку
                            Icon(Icons.edit_note,
                                size: 18,
                                color:
                                    AppColors.textDim.withValues(alpha: 0.7)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        for (final s in lesson.subgroups)
                          subjects.add(s.subject)
                              ? _subgroup(context, s, note: true)
                              : _subgroup(context, s, note: false),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _subgroup(BuildContext context, Subgroup s, {required bool note}) {
    final body = Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.subject,
              style: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 14.5, height: 1.25)),
          const SizedBox(height: 2),
          Wrap(
            spacing: 12,
            runSpacing: 2,
            children: [
              if (s.room.isNotEmpty)
                _meta(Icons.meeting_room_outlined, s.room),
              // у группы пустая group, у препода пустой teacher, у кабинета есть оба
              if (s.group.isNotEmpty)
                _meta(Icons.groups_outlined, s.group),
              if (s.teacher.isNotEmpty)
                _meta(Icons.person_outline, s.teacher),
            ],
          ),
          if (note) NoteLine(date: date, subject: s.subject),
        ],
      ),
    );
    if (lesson.subgroups.length == 1) return body;
    return InkWell(
        onTap: () => editNote(context, date, s.subject), child: body);
  }

  Widget _meta(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textDim),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Text(text,
                style: TextStyle(color: AppColors.textDim, fontSize: 12.5)),
          ),
        ],
      );
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final Future<void> Function() onRefresh;
  const _EmptyState(
      {required this.icon, required this.text, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: onRefresh,
      child: ListView(
        children: [
          const SizedBox(height: 120),
          Icon(icon, size: 56, color: AppColors.textDim),
          const SizedBox(height: 12),
          Center(
              child: Text(text,
                  style: TextStyle(color: AppColors.textDim))),
        ],
      ),
    );
  }
}

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Универсальный индикатор загрузки/ошибки.
class StatusView extends StatelessWidget {
  final String message;
  final bool isError;
  final VoidCallback? onRetry;
  const StatusView(
      {super.key, required this.message, this.isError = false, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isError ? Icons.cloud_off : Icons.hourglass_empty,
              size: 48, color: AppColors.textDim),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textDim)),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Повторить')),
          ],
        ],
      ),
    );
  }
}
