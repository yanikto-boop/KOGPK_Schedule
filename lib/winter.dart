import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';

/// Новогоднее оформление: снег, который ложится на карточки, и снегопад.
class Winter {
  static const _key = 'winter_decor';

  /// Показывать ли снег сейчас (сезон и не выключен в настройках).
  static final enabled = ValueNotifier<bool>(false);

  /// Сколько снега уже нападало, 0..1. Растёт, пока идёт снегопад.
  static final level = ValueNotifier<double>(1);

  static const _startLevel = 0.35;

  static bool inSeason(DateTime now) => now.month == 12 || now.month == 1;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    enabled.value = inSeason(DateTime.now()) && (p.getBool(_key) ?? true);
    level.value = _startLevel;
  }

  static Future<void> setEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_key, v);
    enabled.value = v;
    level.value = _startLevel;
  }

  /// Сколько дней до Нового года (1 января — 0).
  static int daysToNewYear(DateTime now) {
    if (now.month == 1) return 0;
    final today = DateTime.utc(now.year, now.month, now.day);
    return DateTime.utc(now.year + 1).difference(today).inDays;
  }
}

/// Сугроб на верхней кромке [child]. Рисуется поверх и чуть выше самой
/// карточки, нажатиям не мешает.
class SnowCap extends StatelessWidget {
  final Widget child;
  final int seed; // чтобы у соседних карточек сугробы различались
  final double radius; // скругление карточки
  final double depth; // высота снега над кромкой
  final double drip; // насколько свисает вниз
  const SnowCap({
    super.key,
    required this.child,
    this.seed = 0,
    this.radius = 14,
    this.depth = 7,
    this.drip = 7,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: Winter.enabled,
        child: child,
        // дерево не меняется при выключении — состояние карточек сохраняется
        builder: (context, on, child) => CustomPaint(
          foregroundPainter: on
              ? SnowCapPainter(
                  seed: seed,
                  radius: radius,
                  depth: depth,
                  drip: drip,
                  light: Theme.of(context).brightness == Brightness.light)
              : null,
          child: child,
        ),
      );
}

class SnowCapPainter extends CustomPainter {
  final int seed;
  final double radius;
  final double depth;
  final double drip;
  final bool light;
  SnowCapPainter({
    required this.seed,
    required this.radius,
    required this.depth,
    required this.drip,
    required this.light,
  }) : super(repaint: Winter.level);

  /// Контур сугроба для карточки шириной [w]; [level] — сколько нападало.
  Path path(double w, double level) {
    final rnd = Random(seed * 7919 + 13);
    double between(double a, double b) => a + rnd.nextDouble() * (b - a);
    final r = min(radius, w / 3);
    final h = depth * level;
    final edge = r * 0.55; // где снег сходит на нет по бокам

    final p = Path()
      ..moveTo(0.5, edge)
      ..quadraticBezierTo(-0.5, -h * 0.5, r, -h * 0.6);
    var x = r;
    while (x < w - r - 0.5) {
      var next = x + between(18, 40);
      if (next > w - r - 12) next = w - r;
      p.quadraticBezierTo((x + next) / 2, -h * between(0.7, 1.45), next,
          next == w - r ? -h * 0.6 : -h * between(0.35, 0.75));
      x = next;
    }
    p
      ..quadraticBezierTo(w + 0.5, -h * 0.5, w - 0.5, edge)
      ..quadraticBezierTo(w - r * 0.25, 1.5, x, 2);
    // нижний край: волнистый, местами капли снега свисают на карточку
    while (x > r + 0.5) {
      var next = x - between(12, 30);
      if (next < r + 10) next = r;
      final len = x - next;
      if (rnd.nextDouble() < 0.4 && len > 12) {
        final d = 2 + drip * level * between(0.45, 1);
        p.cubicTo(x - len * 0.35, 1.5, x - len * 0.2, d, x - len * 0.5, d);
        p.cubicTo(x - len * 0.8, d, x - len * 0.65, 1.5, next, 2);
      } else {
        p.quadraticBezierTo(
            (x + next) / 2, between(1, min(4.5, 2 + drip / 2)) * level, next, 2);
      }
      x = next;
    }
    return p
      ..quadraticBezierTo(r * 0.25, 1.5, 0.5, edge)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final snow = path(size.width, Winter.level.value);
    canvas.drawPath(
        snow.shift(const Offset(0, 1.6)),
        Paint()
          ..color = light
              ? const Color(0x40366A9E)
              : const Color(0x4D000000));
    canvas.drawPath(
        snow,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: light
                ? const [Color(0xFFFFFFFF), Color(0xFFCBDFF6)]
                : const [Color(0xFFFFFFFF), Color(0xFFBFD6F0)],
          ).createShader(Rect.fromLTRB(0, -depth, size.width, drip + 2)));
    if (light) {
      // на белой карточке снег виден только по контуру
      canvas.drawPath(
          snow,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0xFF8DB4DF));
    }
    // пара искорок
    final rnd = Random(seed + 101);
    final spark = Paint()
      ..color = light ? const Color(0xFF9CC3EE) : const Color(0xFFFFFFFF);
    for (var i = 0; i < size.width ~/ 90; i++) {
      canvas.drawCircle(
          Offset(rnd.nextDouble() * size.width,
              -depth * Winter.level.value - 1 - rnd.nextDouble() * 3),
          0.9,
          spark);
    }
  }

  @override
  bool shouldRepaint(SnowCapPainter old) =>
      old.seed != seed ||
      old.radius != radius ||
      old.depth != depth ||
      old.drip != drip ||
      old.light != light;
}

/// Падающие снежинки поверх экрана; пока идут, копятся и сугробы.
class Snowfall extends StatefulWidget {
  const Snowfall({super.key});
  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  /// За сколько секунд сугробы вырастают полностью.
  static const _growSeconds = 25.0;

  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  Duration _prev = Duration.zero;

  @override
  void initState() {
    super.initState();
    Winter.enabled.addListener(_sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (!mounted) return;
    // «Убрать анимации» в телефоне: сугробы сразу целиком, без снегопада
    final still = MediaQuery.of(context).disableAnimations;
    final run = Winter.enabled.value && !still;
    if (Winter.enabled.value && still) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => Winter.level.value = 1);
    }
    if (run && !_ticker.isActive) {
      _prev = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
    setState(() {});
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _prev).inMicroseconds / 1e6;
    _prev = elapsed;
    _time.value += dt;
    final level = Winter.level.value;
    if (level < 1) {
      // шагами: перерисовывать все сугробы каждый кадр незачем
      final grown = Winter._startLevel +
          (1 - Winter._startLevel) * _time.value / _growSeconds;
      if (grown - level >= 0.03 || grown >= 1) {
        Winter.level.value = min(1, max(level, grown));
      }
    }
  }

  @override
  void dispose() {
    Winter.enabled.removeListener(_sync);
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ticker.isActive) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _FlakesPainter(
              _time, Theme.of(context).brightness == Brightness.light),
        ),
      ),
    );
  }
}

class _FlakesPainter extends CustomPainter {
  final ValueNotifier<double> time;
  final bool light;
  _FlakesPainter(this.time, this.light) : super(repaint: time);

  static const _count = 34;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = Random(2027);
    final t = time.value;
    for (var i = 0; i < _count; i++) {
      final r = 1 + rnd.nextDouble() * 2;
      final speed = 14 + r * 11 + rnd.nextDouble() * 8;
      final x0 = rnd.nextDouble() * size.width;
      final y0 = rnd.nextDouble() * size.height;
      final sway = 6 + rnd.nextDouble() * 14;
      final phase = rnd.nextDouble() * 2 * pi;
      final y = (y0 + speed * t) % (size.height + 8) - 4;
      final x = (x0 + sin(t * 0.6 + phase) * sway) % size.width;
      canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..color = (light ? const Color(0xFF86AEDB) : Colors.white)
                .withValues(alpha: 0.25 + r * 0.13));
    }
  }

  @override
  bool shouldRepaint(_FlakesPainter old) => old.light != light;
}

/// Гирлянда под заголовком.
class Garland extends StatelessWidget implements PreferredSizeWidget {
  const Garland({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(14);

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: const Size(double.infinity, 14), painter: _GarlandPainter());
}

class _GarlandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const span = 72.0; // провис от гвоздика до гвоздика
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = AppColors.textDim.withValues(alpha: 0.6);
    final colors = [
      AppColors.red,
      AppColors.yellow,
      AppColors.green,
      AppColors.blue
    ];
    var bulb = 0;
    for (var x = -10.0; x < size.width; x += span) {
      canvas.drawPath(
          Path()
            ..moveTo(x, 1)
            ..quadraticBezierTo(x + span / 2, 11, x + span, 1),
          wire);
      for (final k in const [0.2, 0.5, 0.8]) {
        // точка на той же параболе
        final at = Offset(x + span * k, 1 + 20 * k * (1 - k));
        final color = colors[bulb++ % colors.length];
        canvas.drawCircle(at + const Offset(0, 4), 5,
            Paint()..color = color.withValues(alpha: 0.22));
        canvas.drawOval(
            Rect.fromCenter(
                center: at + const Offset(0, 4), width: 5, height: 7),
            Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) => false;
}
