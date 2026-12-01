import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'native.dart';

class AppUpdate {
  final String version;
  final String notes;
  final String downloadUrl;
  final bool isBeta;
  AppUpdate({
    required this.version,
    required this.notes,
    required this.downloadUrl,
    this.isBeta = false,
  });
}

/// Проверка обновлений через GitHub Releases.
/// Репозиторий задаётся при релизе (см. README проекта).
class UpdateService {
  static const repo = 'yanikto-boop/KOGPK_Schedule';
  static const releasesPage =
      'https://github.com/yanikto-boop/KOGPK_Schedule/releases/latest';
  static const _betaKey = 'update_beta_enabled';

  static Future<bool> betaEnabled() async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_betaKey) ?? false;
  }

  static Future<void> setBetaEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_betaKey, v);
  }

  static Future<AppUpdate?> check() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final current = info.version;
      final beta = await betaEnabled();
      final endpoint = beta
          ? 'https://api.github.com/repos/$repo/releases?per_page=10'
          : 'https://api.github.com/repos/$repo/releases/latest';
      final resp = await http.get(
        Uri.parse(endpoint),
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 10));
      // у api.github.com лимит 60 запросов в час на IP — в общем Wi-Fi он
      // выбивается; тогда узнаём версию по редиректу страницы релиза
      if (resp.statusCode != 200) return await _checkByRedirect(current);

      final decoded = jsonDecode(resp.body);
      Map<String, dynamic>? data;
      if (beta && decoded is List) {
        for (final item in decoded) {
          if (item is Map<String, dynamic> && item['draft'] != true) {
            final t = _normalize((item['tag_name'] ?? '').toString());
            if (t.isNotEmpty && _isNewer(t, current)) {
              data = item;
              break;
            }
          }
        }
        if (data == null) return null;
      } else if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
      if (data == null) return null;

      final tag = (data['tag_name'] ?? '').toString();
      final latest = _normalize(tag);
      if (latest.isEmpty || !_isNewer(latest, current)) return null;

      String url = releasesPage;
      final assets = data['assets'];
      if (assets is List) {
        for (final a in assets) {
          final name = (a['name'] ?? '').toString().toLowerCase();
          if (name.endsWith('.apk')) {
            url = (a['browser_download_url'] ?? url).toString();
            break;
          }
        }
      }
      // GitHub у части пользователей не открывается — сначала наше зеркало
      if (url != releasesPage) url = 'https://kpk-rsp.space/gapi/apk/KOGPK_Schedule_$latest.apk';
      return AppUpdate(
        version: latest,
        notes: (data['body'] ?? '').toString(),
        downloadUrl: url,
        isBeta: data['prerelease'] == true,
      );
    } catch (_) {
      try {
        final info = await PackageInfo.fromPlatform();
        return await _checkByRedirect(info.version);
      } catch (_) {
        return null;
      }
    }
  }

  /// github.com/…/releases/latest отвечает редиректом на …/releases/tag/vX.Y.Z —
  /// без API и его лимитов. Описания релиза тут нет.
  static Future<AppUpdate?> _checkByRedirect(String current) async {
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(releasesPage))
        ..followRedirects = false;
      final resp = await client.send(req).timeout(const Duration(seconds: 10));
      final loc = resp.headers['location'] ?? '';
      final m = RegExp(r'/releases/tag/([^/?#]+)').firstMatch(loc);
      if (m == null) return null;
      final latest = _normalize(Uri.decodeComponent(m.group(1)!));
      if (latest.isEmpty || !_isNewer(latest, current)) return null;
      return AppUpdate(
        version: latest,
        notes: '',
        downloadUrl: 'https://kpk-rsp.space/gapi/apk/KOGPK_Schedule_$latest.apk',
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// Качает APK версии [version] во внешнюю папку приложения, отдаёт прогресс 0..1.
  /// Уже скачанный целиком файл этой версии не качается заново.
  /// Возвращает путь к файлу или null при ошибке.
  static Future<String?> downloadApk(
      String url, String version, void Function(double) onProgress) async {
    final r = await _downloadOne(url, version, onProgress);
    if (r != null || !url.contains('/gapi/apk/')) return r;
    // зеркало не ответило — пробуем GitHub
    return _downloadOne('https://github.com/$repo/releases/download/v$version/KOGPK_Schedule_$version.apk', version, onProgress);
  }

  static Future<String?> _downloadOne(
      String url, String version, void Function(double) onProgress) async {
    try {
      final base = await getExternalStorageDirectory();
      if (base == null) return null;
      final dir = Directory('${base.path}/updates');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final file = File('${dir.path}/schedule_$version.apk');
      final done = File('${file.path}.ok');
      if (file.existsSync() && done.existsSync()) {
        onProgress(1);
        return file.path;
      }
      // старые и недокачанные файлы — в мусор
      for (final f in dir.listSync()) {
        try {
          f.deleteSync();
        } catch (_) {}
      }

      final client = http.Client();
      try {
        final resp = await client
            .send(http.Request('GET', Uri.parse(url)))
            .timeout(const Duration(seconds: 20));
        if (resp.statusCode != 200) return null;
        final total = resp.contentLength ?? 0;
        var received = 0;
        final sink = file.openWrite();
        await for (final chunk in resp.stream.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress(received / total);
        }
        await sink.close();
        if (total > 0 && received != total) return null;
      } finally {
        client.close();
      }
      done.writeAsStringSync('ok');
      return file.path;
    } catch (_) {
      return null;
    }
  }

  /// Запускает системную установку скачанного APK.
  static Future<void> install(String path) => Native.installApk(path);

  static String _normalize(String tag) =>
      tag.trim().replaceFirst(RegExp(r'^[vV]'), '');

  static bool _isNewer(String a, String b) {
    final ca = a.split('-').first, cb = b.split('-').first;
    final pa = _parts(ca), pb = _parts(cb);
    final n = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < n; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) return x > y;
    }
    final ba = a.contains('-'), bb = b.contains('-');
    if (ba != bb) return !ba; // релиз новее беты той же версии
    if (!ba) return false;
    final pra = _parts(a.split('-').sublist(1).join('-'));
    final prb = _parts(b.split('-').sublist(1).join('-'));
    final m = pra.length > prb.length ? pra.length : prb.length;
    for (var i = 0; i < m; i++) {
      final x = i < pra.length ? pra[i] : 0;
      final y = i < prb.length ? prb[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  static List<int> _parts(String v) =>
      v.split(RegExp(r'[.+\-]')).map((s) => int.tryParse(s) ?? 0).toList();
}
