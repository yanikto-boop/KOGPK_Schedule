// Калькулятор среднего, заметки к парам, уведомление о паре и снег.
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_app/api.dart';
import 'package:schedule_app/services/countdown_timeline.dart';
import 'package:schedule_app/services/grade_calc.dart';
import 'package:schedule_app/services/notes.dart';
import 'package:schedule_app/snow_pile.dart';
import 'package:schedule_app/widgets.dart';
import 'package:schedule_app/winter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('калькулятор', () {
    test('сколько пятёрок до 4,5 — перебором', () {
      for (var count = 1; count <= 8; count++) {
        for (var sum = 2 * count; sum <= 5 * count; sum++) {
          for (final t in [25, 35, 45]) {
            var k = 0;
            while (10 * (sum + 5 * k) < t * (count + k)) {
              k++;
            }
            expect(GradeCalc.needed(sum, count, 5, t), k,
                reason: 'sum=$sum count=$count t=$t');
          }
        }
      }
    });

    test('ровно 4,5 уже достаточно', () {
      expect(GradeCalc.needed(9, 2, 5, 45), 0);
    });

    test('четвёрками до 4,5 не дотянуть', () {
      expect(GradeCalc.needed(12, 3, 4, 45), isNull);
    });

    test('запас: сколько четвёрок можно получить', () {
      // 5,5,5,5: ещё четыре четвёрки дают ровно 4,5
      expect(GradeCalc.spare(20, 4, 4, 45), 4);
      expect(GradeCalc.spare(20, 4, 5, 45), isNull);
      expect(GradeCalc.spare(8, 2, 4, 45), 0);
    });

    test('склонения', () {
      expect(GradeCalc.count(1, 5), '1 пятёрка');
      expect(GradeCalc.count(3, 4), '3 четвёрки');
      expect(GradeCalc.count(5, 5), '5 пятёрок');
      expect(GradeCalc.count(11, 5), '11 пятёрок');
      expect(GradeCalc.count(21, 5), '21 пятёрка');
      expect(GradeCalc.need(1, 5), 'Нужна ещё 1 пятёрка');
      expect(GradeCalc.need(2, 4), 'Нужно ещё 2 четвёрки');
      expect(GradeCalc.need(11, 5), 'Нужно ещё 11 пятёрок');
    });
  });

  group('заметки', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      NotesService.items.value = {};
    });

    test('разовая и постоянная, пустая стирает', () async {
      await NotesService.save('2026-12-23', 'Физкультура',
          once: 'принести форму', always: 'зал 2');
      expect(NotesService.text('2026-12-23', 'физкультура '),
          'принести форму · зал 2');
      expect(NotesService.text('2026-12-24', 'Физкультура'), 'зал 2');
      await NotesService.save('2026-12-23', 'Физкультура',
          once: '  ', always: '');
      expect(NotesService.items.value, isEmpty);
    });

    test('переживают перезапуск, старые разовые убираются', () async {
      await NotesService.save('2020-01-01', 'Матан', once: 'старое', always: '');
      await NotesService.save(null, 'Матан', once: '', always: 'тетрадь');
      NotesService.items.value = {};
      await NotesService.load();
      expect(NotesService.items.value.values, ['тетрадь']);
    });
  });

  group('уведомление о паре', () {
    Lesson lesson(String num, String time, String subject, String room) =>
        Lesson(num, time, [Subgroup(subject: subject, room: room)]);
    final day = DaySchedule('14 сентября 2026, понедельник', '2026-09-14', [
      lesson('1', '08:00 - 08:45 08:55 - 09:40', 'Матан', '301'),
      lesson('2', '09:50 - 10:35 10:45 - 11:30', 'Физра', 'спортзал'),
    ]);
    DateTime at(int h, int m, [int d = 14]) => DateTime(2026, 9, d, h, m);
    final ps = CountdownTimeline.build([day], at(0, 0),
        notes: (date, subject) => subject == 'Физра' ? 'принести форму' : '');
    WidgetPhase phase(DateTime t) =>
        ps.firstWhere((p) => !t.isBefore(p.from) && t.isBefore(p.to));

    test('до пар — первая пара и кабинет', () {
      expect(phase(at(7, 30)).noteTitle, 'Первая: 301 · Матан');
      expect(phase(at(7, 30)).noteBody, 'начало в 08:00');
    });

    test('во время пары — куда идти дальше, с заметкой', () {
      final p = phase(at(8, 10));
      expect(p.noteTitle, 'Дальше: спортзал · Физра');
      expect(p.noteBody, 'в 09:50 · идёт 1 пара\n📝 принести форму');
    });

    test('на перемене и на последней паре', () {
      expect(phase(at(9, 45)).noteTitle, 'Следующая: спортзал · Физра');
      expect(phase(at(10, 0)).noteTitle, 'Последняя пара: спортзал · Физра');
    });

    test('в дальние дни уведомление не висит', () {
      final far = CountdownTimeline.build([day], at(12, 0, 10));
      WidgetPhase p(DateTime t) =>
          far.firstWhere((p) => !t.isBefore(p.from) && t.isBefore(p.to));
      expect(p(at(13, 0, 10)).noteTitle, isEmpty);
      expect(p(at(13, 0, 13)).noteTitle, 'Первая: 301 · Матан');
      expect(p(at(13, 0, 13)).noteBody, 'Завтра в 08:00');
    });
  });

  group('снег', () {
    test('только в декабре и январе, дни до Нового года', () {
      expect(Winter.inSeason(DateTime(2026, 12, 22)), isTrue);
      expect(Winter.inSeason(DateTime(2027, 1, 10)), isTrue);
      expect(Winter.inSeason(DateTime(2027, 2, 1)), isFalse);
    });

    test('до Нового года: дни, за трое суток часы, по UTC+5', () {
      // 16:45 по времени колледжа = 11:45 UTC
      String at(int day, int h, [int m = 0]) =>
          Winter.newYearText(DateTime.utc(2026, 12, day, h - 5, m));
      expect(at(22, 16, 45), '🎄 До Нового года 10 дней');
      expect(at(28, 23), '🎄 До Нового года 4 дня');
      expect(at(29, 0), '🎄 До Нового года 72 часа');
      expect(at(29, 16, 45), '🎄 До Нового года 55 часов');
      expect(at(31, 3), '🎄 До Нового года 21 час');
      expect(at(31, 23, 15), '🎄 До Нового года 45 минут');
      expect(at(32, 0), '🎄 С Новым годом!');
    });

    SnowPile pile(double level, [double width = 336]) =>
        SnowPile(3)..resize(width, level);

    test('сначала карточка чистая, потом снег накапливается', () {
      final p = pile(0);
      expect(p.total, 0);
      expect(p.path(radius: 14, depth: 7, drips: 7).getBounds().isEmpty, isTrue);
      final rnd = Random(1);
      for (var i = 0; i < 50; i++) {
        p.grow(0.01, rnd);
      }
      final half = p.total;
      expect(half, greaterThan(0));
      for (var i = 0; i < 500; i++) {
        p.grow(0.01, rnd);
      }
      expect(p.total, greaterThan(half));
      for (var i = 0; i < p.h.length; i++) {
        expect(p.h[i], closeTo(p.limit[i], 1e-9));
      }
    });

    test('при наклоне снег съезжает в нужную сторону и сваливается', () {
      for (final dir in [-1, 1]) {
        final p = pile(1);
        final before = p.total;
        var fallen = p.slide(dir, 10);
        // ничего не пропало: что не на карточке, то свалилось
        expect(p.total + fallen, closeTo(before, 1e-6));
        // со стороны, откуда уехало, карточка голая
        final high = dir > 0 ? p.h.take(10) : p.h.skip(p.h.length - 10);
        expect(high.every((v) => v == 0), isTrue);
        for (var i = 0; i < 40; i++) {
          fallen += p.slide(dir, 3);
        }
        expect(p.total, 0);
        expect(fallen, closeTo(before, 1e-6));
      }
    });

    test('снег лежит на верхней кромке и не уходит вниз по карточке', () {
      for (var seed = 0; seed < 40; seed++) {
        for (final w in [42.0, 336.0]) {
          final b = (SnowPile(seed)..resize(w, 1))
              .path(radius: 14, depth: 7, drips: 7)
              .getBounds();
          expect(b.top, lessThan(0));
          expect(b.top, greaterThan(-13));
          expect(b.bottom, lessThan(12));
          expect(b.left, greaterThan(-1));
          expect(b.right, lessThan(w + 1));
        }
      }
    });

    testWidgets('снегопад насыпает, наклон стряхивает', (tester) async {
      MockStreamHandlerEventSink? sensor;
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
          const EventChannel('com.kogpk.schedule/tilt'),
          MockStreamHandler.inline(onListen: (_, sink) {
            sensor = sink;
          }));
      Winter.level = 0;
      Winter.enabled.value = true;
      addTearDown(() => Winter.enabled.value = false);
      await tester.pumpWidget(const MaterialApp(
          home: Stack(children: [
        Center(
            child: SnowCap(child: SizedBox(width: 300, height: 100))),
        Positioned.fill(child: Snowfall()),
      ])));
      Future<void> run(int seconds) async {
        for (var i = 0; i < seconds * 25; i++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
      }

      double snow() => Winter.piles.single.total;
      await run(1);
      final start = snow();
      await run(8);
      expect(snow(), greaterThan(start * 3));

      // стоит ровно — снег никуда не девается
      sensor!.success([0.1, 0.99]);
      final kept = snow();
      await run(1);
      expect(snow(), greaterThanOrEqualTo(kept));

      for (var i = 0; i < 20; i++) {
        sensor!.success([0.8, 0.6]);
      }
      await run(4);
      expect(snow(), 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    // как при настоящем запуске: дерево построено, а первый тик анимации
    // приходит раньше первой раскладки экрана
    testWidgets('снегопад идёт сразу после запуска приложения', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
          const EventChannel('com.kogpk.schedule/tilt'),
          MockStreamHandler.inline(onListen: (_, sink) {}));
      Winter.level = 0;
      Winter.enabled.value = true;
      addTearDown(() => Winter.enabled.value = false);
      tester.binding.attachRootWidget(tester.binding.wrapWithDefaultView(
          const MaterialApp(
              home: Stack(children: [
        Center(child: SnowCap(child: SizedBox(width: 300, height: 100))),
        Positioned.fill(child: Snowfall()),
      ]))));
      // как runApp: дерево строится сразу, раскладка — только в следующем кадре
      tester.binding.buildOwner!.buildScope(tester.binding.rootElement!);
      tester.binding.scheduleFrame();
      for (var i = 0; i < 100; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(tester.takeException(), isNull);
      expect(Winter.level, greaterThan(0.05));
      expect(Winter.piles.single.total, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('снег не мешает нажатиям по паре', (tester) async {
      SharedPreferences.setMockInitialValues({});
      Winter.enabled.value = true;
      addTearDown(() => Winter.enabled.value = false);
      final data = ScheduleData('Расписание', [
        DaySchedule('9 января 2030, среда', '2030-01-09', [
          Lesson('1', '08:00 - 09:40',
              [Subgroup(subject: 'Матан', room: '301')]),
        ]),
      ]);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ScheduleDayList(data: data, onRefresh: () async {}))));
      await tester.tap(find.text('Матан'));
      await tester.pumpAndSettle();
      expect(find.text('Только на эту пару'), findsOneWidget);
    });
  });
}
