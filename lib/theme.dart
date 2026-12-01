import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Цвета и тема приложения «Расписание КОГПК».
class AppColors {
  static const bg = Color(0xFF0E1117);
  static const surface = Color(0xFF161B22);
  static const surface2 = Color(0xFF1E2530);
  static const primary = Color(0xFF4F8CFF);
  static const primaryDim = Color(0xFF2D5BB8);
  static const text = Color(0xFFE6EDF3);
  static const textDim = Color(0xFF8B949E);
  static const border = Color(0xFF2A313C);
  static const green = Color(0xFF3FB950);
  static const blue = Color(0xFF4F8CFF);
  static const yellow = Color(0xFFD9A93E);
  static const red = Color(0xFFE5534B);
}

enum AppThemePreset {
  github('Тёмная классика', Brightness.dark, Color(0xFF0E1117),
      Color(0xFF161B22), Color(0xFF4F8CFF), Color(0xFFE6EDF3), Color(0xFF2A313C)),
  amoled('AMOLED Чёрная', Brightness.dark, Color(0xFF000000),
      Color(0xFF0C0F14), Color(0xFF6366F1), Color(0xFFF3F4F6), Color(0xFF1F2937)),
  light('Светлая', Brightness.light, Color(0xFFF4F6FA),
      Color(0xFFFFFFFF), Color(0xFF2563EB), Color(0xFF111827), Color(0xFFE2E8F0)),
  emerald('Изумрудная', Brightness.dark, Color(0xFF071310),
      Color(0xFF0D1F1A), Color(0xFF10B981), Color(0xFFECFDF5), Color(0xFF1A3A31)),
  sunset('Неоновый закат', Brightness.dark, Color(0xFF130D1A),
      Color(0xFF1C1326), Color(0xFFF472B6), Color(0xFFFDF2F8), Color(0xFF3B2750));

  final String title;
  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color primary;
  final Color text;
  final Color border;
  const AppThemePreset(this.title, this.brightness, this.bg, this.surface,
      this.primary, this.text, this.border);
}

class ThemeController {
  static const _key = 'app_theme_preset';
  static final current = ValueNotifier<AppThemePreset>(AppThemePreset.github);

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final name = p.getString(_key);
    if (name == null) return;
    current.value = AppThemePreset.values.firstWhere(
      (e) => e.name == name,
      orElse: () => AppThemePreset.github,
    );
  }

  static Future<void> set(AppThemePreset preset) async {
    current.value = preset;
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, preset.name);
  }
}

ThemeData buildTheme([AppThemePreset preset = AppThemePreset.github]) {
  final isLight = preset.brightness == Brightness.light;
  final base = isLight
      ? ThemeData.light(useMaterial3: true)
      : ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: preset.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: preset.primary,
      surface: preset.surface,
      onPrimary: Colors.white,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: preset.bg,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: preset.text,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: preset.surface,
      indicatorColor: preset.primary.withValues(alpha: 0.20),
    ),
    cardTheme: CardThemeData(
      color: preset.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: preset.border),
      ),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: preset.text,
      displayColor: preset.text,
    ),
  );
}
