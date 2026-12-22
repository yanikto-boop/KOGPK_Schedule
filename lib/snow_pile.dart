import 'dart:math';
import 'dart:ui';
import 'package:flutter/foundation.dart';

/// Снег на одной карточке: высоты по узким столбикам вдоль верхней кромки.
/// Растёт под снегопадом, при наклоне ползёт к нижнему краю и сваливается.
class SnowPile extends ChangeNotifier {
  SnowPile(this.seed);

  static const colWidth = 5.0;

  final int seed;
  double width = 0;

  /// Сколько снега в столбике: 0 — голо, 1 — обычный слой.
  List<double> h = [];

  /// Сколько в столбике может нападать — отсюда неровные сугробы.
  List<double> limit = [];

  /// Насколько снег в столбике свисает вниз.
  List<double> drip = [];

  /// Номер кадра последней отрисовки: по нему видно, на экране ли карточка.
  int paintedAt = -10;

  double _pending = 0; // сколько выросло с последней перерисовки

  /// Растёт при каждом видимом изменении — по нему обновляется картинка.
  int version = 0;

  /// Насколько снег уехал вбок: зернистость едет вместе с ним.
  double moved = 0;

  /// Готовая картинка снега: размытия рисуются один раз, а не каждый кадр.
  Image? image;
  Object? imageKey;

  @override
  void notifyListeners() {
    version++;
    super.notifyListeners();
  }

  @override
  void dispose() {
    image?.dispose();
    image = null;
    super.dispose();
  }

  double get total => h.fold(0, (a, b) => a + b);

  /// Ширина известна только при отрисовке; [level] — сколько уже нападало.
  void resize(double w, double level) {
    if (w == width) return;
    width = w;
    version++;
    final n = max(4, (w / colWidth).round());
    final rnd = Random(seed * 7919 + 13);
    // плавный шум: случайные опорные точки раз в пять столбиков
    final knots = [for (var i = 0; i <= n ~/ 5 + 1; i++) rnd.nextDouble()];
    limit = [
      for (var i = 0; i < n; i++)
        0.55 +
            0.65 * lerpDouble(knots[i ~/ 5], knots[i ~/ 5 + 1], (i % 5) / 5)! +
            0.22 * rnd.nextDouble() // мелкие бугорки
    ];
    drip = [for (var i = 0; i < n; i++) 0.08 + 0.17 * rnd.nextDouble()];
    for (var i = 2; i < n - 2; i += 4 + rnd.nextInt(6)) {
      final d = 0.5 + 0.5 * rnd.nextDouble();
      drip[i] = d;
      drip[i - 1] = d * 0.6;
    }
    h = [for (final l in limit) l * level];
  }

  void fill(double level) {
    h = [for (final l in limit) l * level];
    notifyListeners();
  }

  /// Подсыпает [amount] слоя, в каждый столбик по-своему.
  void grow(double amount, Random rnd) {
    for (var i = 0; i < h.length; i++) {
      if (h[i] >= limit[i]) continue;
      final d = min(limit[i] - h[i],
          amount * limit[i] * (0.4 + 1.2 * rnd.nextDouble()));
      h[i] += d;
      _pending += d;
    }
    // перерисовывать ради долей пикселя незачем
    if (_pending >= 1.5) {
      _pending = 0;
      notifyListeners();
    }
  }

  /// Сдвигает снег на [cols] столбиков вправо ([dir] = 1) или влево (-1).
  /// Возвращает, сколько свалилось с края.
  double slide(int dir, double cols) {
    if (total == 0) return 0;
    var fallen = 0.0;
    final n = h.length;
    for (var left = cols; left > 0; left -= 1) {
      final part = min(1.0, left);
      moved += dir * part * colWidth;
      // идём от нижнего края, чтобы снег не проехал два столбика за раз
      for (var k = 0; k < n; k++) {
        final i = dir > 0 ? n - 1 - k : k;
        final m = h[i] * part;
        h[i] -= m;
        if (k == 0) {
          fallen += m;
        } else {
          h[i + dir] += m;
        }
      }
    }
    for (var i = 0; i < n; i++) {
      if (h[i] < 0.03) {
        fallen += h[i];
        h[i] = 0;
      }
    }
    notifyListeners();
    return fallen;
  }

  /// Телефон перевернули: часть [part] снега отваливается по всей ширине.
  double shake(double part) {
    var fallen = 0.0;
    for (var i = 0; i < h.length; i++) {
      final m = h[i] * part + (h[i] < 0.05 ? h[i] * (1 - part) : 0);
      h[i] -= m;
      fallen += m;
    }
    if (fallen > 0) notifyListeners();
    return fallen;
  }

  /// Снежные участки на карточке со скруглением [radius]: верхняя и нижняя
  /// линии каждого, слева направо.
  List<({List<Offset> top, List<Offset> bottom})> runs(
      {required double radius, required double depth, required double drips}) {
    final out = <({List<Offset> top, List<Offset> bottom})>[];
    final n = h.length;
    if (n == 0) return out;
    final dx = width / n;
    final r = min(radius, width / 3);

    // у скруглённых углов кромка карточки уходит вниз — снег вместе с ней
    double edge(double x) {
      final d = min(x, width - x);
      if (d >= r) return 0;
      return min(r * 0.55, r - sqrt(max(0, r * r - (r - d) * (r - d))));
    }

    var a = 0;
    while (a < n) {
      if (h[a] < 0.04) {
        a++;
        continue;
      }
      var b = a;
      while (b + 1 < n && h[b + 1] >= 0.04) {
        b++;
      }
      final left = a * dx, right = (b + 1) * dx;
      double taper(int i) => min(1.0, min(i - a + 0.7, b - i + 0.7) / 1.7);
      out.add((
        top: [
          Offset(left, edge(left) + 0.5),
          for (var i = a; i <= b; i++)
            Offset((i + 0.5) * dx,
                edge((i + 0.5) * dx) - depth * min(h[i], 1.7) * taper(i)),
          Offset(right, edge(right) + 0.5),
        ],
        bottom: [
          Offset(left, edge(left) + 0.5),
          for (var i = a; i <= b; i++)
            Offset(
                (i + 0.5) * dx,
                edge((i + 0.5) * dx) +
                    min(h[i], 1.0) * (1.2 + drips * drip[i]) * taper(i)),
          Offset(right, edge(right) + 0.5),
        ],
      ));
      a = b + 1;
    }
    return out;
  }

  /// Замкнутый контур всего снега.
  Path path(
      {required double radius, required double depth, required double drips}) {
    final path = Path();
    for (final run in runs(radius: radius, depth: depth, drips: drips)) {
      path.moveTo(run.top.first.dx, run.top.first.dy);
      smooth(path, run.top);
      smooth(path, run.bottom.reversed.toList());
      path.close();
    }
    return path;
  }

  /// Плавная линия через точки; начальная точка уже должна быть поставлена.
  static void smooth(Path path, List<Offset> pts) {
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
  }
}
