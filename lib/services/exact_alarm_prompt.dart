import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme.dart';
import 'native.dart';
import 'widget_service.dart';

/// Просит разрешение на точные будильники, когда на рабочем столе есть
/// виджет-таймер. Без разрешения виджет всё равно работает, но стадия
/// («до конца половины» → «перерыв») может смениться на минуту-другую позже.
class ExactAlarmPrompt {
  static const _askedAtKey = 'exact_alarm_asked_at';
  static const _cooldown = Duration(days: 3);
  static bool _showing = false;

  /// [force] — пользователь сам только что включил уведомление: спрашиваем,
  /// даже если недавно уже спрашивали.
  static Future<void> maybeAsk(BuildContext context,
      {bool force = false}) async {
    if (_showing) return;
    if (await Native.exactAlarmAllowed()) return;
    if (!await Native.countdownWidgetsPlaced() &&
        !await WidgetService.ongoingEnabled()) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final askedAt = prefs.getInt(_askedAtKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - askedAt < _cooldown.inMilliseconds) return;
    await prefs.setInt(_askedAtKey, now);

    if (!context.mounted) return;
    _showing = true;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Переключение по звонку'),
          content: Text(
              'Чтобы виджет и уведомление о паре переключались ровно по '
              'звонку, разреши приложению будильники и напоминания.\n\n'
              'Без этого всё работает, но смена может запаздывать на '
              'минуту-другую.',
              style: TextStyle(color: AppColors.textDim, height: 1.35)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Не сейчас')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Разрешить')),
          ],
        ),
      );
      if (ok == true) await Native.requestExactAlarm();
    } finally {
      _showing = false;
    }
  }
}
