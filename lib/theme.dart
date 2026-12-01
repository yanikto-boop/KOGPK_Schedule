import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/widget_service.dart';

/// Цвета и тема приложения «Расписание КОГПК» (динамически от текущей темы).
class AppColors {
  static Color get bg => ThemeController.current.value.bg;
  static Color get surface => ThemeController.current.value.surface;
  static Color get surface2 => ThemeController.current.value.surface2;
  static Color get primary => ThemeController.current.value.primary;
  static Color get primaryDim => ThemeController.current.value.primaryDim;
  static Color get text => ThemeController.current.value.text;
  static Color get textDim => ThemeController.current.value.textDim;
  static Color get border => ThemeController.current.value.border;
  static Color get green => ThemeController.current.value.green;
  static Color get blue => ThemeController.current.value.primary;
  static Color get yellow => ThemeController.current.value.yellow;
  static Color get red => ThemeController.current.value.red;
}

enum AppThemePreset {
  github(
    title: 'Тёмная классика',
    brightness: Brightness.dark,
    bg: Color(0xFF0E1117),
    surface: Color(0xFF161B22),
    surface2: Color(0xFF1E2530),
    primary: Color(0xFF4F8CFF),
    primaryDim: Color(0xFF2D5BB8),
    text: Color(0xFFE6EDF3),
    textDim: Color(0xFF8B949E),
    border: Color(0xFF2A313C),
    green: Color(0xFF3FB950),
    yellow: Color(0xFFD9A93E),
    red: Color(0xFFE5534B),
  ),
  amoled(
    title: 'AMOLED Чёрная',
    brightness: Brightness.dark,
    bg: Color(0xFF000000),
    surface: Color(0xFF0C0F14),
    surface2: Color(0xFF161B24),
    primary: Color(0xFF6366F1),
    primaryDim: Color(0xFF3730A3),
    text: Color(0xFFF3F4F6),
    textDim: Color(0xFF9CA3AF),
    border: Color(0xFF1F2937),
    green: Color(0xFF34D399),
    yellow: Color(0xFFFBBF24),
    red: Color(0xFFF87171),
  ),
  light(
    title: 'Светлая',
    brightness: Brightness.light,
    bg: Color(0xFFF4F6FA),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE5EAF2),
    primary: Color(0xFF2563EB),
    primaryDim: Color(0xFFBFDBFE),
    text: Color(0xFF111827),
    textDim: Color(0xFF4B5563),
    border: Color(0xFFD5DCE6),
    green: Color(0xFF16A34A),
    yellow: Color(0xFFB45309),
    red: Color(0xFFDC2626),
  ),
  emerald(
    title: 'Изумрудная',
    brightness: Brightness.dark,
    bg: Color(0xFF071310),
    surface: Color(0xFF0D1F1A),
    surface2: Color(0xFF132E27),
    primary: Color(0xFF10B981),
    primaryDim: Color(0xFF065F46),
    text: Color(0xFFECFDF5),
    textDim: Color(0xFF6EE7B7),
    border: Color(0xFF1A3A31),
    green: Color(0xFF34D399),
    yellow: Color(0xFFFBBF24),
    red: Color(0xFFF87171),
  ),
  sunset(
    title: 'Неоновый закат',
    brightness: Brightness.dark,
    bg: Color(0xFF130D1A),
    surface: Color(0xFF1C1326),
    surface2: Color(0xFF2A1D38),
    primary: Color(0xFFF472B6),
    primaryDim: Color(0xFF9D174D),
    text: Color(0xFFFDF2F8),
    textDim: Color(0xFFC4B5FD),
    border: Color(0xFF3B2750),
    green: Color(0xFF34D399),
    yellow: Color(0xFFFBBF24),
    red: Color(0xFFFB7185),
  );

  final String title;
  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color primary;
  final Color primaryDim;
  final Color text;
  final Color textDim;
  final Color border;
  final Color green;
  final Color yellow;
  final Color red;

  const AppThemePreset({
    required this.title,
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.primary,
    required this.primaryDim,
    required this.text,
    required this.textDim,
    required this.border,
    required this.green,
    required this.yellow,
    required this.red,
  });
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
    WidgetService.updateTheme(preset.name).catchError((_) {});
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
      brightness: preset.brightness,
      primary: preset.primary,
      surface: preset.surface,
      onSurface: preset.text,
      onPrimary: Colors.white,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: preset.bg,
      foregroundColor: preset.text,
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
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? preset.primary
                : preset.textDim,
          )),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 12,
            color: states.contains(WidgetState.selected)
                ? preset.primary
                : preset.textDim,
          )),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: preset.surface2,
      selectedColor: preset.primary,
      labelStyle: TextStyle(color: preset.text, fontSize: 13),
      secondaryLabelStyle:
          const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
      side: BorderSide(color: preset.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: preset.primary,
        foregroundColor: Colors.white,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: preset.primary,
        foregroundColor: Colors.white,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: preset.primary,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: preset.text,
        side: BorderSide(color: preset.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: preset.border),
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
