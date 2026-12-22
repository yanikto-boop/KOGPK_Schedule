import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'screens/onboarding.dart';
import 'screens/home_screen.dart';
import 'screens/schedule_screen.dart';
import 'screens/teachers_screen.dart';
import 'screens/journal_screen.dart';
import 'screens/settings_screen.dart';
import 'services/update_flow.dart';
import 'services/exact_alarm_prompt.dart';
import 'services/notif_service.dart';
import 'services/favorites.dart';
import 'services/notes.dart';
import 'winter.dart';
import 'api.dart';
import 'games/games_api.dart';
import 'games/durak/cards.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerCardLicense();
  await ThemeController.load();
  await FavoritesService.load();
  await NotesService.load();
  await Winter.load();
  runApp(const ScheduleApp());
  // уведомления об изменениях расписания (не блокируем запуск)
  NotifService.init().catchError((_) {});
  // рекорд Block Boom, набранный без сети
  GamesApi.flushBb();
}

class ScheduleApp extends StatelessWidget {
  const ScheduleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemePreset>(
      valueListenable: ThemeController.current,
      builder: (_, preset, __) => MaterialApp(
        title: 'Расписание КОГПК',
        debugShowCheckedModeBanner: false,
        navigatorKey: NotifService.navKey,
        theme: buildTheme(preset),
        home: const RootScreen(),
      ),
    );
  }
}

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});
  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen>
    with WidgetsBindingObserver {
  int _index = 2; // стартуем на «Главной» (по центру)
  bool _showOnboarding = false;

  Future<void> _maybeOnboard() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('onboarding_done') ?? false)) {
      if (mounted) setState(() => _showOnboarding = true);
    }
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
    if (mounted) setState(() => _showOnboarding = false);
  }

  Timer? _updateTimer;
  Timer? _alarmTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _maybeOnboard();
    // автопроверка обновления при запуске (с небольшой задержкой,
    // чтобы не мешать первой отрисовке)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateTimer = Timer(const Duration(seconds: 2), () {
        UpdateController.instance.check();
      });
      // позже проверки обновлений, чтобы два диалога не всплыли разом
      _alarmTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) ExactAlarmPrompt.maybeAsk(context);
      });
    });
  }

  // виджет обычно добавляют через системное окно поверх приложения —
  // возвращаясь из него, и проверяем разрешение на точные будильники
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      GamesApi.flushBb();
      UpdateController.instance.check(); // строго: проверка при каждом открытии
      ExactAlarmPrompt.maybeAsk(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updateTimer?.cancel();
    _alarmTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final scaffold = Scaffold(
      body: Stack(children: [
        Column(children: [
        // без сети экраны показывают сохранённые данные — говорим об этом
        ValueListenableBuilder<bool>(
          valueListenable: Api.offline,
          builder: (_, off, _) => !off
              ? const SizedBox.shrink()
              : Container(
                  width: double.infinity,
                  color: AppColors.surface,
                  padding: EdgeInsets.fromLTRB(
                      12, MediaQuery.of(context).padding.top + 6, 12, 6),
                  child: Text('Нет сети — показаны сохранённые данные',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textDim, fontSize: 12)),
                ),
        ),
        Expanded(
          child: IndexedStack(
            index: _index,
            children: [
              ScheduleScreen(),
              TeachersScreen(),
              HomeScreen(),
              JournalScreen(),
              SettingsScreen(),
            ],
          ),
        ),
        UpdateBar(),
        ]),
        const Positioned.fill(child: Snowfall()),
      ]),
      bottomNavigationBar: SnowCap(
        seed: 31,
        radius: 8,
        depth: 6,
        drip: 3,
        child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.primary.withValues(alpha: 0.20),
          labelTextStyle: WidgetStateProperty.all(
            TextStyle(fontSize: 12, color: AppColors.textDim),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          height: 64,
          destinations: [
            NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month, color: AppColors.primary),
                label: 'Расписание'),
            NavigationDestination(
                icon: Icon(Icons.person_search_outlined),
                selectedIcon: Icon(Icons.person_search, color: AppColors.primary),
                label: 'Преподы'),
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home, color: AppColors.primary),
                label: 'Главная'),
            NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment, color: AppColors.primary),
                label: 'Журнал'),
            NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings, color: AppColors.primary),
                label: 'Ещё'),
          ],
        ),
      ),
      ),
    );

    if (!_showOnboarding) return scaffold;
    return Stack(
      children: [
        scaffold,
        OnboardingOverlay(
          onStep: (tab) => setState(() => _index = tab),
          onDone: _finishOnboarding,
        ),
      ],
    );
  }
}
