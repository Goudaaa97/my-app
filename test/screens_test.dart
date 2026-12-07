import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/screens_today.dart';
import 'package:elhadid/screens_food.dart';
import 'package:elhadid/screens_coach.dart';
import 'package:elhadid/screens_me.dart';
import 'package:elhadid/screens_auth.dart';
import 'package:elhadid/extras.dart';
import 'package:elhadid/main.dart';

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

  testWidgets('food tab renders', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(FoodTab(st)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('log tab renders empty state', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(LogTab(st)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('coach tab renders', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(CoachTab(st)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('me tab renders', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(MeTab(st)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('auth screen renders', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(wrap(AuthScreen(st)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding renders all three pages', (tester) async {
    final st = await boot(tester);
    st.onb = 0;
    await tester.pumpWidget(wrap(Onboarding(st)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(tr('التالي')).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(tr('التالي')).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('how sheet renders the figure for every exercise', (tester) async {
    final st = await boot(tester);
    for (final k in E.keys) {
      await tester.pumpWidget(wrap(Stack(children: [HowSheet(st, k, 0, () {})])));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull, reason: 'exercise $k');
    }
  });

  testWidgets('root shell switches tabs from the drawer', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(MaterialApp(
      home: PalScope(
        pal: DarkPal,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Material(color: DarkPal.bg, child: Root(st)),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
    for (final label in ['التمارين', 'الأكل', 'السجل', 'المدرب', 'بياناتي', 'النهارده']) {
      await tester.tap(find.byKey(const Key('menuBtn')).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(tr(label)).last);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'tab $label');
    }
  });

  testWidgets('rest overlay shows the countdown', (tester) async {
    RestTimer.i.start(5);
    await tester.pumpWidget(wrap(Stack(children: const [RestOverlay()])));
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.takeException(), isNull);
    RestTimer.i.stop();
  });

  testWidgets('light theme renders', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(MaterialApp(
      home: PalScope(
        pal: LightPal,
        child: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: TodayTab(st))),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('english mode renders the main tabs', (tester) async {
    final st = await boot(tester);
    await tester.runAsync(() async => st.setLang('en'));
    await tester.pumpWidget(MaterialApp(
      home: PalScope(
        pal: DarkPal,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Material(color: DarkPal.bg, child: Root(st)),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
    Lang.en = false;
  });

  testWidgets('tour and achievement dialog render', (tester) async {
    final st = await boot(tester);
    st.tour = 0;
    await tester.pumpWidget(wrap(Stack(children: [
      Tour(st, (t) {}),
      AchDialog(st, (t: 'أول جلسة!', d: 'بدأت الرحلة. أول جلسة اتسجّلت، والجاية أسهل.')),
    ])));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.takeException(), isNull);
    st.tour = -1;
  });
}
