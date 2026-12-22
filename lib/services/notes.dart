import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Свои заметки к парам («принести форму»). Лежат только на телефоне.
/// Заметка бывает на одну пару (дата + предмет) и на все пары предмета.
class NotesService {
  static const _key = 'lesson_notes_v1';
  static final items = ValueNotifier<Map<String, String>>({});

  static String _norm(String s) =>
      s.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  static String _once(String date, String subject) =>
      'd|$date|${_norm(subject)}';
  static String _always(String subject) => 's|${_norm(subject)}';

  static String once(String? date, String subject) =>
      date == null ? '' : items.value[_once(date, subject)] ?? '';
  static String always(String subject) => items.value[_always(subject)] ?? '';

  /// Всё, что показать под парой; пусто — заметок нет.
  static String text(String? date, String subject) => [
        once(date, subject),
        always(subject),
      ].where((s) => s.isNotEmpty).join(' · ');

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    await p.reload(); // из фона: в приложении могли поменять
    final raw = p.getString(_key);
    if (raw == null) {
      items.value = {};
      return;
    }
    try {
      items.value = prune(
          (jsonDecode(raw) as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, v.toString())),
          DateTime.now());
    } catch (_) {}
  }

  /// Разовые заметки старше двух недель больше не нужны.
  static Map<String, String> prune(Map<String, String> all, DateTime now) {
    final limit = now.subtract(const Duration(days: 14));
    return Map.fromEntries(all.entries.where((e) {
      if (!e.key.startsWith('d|')) return true;
      final date = DateTime.tryParse(e.key.split('|')[1]);
      return date == null || date.isAfter(limit);
    }));
  }

  static Future<void> save(String? date, String subject,
      {required String once, required String always}) async {
    final map = Map<String, String>.from(items.value);
    void put(String key, String v) =>
        v.trim().isEmpty ? map.remove(key) : map[key] = v.trim();
    if (date != null) put(_once(date, subject), once);
    put(_always(subject), always);
    items.value = map;
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(map));
  }
}
