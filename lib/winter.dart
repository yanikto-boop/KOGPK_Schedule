import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'snow_pile.dart';
import 'theme.dart';

/// Новогоднее оформление: снегопад и снег, который копится на карточках.
class Winter {
  static const _key = 'winter_decor';

  /// Показывать ли снег сейчас (сезон и не выключен в настройках).
  static final enabled = ValueNotifier<bool>(false);

  /// Сколько снега уже нападало, 0..1: столько получит новая карточка.
  static double level = 0;

  static final _caps = <_SnowCapState>{};
  static int _frame = 0;

  @visibleForTesting
  static Iterable<SnowPile> get piles =>
      [for (final c in _caps) if (c._pile != null) c._pile!];

  static bool inSeason(DateTime now) => now.month == 12 || now.month == 1;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    level = 0; // при запуске карточки чистые, снег копится на глазах
    enabled.value = inSeason(DateTime.now()) && (p.getBool(_key) ?? true);
  }

  static Future<void> setEnabled(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_key, v);
    level = 0;
    enabled.value = v;
  }

  /// Надпись про Новый год. Считаем по времени колледжа (UTC+5), чтобы
  /// отсчёт не зависел от часового пояса телефона; за трое суток — в часах.
  static String newYearText(DateTime now) {
    final t = now.toUtc().add(const Duration(hours: 5));
    if (t.month == 1) return '🎄 С Новым годом!';
    final newYear = DateTime.utc(t.year + 1);
    final left = newYear.difference(t);
    final String rest;
    if (left > const Duration(days: 3)) {
      rest = _plural(
          newYear.difference(DateTime.utc(t.year, t.month, t.day)).inDays,
          ('день', 'дня', 'дней'));
    } else if (left.inHours >= 1) {
      rest = _plural(left.inHours, ('час', 'часа', 'часов'));
    } else {
      rest = _plural(max(1, left.inMinutes), ('минута', 'минуты', 'минут'));
    }
    return '🎄 До Нового года $rest';
  }

  static String _plural(int n, (String, String, String) forms) {
    final d = n % 10, dd = n % 100;
    final word = d == 1 && dd != 11
        ? forms.$1
        : (d >= 2 && d <= 4 && (dd < 12 || dd > 14) ? forms.$2 : forms.$3);
    return '$n $word';
  }
}

/// Строка «До Нового года …», сама обновляется.
class NewYearLine extends StatefulWidget {
  const NewYearLine({super.key});
  @override
  State<NewYearLine> createState() => _NewYearLineState();
}

class _NewYearLineState extends State<NewYearLine> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
        const Duration(seconds: 20), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Center(
          child: Text(Winter.newYearText(DateTime.now()),
              style: TextStyle(color: AppColors.textDim, fontSize: 13)),
        ),
      );
}

/// Снег на верхней кромке [child]. Рисуется поверх и чуть выше самой
/// карточки, нажатиям не мешает.
class SnowCap extends StatefulWidget {
  final Widget child;
  final int seed; // чтобы у соседних карточек сугробы различались
  final double radius; // скругление карточки
  final double depth; // высота обычного слоя над кромкой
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
  State<SnowCap> createState() => _SnowCapState();
}

class _SnowCapState extends State<SnowCap> {
  SnowPile? _pile;

  @override
  void initState() {
    super.initState();
    Winter._caps.add(this);
    Winter.enabled.addListener(_onToggle);
  }

  void _onToggle() => setState(() {
        if (!Winter.enabled.value) {
          _pile?.dispose();
          _pile = null;
        }
      });

  @override
  void dispose() {
    Winter._caps.remove(this);
    Winter.enabled.removeListener(_onToggle);
    _pile?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = Winter.enabled.value;
    // дерево не меняется при выключении — состояние карточек сохраняется
    return CustomPaint(
      foregroundPainter: on
          ? _SnowCapPainter(
              _pile ??= SnowPile(widget.seed),
              radius: widget.radius,
              depth: widget.depth,
              drip: widget.drip,
              light: Theme.of(context).brightness == Brightness.light,
              ratio: min(3, MediaQuery.devicePixelRatioOf(context)))
          : null,
      child: widget.child,
    );
  }
}

/// Объёмный снег: тень, холодный низ, освещённый верх, крупинки и пушок.
/// Всё это один раз рисуется в картинку, потом только выводится.
class _SnowCapPainter extends CustomPainter {
  final SnowPile pile;
  final double radius;
  final double depth;
  final double drip;
  final bool light;
  final double ratio; // пикселей экрана в точке
  _SnowCapPainter(
    this.pile, {
    required this.radius,
    required this.depth,
    required this.drip,
    required this.light,
    required this.ratio,
  }) : super(repaint: pile);

  static const _side = 6.0; // поля картинки вокруг карточки

  @override
  void paint(Canvas canvas, Size size) {
    pile
      ..resize(size.width, Winter.level)
      ..paintedAt = Winter._frame;
    if (pile.total == 0) return;
    final top = depth * 1.9 + 6;
    final area = Size(size.width + _side * 2, top + drip + radius + 6);
    final key = (pile.version, radius, depth, drip, light, ratio);
    if (pile.imageKey != key || pile.image == null) {
      final recorder = ui.PictureRecorder();
      final c = Canvas(recorder)
        ..scale(ratio)
        ..translate(_side, top);
      _draw(c, size.width);
      final picture = recorder.endRecording();
      pile.image?.dispose();
      pile.image = picture.toImageSync(
          (area.width * ratio).ceil(), (area.height * ratio).ceil());
      pile.imageKey = key;
      picture.dispose();
    }
    final image = pile.image!;
    canvas.drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        Offset(-_side, -top) &
            Size(image.width / ratio, image.height / ratio),
        Paint()..filterQuality = FilterQuality.medium);
  }

  Paint _soft(Color color, double blur) => Paint()
    ..color = color
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

  void _draw(Canvas canvas, double width) {
    final runs = pile.runs(radius: radius, depth: depth, drips: drip);
    final snow = pile.path(radius: radius, depth: depth, drips: drip);

    // мягкая тень на карточке
    canvas.drawPath(snow.shift(const Offset(0, 2.6)),
        _soft(Color(light ? 0x66557FAE : 0x73000000), 2.4));
    // сама масса: сверху белая, к низу голубеет
    canvas.drawPath(
        snow,
        Paint()
          ..shader = ui.Gradient.linear(
              Offset(0, -depth), Offset(0, drip * 0.8 + 1), const [
            Color(0xFFFFFFFF),
            Color(0xFFEAF2FC),
            Color(0xFFBCD0EA),
          ], const [
            0,
            0.55,
            1
          ])
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.5));

    canvas
      ..save()
      ..clipPath(snow);
    // холодная тень по краям изнутри — объём
    canvas.drawPath(
        snow.shift(const Offset(0, -1.2)),
        _soft(Color(light ? 0xB36C93C4 : 0x995F86B8), 1.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    // свет сверху
    for (final run in runs) {
      final line = Path()
        ..moveTo(run.top.first.dx, run.top.first.dy + 2.2);
      SnowPile.smooth(line, [for (final p in run.top) p.translate(0, 2.2)]);
      canvas.drawPath(
          line,
          _soft(const Color(0xF2FFFFFF), 1.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8);
    }
    // крупинки: видны там, где их накрыл снег, и едут вместе с ним
    final rnd = Random(pile.seed + 77);
    final bright = <Offset>[], cold = <Offset>[];
    for (var i = 0; i < width * depth / 9; i++) {
      final at = Offset((rnd.nextDouble() * width + pile.moved) % width,
          -depth * 1.6 + rnd.nextDouble() * (depth * 1.6 + drip));
      (i.isEven ? bright : cold).add(at);
    }
    final grain = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.1;
    canvas
      ..drawPoints(ui.PointMode.points, bright,
          grain..color = const Color(0xFFFFFFFF))
      ..drawPoints(
          ui.PointMode.points, cold, grain..color = const Color(0x6689ABD6))
      ..restore();

    // пушистый неровный край: рыхлые комочки по верхней линии
    final fluff = Random(pile.seed + 5);
    final soft = _soft(const Color(0xD9FFFFFF), 0.8);
    for (final run in runs) {
      for (final p in run.top.skip(1).take(run.top.length - 2)) {
        for (var k = 0; k < 2; k++) {
          canvas.drawCircle(
              p.translate((fluff.nextDouble() - 0.5) * 6,
                  0.6 + fluff.nextDouble() * 1.6),
              0.7 + fluff.nextDouble() * 1.5,
              soft);
        }
      }
    }
    if (light) {
      // на белой карточке без контура снег теряется
      canvas.drawPath(
          snow,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.7
            ..color = const Color(0x998DB4DF));
    }
  }

  @override
  bool shouldRepaint(_SnowCapPainter old) =>
      old.pile != pile ||
      old.radius != radius ||
      old.depth != depth ||
      old.drip != drip ||
      old.light != light ||
      old.ratio != ratio;
}

/// Комок, свалившийся с карточки.
class _Clump {
  Offset at;
  Offset speed;
  final double r;
  final List<(Offset, double)> bits; // из чего слеплен: смещение и размер
  double age = 0;
  _Clump(this.at, this.speed, this.r, Random rnd)
      : bits = [
          for (var i = 0; i < 5; i++)
            (
              Offset(rnd.nextDouble() * 2.2 - 1.1, rnd.nextDouble() * 1.6 - 0.8),
              0.25 + rnd.nextDouble() * 0.5
            )
        ];
}

/// Падающие снежинки поверх экрана. Отсюда же снег копится на карточках,
/// а при наклоне телефона съезжает с них и сваливается.
class Snowfall extends StatefulWidget {
  const Snowfall({super.key});
  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// За сколько секунд сугробы вырастают полностью.
  static const _growSeconds = 40.0;

  /// Наклон, с которого снег трогается с места (около 22°).
  static const _slideFrom = 0.38;

  static const _tiltChannel = EventChannel('com.kogpk.schedule/tilt');

  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  final _clumps = <_Clump>[];
  final _rnd = Random();
  Duration _prev = Duration.zero;
  StreamSubscription<dynamic>? _tilt;
  Offset _gravity = const Offset(0, 1); // куда «вниз» на экране
  double _wind = 0; // насколько снежинки снесло наклоном

  @override
  void initState() {
    super.initState();
    Winter.enabled.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // в фоне датчик не нужен
    if (state == AppLifecycleState.resumed) {
      _listenTilt(_ticker.isActive);
    } else if (state == AppLifecycleState.paused) {
      _listenTilt(false);
    }
  }

  void _listenTilt(bool on) {
    if (!on) {
      _tilt?.cancel();
      _tilt = null;
      _gravity = const Offset(0, 1);
      return;
    }
    // датчик подключён только в Android-части приложения
    if (_tilt != null || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _tilt = _tiltChannel.receiveBroadcastStream().listen((e) {
      final v = e as List;
      final now =
          Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
      // сглаживаем: от тряски в автобусе снег сыпаться не должен
      _gravity = Offset.lerp(_gravity, now, 0.25)!;
    }, onError: (_) {});
  }

  void _sync() {
    if (!mounted) return;
    // «Убрать анимации» в телефоне: сугробы сразу целиком, без снегопада
    final still = MediaQuery.of(context).disableAnimations;
    final run = Winter.enabled.value && !still;
    if (Winter.enabled.value && still) {
      Winter.level = 1;
      for (final c in Winter._caps) {
        c._pile?.fill(1);
      }
    }
    if (run && !_ticker.isActive) {
      _prev = Duration.zero;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
      _clumps.clear();
    }
    _listenTilt(run);
    setState(() {});
  }

  void _tick(Duration elapsed) {
    // после паузы кадров не было — не насыпаем всё разом
    final dt = min(0.05, (elapsed - _prev).inMicroseconds / 1e6);
    _prev = elapsed;
    Winter._frame++;

    final side = _gravity.dx.abs();
    final upside = _gravity.dy < -0.5;
    if (upside) {
      Winter.level = max(0, Winter.level - dt * 2);
      for (final c in Winter._caps) {
        final pile = c._pile;
        if (pile != null) _drop(c, pile.shake(min(1, dt * 4)), 0);
      }
    } else if (side > _slideFrom) {
      final force = min(1.0, (side - _slideFrom) / 0.4);
      final dir = _gravity.dx > 0 ? 1 : -1;
      final cols = (50 + 330 * force) * dt / SnowPile.colWidth;
      Winter.level = max(0, Winter.level - dt * (0.3 + 1.2 * force));
      for (final c in Winter._caps) {
        final pile = c._pile;
        if (pile != null) _drop(c, pile.slide(dir, cols), dir);
      }
    } else {
      final amount = dt / _growSeconds;
      Winter.level = min(1, Winter.level + amount);
      for (final c in Winter._caps) {
        c._pile?.grow(amount, _rnd);
      }
    }

    final down = _gravity.distance < 0.3 ? const Offset(0, 1) : _gravity;
    for (final c in _clumps) {
      c.speed += Offset(down.dx * 0.4, down.dy) * (900 * dt);
      c.at += c.speed * dt;
      c.age += dt;
    }
    // при запуске первый тик приходит раньше раскладки: context.size тут
    // бросает исключение, и тикер замирает до выключения снега
    final own = context.findRenderObject();
    final height =
        own is RenderBox && own.hasSize ? own.size.height : double.infinity;
    _clumps.removeWhere((c) => c.age > 1.6 || c.at.dy > height + 20);
    _wind += _gravity.dx * dt;
    _time.value += dt;
  }

  double _debt = 0; // свалившееся, что ещё не набралось на комок

  /// Комки у того края карточки, с которого съехал снег.
  void _drop(_SnowCapState cap, double fallen, int dir) {
    // карточки не на экране (другая вкладка, прокручены) комков не дают
    if (fallen <= 0 || Winter._frame - cap._pile!.paintedAt > 3) return;
    final box = cap.context.findRenderObject();
    final own = context.findRenderObject();
    if (box is! RenderBox || own is! RenderBox) return;
    if (!box.attached || !box.hasSize || !own.hasSize) return;
    final origin = own.globalToLocal(box.localToGlobal(Offset.zero));
    for (_debt += fallen; _debt >= 1.3 && _clumps.length < 140; _debt -= 1.3) {
      // чуть внутри карточки: у самого края экрана комки не было бы видно
      final x = dir == 0
          ? _rnd.nextDouble() * box.size.width
          : (dir > 0 ? box.size.width : 0) - dir * _rnd.nextDouble() * 16;
      _clumps.add(_Clump(
          origin + Offset(x, _rnd.nextDouble() * 5 - 3),
          Offset(dir * (8 + _rnd.nextDouble() * 35), _rnd.nextDouble() * 60),
          1.2 + _rnd.nextDouble() * 2.6,
          _rnd));
    }
    if (_clumps.length >= 140) _debt = 0;
  }

  @override
  void dispose() {
    Winter.enabled.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    _listenTilt(false);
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
          painter: _FlakesPainter(this,
              light: Theme.of(context).brightness == Brightness.light),
        ),
      ),
    );
  }
}

class _FlakesPainter extends CustomPainter {
  final _SnowfallState fall;
  final bool light;
  _FlakesPainter(this.fall, {required this.light}) : super(repaint: fall._time);

  static const _count = 28;
  static const _far = 22;

  /// Три вида шестилучевых снежинок радиусом 1.
  static final _shapes = [
    _flake(branchAt: 0.55, branch: 0.34),
    _flake(branchAt: 0.68, branch: 0.3, second: 0.38),
    _flake(branchAt: 0.45, branch: 0.42),
  ];

  static Path _flake(
      {required double branchAt, required double branch, double? second}) {
    final p = Path();
    for (var k = 0; k < 6; k++) {
      final a = k * pi / 3;
      final dir = Offset(cos(a), sin(a));
      p
        ..moveTo(0, 0)
        ..lineTo(dir.dx, dir.dy);
      for (final (from, len) in [
        (branchAt, branch),
        if (second != null) (second, branch * 0.7),
      ]) {
        for (final side in const [-1, 1]) {
          final b = a + side * pi / 4;
          p
            ..moveTo(dir.dx * from, dir.dy * from)
            ..relativeLineTo(cos(b) * len, sin(b) * len);
        }
      }
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = Random(2027);
    final t = fall._time.value;
    final tone = light ? const Color(0xFF6F9FD6) : Colors.white;
    for (var i = 0; i < _count + _far; i++) {
      // дальние — мелкие и бледные, ближние — крупнее и быстрее
      final far = i >= _count;
      final r = far ? 1.6 + rnd.nextDouble() : 3.0 + rnd.nextDouble() * 4;
      final speed = 16 + r * 5 + rnd.nextDouble() * 10;
      final x0 = rnd.nextDouble() * size.width;
      final y0 = rnd.nextDouble() * size.height;
      final sway = 6 + rnd.nextDouble() * 14;
      final phase = rnd.nextDouble() * 2 * pi;
      final spin = (rnd.nextDouble() - 0.5) * 1.4;
      final y = (y0 + speed * t) % (size.height + 16) - 8;
      // крупные сносит наклоном сильнее — они «ближе»
      final x = (x0 + sin(t * 0.6 + phase) * sway + fall._wind * r * 22) %
          size.width;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(phase + spin * t)
        ..scale(r)
        ..drawPath(
            _shapes[i % _shapes.length],
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = (far ? 0.8 : 1.1) / r
              ..color = tone.withValues(alpha: far ? 0.35 : 0.3 + r * 0.075))
        ..restore();
    }

    for (final c in fall._clumps) {
      final fade = c.age < 1 ? 1.0 : max(0.0, (1.6 - c.age) / 0.6);
      final base = light ? const Color(0xFFB8D2F0) : const Color(0xFFEAF3FF);
      // бледный ореол и россыпь крупинок — у каждого комка своя форма
      canvas.drawCircle(
          c.at, c.r * 1.5, Paint()..color = base.withValues(alpha: 0.18 * fade));
      final p = Paint()..color = base.withValues(alpha: 0.9 * fade);
      for (final (at, r) in c.bits) {
        canvas.drawCircle(c.at + at * c.r, c.r * r, p);
      }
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
