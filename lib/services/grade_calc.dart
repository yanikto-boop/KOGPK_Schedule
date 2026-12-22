/// Калькулятор среднего балла. Цель задаётся в десятых (45 = 4,5), счёт
/// целочисленный, чтобы 4,5 не превращалось в 4,4999.
class GradeCalc {
  /// Сколько оценок [g] подряд нужно получить, чтобы средний стал не ниже
  /// цели. 0 — уже есть; null — такими оценками цели не достичь.
  static int? needed(int sum, int count, int g, int target10) {
    if (count > 0 && 10 * sum >= target10 * count) return 0;
    final gain = 10 * g - target10;
    if (count == 0) return gain >= 0 ? 1 : null;
    final lack = target10 * count - 10 * sum;
    if (gain <= 0) return null;
    return (lack + gain - 1) ~/ gain;
  }

  /// Сколько оценок [g] ещё можно получить, не опустившись ниже цели.
  /// null — сколько угодно (оценка не ниже цели).
  static int? spare(int sum, int count, int g, int target10) {
    if (count == 0 || 10 * sum < target10 * count) return 0;
    final loss = target10 - 10 * g;
    if (loss <= 0) return null;
    return (10 * sum - target10 * count) ~/ loss;
  }

  /// Ближайшая цель выше текущего среднего: 2,5 → 3,5 → 4,5.
  static int nextTarget(int sum, int count) {
    for (final t in const [25, 35, 45]) {
      if (10 * sum < t * count) return t;
    }
    return 45;
  }

  /// «Нужна ещё 1 пятёрка», но «нужно ещё 2 пятёрки».
  static String need(int n, int grade) =>
      '${n % 10 == 1 && n % 100 != 11 ? 'Нужна' : 'Нужно'} ещё ${count(n, grade)}';

  /// 1 пятёрка, 2 пятёрки, 5 пятёрок.
  static String count(int n, int grade) {
    const forms = {
      5: ['пятёрка', 'пятёрки', 'пятёрок'],
      4: ['четвёрка', 'четвёрки', 'четвёрок'],
      3: ['тройка', 'тройки', 'троек'],
      2: ['двойка', 'двойки', 'двоек'],
    };
    final f = forms[grade]!;
    final d = n % 10, dd = n % 100;
    final i = d == 1 && dd != 11
        ? 0
        : (d >= 2 && d <= 4 && (dd < 12 || dd > 14) ? 1 : 2);
    return '$n ${f[i]}';
  }
}
