import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/screens_today.dart';
import 'package:elhadid/screens_food.dart';
import 'package:elhadid/screens_me.dart';
import 'package:elhadid/extras.dart';

Future<Store> boot(WidgetTester tester) async {
  final st = Store();
  await tester.runAsync(() async {
    await st.init();
    await st.loadSite();
  });
  return st;
}

Widget wrap(Widget child) => MaterialApp(
      home: PalScope(
        pal: DarkPal,
        child: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: child)),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('ticking a set without weight warns and does not tick', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    final ex = (st.cur!['ex'] as List).whereType<Map>().first as Map<String, dynamic>;
    st.toggleSet(ex, 0);
    expect(st.warnText.isNotEmpty, true);
    expect((st.setsOf(ex).first['d'] as num?)?.toInt(), 0);
  });

  test('ticking a set with weight and reps ticks it and starts the rest timer', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.onRestStart = () => RestTimer.i.start(5);
    final ex = (st.cur!['ex'] as List).whereType<Map>().first as Map<String, dynamic>;
    final s = st.setsOf(ex).first;
    s['w'] = '60';
    s['r'] = '8';
    st.toggleSet(ex, 0);
    expect((st.setsOf(ex).first['d'] as num?)?.toInt(), 1);
    expect(st.warnText.isEmpty, true);
    expect(RestTimer.i.left, 5);
    RestTimer.i.stop();
  });

  test('quick food entry updates today totals and can be removed', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.addFood('3 بيضات مسلوقة', 215, 19);
    expect(st.foodToday().length, 1);
    expect(st.foodToday().first['k'], 215);
    st.delFood(0);
    expect(st.foodToday().length, 0);
  });

  test('recording body weight updates the profile weight and history', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.addWeight(82.5);
    expect(st.P['w'], 82.5);
    expect(((st.P['weights'] as List).first as Map)['w'], 82.5);
    st.addWeight(10);
    expect(st.P['w'], 82.5);
  });

  test('adding a goal stores it with the current weight as the start', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.addGoal('bw', 78, null);
    final goals = (st.P['goals'] as List).whereType<Map>().toList();
    expect(goals.length, 1);
    expect(goals.first['type'], 'bw');
    expect(goals.first['start'], st.curW());
    st.delGoal(0);
    expect((st.P['goals'] as List).length, 0);
  });

  testWidgets('switching theme and language updates the store', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(MeTab(st)));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.runAsync(() async {
      await st.setTheme('light');
      await st.setLang('en');
    });
    expect(st.themeMode, 'light');
    expect(Lang.en, true);
    await tester.runAsync(() async => st.setLang('ar'));
    expect(Lang.en, false);
  });

  testWidgets('food quick-list tap adds an item', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(FoodTab(st)));
    await tester.pump(const Duration(milliseconds: 60));
    final before = st.foodToday().length;
    await tester.tap(find.text(tr(FQ.first[0] as String)).first);
    await tester.pump(const Duration(milliseconds: 100));
    expect(st.foodToday().length, before + 1);
    expect(tester.takeException(), isNull);
  });

  test('adding a set copies the last weight and keeps the tick state', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    final ex = (st.cur!['ex'] as List).whereType<Map>().first as Map<String, dynamic>;
    final before = st.setsOf(ex).length;
    st.setsOf(ex).last['w'] = '42';
    st.addSet(ex);
    final after = st.setsOf(ex);
    expect(after.length, before + 1);
    expect(after.last['w'], '42');
    expect((after.last['d'] as num?)?.toInt(), 0);
  });
}
