import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import '../services/update_flow.dart';
import '../services/update_service.dart';
import '../services/native.dart';
import 'admin_screen.dart';
import 'transport_screen.dart';
import 'support_screen.dart';
import 'changes_screen.dart';
import 'rooms_screen.dart';
import '../services/notif_service.dart';
import '../services/profile.dart';
import '../games/games_screen.dart';
import '../services/exact_alarm_prompt.dart';
import '../services/widget_service.dart';
import '../winter.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '';
  int _tapCount = 0;
  bool _notif = true;
  bool _beta = false;
  bool _ongoing = false; // следующая пара в шторке
  String? _teacher; // режим преподавателя
  int _subgroup = 0; // 0 — все подгруппы
  DateTime _lastTap = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((i) {
      if (mounted) setState(() => _version = '${i.version} (${i.buildNumber})');
    });
    NotifService.enabled().then((v) {
      if (mounted) setState(() => _notif = v);
    });
    UpdateService.betaEnabled().then((v) {
      if (mounted) setState(() => _beta = v);
    });
    WidgetService.ongoingEnabled().then((v) {
      if (mounted) setState(() => _ongoing = v);
    });
    Profile.changed.addListener(_loadRole);
    _loadRole();
  }

  Future<void> _setOngoing(bool v) async {
    if (v && !await NotifService.requestPermission()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Разреши уведомления в настройках телефона')));
      return;
    }
    if (!mounted) return;
    setState(() => _ongoing = v);
    await WidgetService.setOngoing(v);
    if (v && mounted) await ExactAlarmPrompt.maybeAsk(context, force: true);
  }

  @override
  void dispose() {
    Profile.changed.removeListener(_loadRole);
    super.dispose();
  }

  Future<void> _loadRole() async {
    final t = await Profile.teacher();
    final sg = await Profile.subgroup();
    if (mounted) {
      setState(() {
        _teacher = t;
        _subgroup = sg;
      });
    }
  }

  Future<void> _chooseRole() async {
    final teacher = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            const Text('Режим',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ListTile(
              leading: const Icon(Icons.school_outlined),
              title: const Text('Я студент'),
              subtitle: const Text('Расписание группы'),
              trailing: _teacher == null
                  ? Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: () => Navigator.pop(ctx, false),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Я преподаватель'),
              subtitle: const Text('Свои пары и время до них везде в приложении'),
              trailing: _teacher != null
                  ? Icon(Icons.check, color: AppColors.primary)
                  : null,
              onTap: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (teacher == null || !mounted) return;
    if (!teacher) {
      if (_teacher != null) await Profile.setTeacher(null);
      return;
    }
    final name = await Profile.pickTeacher(context);
    if (name != null) await Profile.setTeacher(name);
  }

  Future<void> _chooseTheme() async {
    final cur = ThemeController.current.value;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            const Text('Оформление',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            for (final p in AppThemePreset.values)
              ListTile(
                leading: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [p.bg, p.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: p.border, width: 1.5),
                  ),
                ),
                title: Text(p.title),
                trailing: p == cur
                    ? Icon(Icons.check, color: p.primary)
                    : null,
                onTap: () {
                  ThemeController.set(p);
                  Navigator.pop(ctx);
                  if (mounted) setState(() {});
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseSubgroup() async {
    final n = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            const Text('Моя подгруппа',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Text(
                  'Пары другой подгруппы пропадут из расписания, Главной, '
                  'виджетов и таймера.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textDim, fontSize: 13)),
            ),
            for (final (v, t) in const [
              (0, 'Показывать все подгруппы'),
              (1, '1 подгруппа'),
              (2, '2 подгруппа'),
            ])
              ListTile(
                title: Text(t),
                trailing: _subgroup == v
                    ? Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, v),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (n != null && n != _subgroup) await Profile.setSubgroup(n);
  }

  void _onVersionTap() {
    final now = DateTime.now();
    if (now.difference(_lastTap) > const Duration(seconds: 2)) {
      _tapCount = 0;
    }
    _lastTap = now;
    _tapCount++;
    if (_tapCount >= 10) {
      _tapCount = 0;
      _askAdminPassword();
    }
  }

  Future<void> _askAdminPassword() async {
    final ctrl = TextEditingController();
    final pw = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Доступ администратора'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Пароль'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(context, ctrl.text),
              child: const Text('Войти')),
        ],
      ),
    );
    if (pw == null || pw.isEmpty) return;
    final bool ok;
    try {
      ok = await Api.adminLogin(pw);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Нет связи с сервером')));
      return;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => AdminScreen(password: pw)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Неверный пароль')));
    }
  }

  Future<void> _checkUpdate() async {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Проверяю обновления…')));
    final upd = await UpdateController.instance.check(manual: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (upd == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('У вас последняя версия')));
    }
  }

  Future<void> _addWidget() async {
    if (!await Native.canPinWidget()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Лаунчер не поддерживает добавление виджета. Добавьте вручную: долгий тап по рабочему столу → Виджеты')));
      return;
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              const Text('Какой виджет добавить?',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(Icons.crop_square, color: AppColors.primary),
                title: const Text('Компактный 2×2'),
                subtitle: const Text('Пары на ближайший день'),
                onTap: () {
                  Navigator.pop(context);
                  Native.pinWidget('small');
                },
              ),
              ListTile(
                leading:
                    Icon(Icons.crop_16_9, color: AppColors.primary),
                title: const Text('Широкий 4×2'),
                subtitle: const Text('Расширенный список пар'),
                onTap: () {
                  Navigator.pop(context);
                  Native.pinWidget('wide');
                },
              ),
              ListTile(
                leading: Icon(Icons.timer_outlined,
                    color: AppColors.primary),
                title: const Text('Таймер 2×1'),
                subtitle: const Text('Сколько до конца половины или перерыва'),
                onTap: () {
                  Navigator.pop(context);
                  Native.pinWidget('countdown_small');
                },
              ),
              ListTile(
                leading: Icon(Icons.av_timer, color: AppColors.primary),
                title: const Text('Таймер 2×2'),
                subtitle: const Text('Отсчёт и текущая пара с кабинетом'),
                onTap: () {
                  Navigator.pop(context);
                  Native.pinWidget('countdown_medium');
                },
              ),
              ListTile(
                leading:
                    Icon(Icons.directions_bus, color: AppColors.primary),
                title: const Text('Автобус 3×2'),
                subtitle: const Text('Прибытие на избранную остановку'),
                onTap: () {
                  Navigator.pop(context);
                  Native.pinWidget('bus');
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ещё')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _tile(Icons.palette_outlined, 'Оформление',
              subtitle: ThemeController.current.value.title,
              onTap: _chooseTheme),
          _tile(_teacher != null ? Icons.person : Icons.school, 'Режим',
              subtitle: _teacher != null
                  ? 'Преподаватель · ${Profile.short(_teacher!)}'
                  : 'Студент · нажмите, если вы преподаватель',
              onTap: _chooseRole),
          if (_teacher == null)
            _tile(Icons.groups_2_outlined, 'Подгруппа',
                subtitle: _subgroup == 0
                    ? 'Показываются все · выбери свою'
                    : '$_subgroup подгруппа',
                onTap: _chooseSubgroup),
          _tile(Icons.sync_alt, 'Изменения расписания',
              subtitle: _teacher != null
                  ? 'Что поменялось в ваших парах'
                  : 'Что поменялось в расписании твоей группы',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ChangesScreen()))),
          _switch(
              seed: 21,
              icon: Icons.notifications_active,
              title: 'Уведомления об изменениях',
              subtitle: 'Пуш, когда в расписании что-то поменялось',
              value: _notif,
              onChanged: (v) async {
                await NotifService.setEnabled(v);
                setState(() => _notif = v);
              }),
          // постоянное уведомление рисует нативный Android-код
          if (defaultTargetPlatform == TargetPlatform.android)
            _switch(
              seed: 22,
              icon: Icons.push_pin_outlined,
              title: 'Следующая пара в шторке',
              subtitle: 'Пара и кабинет всегда в уведомлениях',
              value: _ongoing,
              onChanged: _setOngoing),
          if (Winter.inSeason(DateTime.now()))
            ValueListenableBuilder<bool>(
              valueListenable: Winter.enabled,
              builder: (_, on, _) => _switch(
                  seed: 23,
                  icon: Icons.ac_unit,
                  title: 'Новогодний снег',
                  subtitle: 'Копится на карточках, наклони телефон — свалится',
                  value: on,
                  onChanged: Winter.setEnabled),
            ),
          _tile(Icons.videogame_asset_outlined, 'Игры',
              subtitle: 'Block Boom, дурак онлайн, таблица лидеров',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const GamesScreen()))),
          _tile(Icons.meeting_room, 'Кабинеты',
              subtitle: 'Расписание кабинетов и свободные на этой паре',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RoomsScreen()))),
          _tile(Icons.favorite, 'Поддержать проект',
              subtitle: 'Сбор на публикацию в App Store',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SupportScreen()))),
          _tile(Icons.directions_bus, 'Транспорт Когалыма',
              subtitle: 'Маршрутки: остановки и прибытие в реальном времени',
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const TransportScreen()))),
          _tile(Icons.dashboard_customize, 'Добавить виджет на рабочий стол',
              subtitle: 'Пары на ближайший день — 2×2 или 4×2',
              onTap: _addWidget),
          _switch(
              seed: 24,
              icon: Icons.science_outlined,
              title: 'Бета-обновления',
              subtitle: 'Получать ранние тестовые сборки',
              value: _beta,
              onChanged: (v) async {
                await UpdateService.setBetaEnabled(v);
                setState(() => _beta = v);
              }),
          _tile(Icons.system_update, 'Проверить обновление',
              subtitle: 'Свежая версия приложения', onTap: _checkUpdate),
          _tile(Icons.smart_toy_outlined, 'Telegram-бот расписания',
              subtitle: '@Raspisanina_bot — уведомления об изменениях',
              onTap: () => launchUrl(Uri.parse('https://t.me/Raspisanina_bot'),
                  mode: LaunchMode.externalApplication)),
          _tile(Icons.campaign_outlined, 'Канал с расписанием',
              subtitle: '@Kpk_Raspisanina',
              onTap: () => launchUrl(Uri.parse('https://t.me/Kpk_Raspisanina'),
                  mode: LaunchMode.externalApplication)),
          const SizedBox(height: 24),
          Center(
            child: GestureDetector(
              onTap: _onVersionTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Icon(Icons.school, color: AppColors.textDim, size: 32),
                    const SizedBox(height: 8),
                    Text('Расписание КОГПК',
                        style: TextStyle(color: AppColors.textDim)),
                    const SizedBox(height: 4),
                    Text('Версия $_version',
                        style: TextStyle(
                            color: AppColors.textDim, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(int seed, Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SnowCap(
          seed: seed,
          depth: 5,
          drip: 4,
          // своя Material — иначе фон контейнера перекрывает эффект нажатия
          child: Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: AppColors.border),
            ),
            child: child,
          ),
        ),
      );

  Widget _switch(
          {required int seed,
          required IconData icon,
          required String title,
          required String subtitle,
          required bool value,
          required ValueChanged<bool> onChanged}) =>
      _card(
        seed,
        SwitchListTile(
          secondary: Icon(icon, color: AppColors.primary),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style: TextStyle(color: AppColors.textDim, fontSize: 12)),
          value: value,
          activeThumbColor: AppColors.primary,
          onChanged: onChanged,
        ),
      );

  Widget _tile(IconData icon, String title,
      {String? subtitle, VoidCallback? onTap}) {
    return _card(
      title.length,
      ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: subtitle != null
            ? Text(subtitle,
                style: TextStyle(color: AppColors.textDim, fontSize: 12))
            : null,
        trailing: Icon(Icons.chevron_right, color: AppColors.textDim),
        onTap: onTap,
      ),
    );
  }
}
