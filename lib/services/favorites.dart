import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'profile.dart';

/// Избранная группа или преподаватель для быстрого переключения.
class FavItem {
  final bool isTeacher;
  final String name;
  const FavItem({required this.isTeacher, required this.name});

  String get label => isTeacher ? Profile.short(name) : name;

  Map<String, dynamic> toJson() => {'t': isTeacher, 'n': name};
  factory FavItem.fromJson(Map<String, dynamic> j) =>
      FavItem(isTeacher: j['t'] == true, name: j['n'].toString());

  @override
  bool operator ==(Object other) =>
      other is FavItem && other.isTeacher == isTeacher && other.name == name;

  @override
  int get hashCode => Object.hash(isTeacher, name);
}

class FavoritesService {
  static const _key = 'fav_items_v1';
  static final items = ValueNotifier<List<FavItem>>([]);

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = (jsonDecode(raw) as List)
          .cast<Map<String, dynamic>>()
          .map(FavItem.fromJson)
          .toList();
      items.value = list;
    } catch (_) {}
  }

  static bool isFav(bool isTeacher, String name) =>
      items.value.any((e) => e.isTeacher == isTeacher && e.name == name);

  static Future<void> toggle(bool isTeacher, String name) async {
    final list = List<FavItem>.from(items.value);
    final item = FavItem(isTeacher: isTeacher, name: name);
    final idx = list.indexOf(item);
    if (idx >= 0) {
      list.removeAt(idx);
    } else {
      list.insert(0, item);
      if (list.length > 10) list.removeLast();
    }
    items.value = list;
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }
}
