import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api.dart';
import '../theme.dart';
import '../widgets.dart';
import '../services/widget_service.dart';
import '../errors.dart';
import '../services/profile.dart';
import '../services/favorites.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  List<GroupRef> _groups = [];
  String? _selected;
  String? _teacher; // режим преподавателя: показываем его пары, а не группы
  ScheduleData? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Profile.changed.addListener(_init);
    _init();
  }

  @override
  void dispose() {
    Profile.changed.removeListener(_init);
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
      _data = null;
    });
    try {
      _teacher = await Profile.teacher();
      if (_teacher != null) {
        await _load();
        return;
      }
      final groups = await Api.groups();
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('group');
      _groups = groups;
      _selected = (saved != null && groups.any((g) => g.name == saved))
          ? saved
          : null;
      if (_selected != null) {
        await _load();
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _load() async {
    final teacher = _teacher;
    if (_selected == null && teacher == null) return;
    // потянули вниз при уже показанном расписании — список не прячем
    final refresh = _data != null;
    setState(() {
      _loading = !refresh;
      _error = null;
    });
    try {
      final data = teacher != null
          ? await Api.teacher(teacher)
          : (await Api.schedule(_selected!))
              .forSubgroup(await Profile.subgroup());
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
      // обновляем виджеты на главном экране (не блокируем UI)
      WidgetService.update(
              data, teacher != null ? Profile.short(teacher) : _selected!,
              fresh: !Api.offline.value)
          .catchError((_) {});
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(e);
        _loading = false;
      });
      if (refresh) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Не удалось обновить. ${friendlyError(e).split('\n').first}')));
      }
    }
  }

  Future<void> _pickGroup() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _GroupPicker(groups: _groups, selected: _selected),
    );
    if (picked != null && picked != _selected) {
      // оповещает все вкладки (Главную тоже) — эта перезагрузится через _init
      await Profile.setGroup(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Расписание'),
        actions: [
          if (_teacher != null || _selected != null)
            ValueListenableBuilder<List<FavItem>>(
              valueListenable: FavoritesService.items,
              builder: (_, __, ___) {
                final isT = _teacher != null;
                final key = isT ? _teacher! : _selected!;
                final fav = FavoritesService.isFav(isT, key);
                return IconButton(
                  tooltip: fav ? 'Убрать из избранного' : 'В избранное',
                  icon: Icon(
                    fav ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: fav ? AppColors.yellow : null,
                  ),
                  onPressed: () => FavoritesService.toggle(isT, key),
                );
              },
            ),
          if (_teacher != null)
            TextButton.icon(
              onPressed: () async {
                final t = await Profile.pickTeacher(context);
                if (t != null) await Profile.setTeacher(t);
              },
              icon: const Icon(Icons.person, size: 18),
              label: Text(Profile.short(_teacher!),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            )
          else if (_selected != null)
            TextButton.icon(
              onPressed: _pickGroup,
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: Text(_selected!,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: Column(
        children: [
          _favBar(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _favBar() {
    return ValueListenableBuilder<List<FavItem>>(
      valueListenable: FavoritesService.items,
      builder: (_, list, __) {
        if (list.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final f = list[i];
              final active = f.isTeacher
                  ? _teacher == f.name
                  : (_teacher == null && _selected == f.name);
              return ChoiceChip(
                label: Text('${f.isTeacher ? '👩‍🏫 ' : ''}${f.label}'),
                selected: active,
                onSelected: (_) async {
                  if (f.isTeacher) {
                    await Profile.setTeacher(f.name);
                  } else {
                    await Profile.setTeacher(null);
                    await Profile.setGroup(f.name);
                  }
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _body() {
    if (_loading) {
      return const StatusView(message: 'Загрузка…');
    }
    if (_error != null && _data == null) {
      return StatusView(message: _error!, isError: true, onRetry: _selected == null ? _init : _load);
    }
    if (_teacher != null) {
      return ScheduleDayList(data: _data!, onRefresh: _load, teacherMode: true);
    }
    if (_selected == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_month, size: 64, color: AppColors.textDim),
            const SizedBox(height: 16),
            const Text('Выбери свою группу',
                style: TextStyle(fontSize: 16, color: AppColors.textDim)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _pickGroup,
              icon: const Icon(Icons.list),
              label: const Text('Выбрать группу'),
            ),
          ],
        ),
      );
    }
    return ScheduleDayList(data: _data!, onRefresh: _load);
  }
}

class _GroupPicker extends StatefulWidget {
  final List<GroupRef> groups;
  final String? selected;
  const _GroupPicker({required this.groups, this.selected});
  @override
  State<_GroupPicker> createState() => _GroupPickerState();
}

class _GroupPickerState extends State<_GroupPicker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final filtered = widget.groups
        .where((g) => g.name.toLowerCase().contains(_q.toLowerCase()))
        .toList();
    return Padding(
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 16,
          right: 16,
          top: 12),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: 'Поиск группы…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: AppColors.surface2,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                childAspectRatio: 2.4,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: filtered.map((g) {
                  final sel = g.name == widget.selected;
                  return InkWell(
                    onTap: () => Navigator.pop(context, g.name),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel
                            ? AppColors.primary.withValues(alpha: 0.2)
                            : AppColors.surface2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: sel ? AppColors.primary : AppColors.border),
                      ),
                      child: Text(g.name,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: sel ? AppColors.primary : AppColors.text)),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
