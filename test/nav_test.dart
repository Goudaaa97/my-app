import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/add_exercise_sheet.dart';
import 'package:elhadid/coach_dock.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';

import 'test_fonts.dart';

Future<Store> boot(WidgetTester tester) async {
  final st = Store();
  await tester.runAsync(() async {
    await st.init();
    await st.loadSite();
  });
  return st;
}

/// زي التطبيق الحقيقي: الشجرة بتتبني تاني لما الستور يبلّغ بتغيير.
Widget shell(Store st, {bool en = false}) => AnimatedBuilder(
      animation: st,
      builder: (context, _) => MaterialApp(
        home: PalScope(
          pal: DarkPal,
          child: Directionality(
            textDirection: en ? TextDirection.ltr : TextDirection.rtl,
            child: Material(color: DarkPal.bg, child: Root(st)),
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.en = false;
  });
  tearDown(() => Lang.en = false);

  testWidgets('التنقل في القايمة بس، ومفيش شريط تنقل تحت', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(BottomAppBar), findsNothing);
  });

  testWidgets('القايمة فيها كل التابات ما عدا المدرب', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pump(const Duration(milliseconds: 300));
    for (final label in ['النهارده', 'التمارين', 'الأكل', 'السجل', 'بياناتي']) {
      expect(find.text(tr(label)), findsWidgets, reason: label);
    }
    expect(find.text(tr('المدرب')), findsNothing);
    expect(find.byKey(const Key('coachDock')), findsOneWidget);
  });

  testWidgets('زرار القايمة على نفس جنب الدرج: يمين في العربي وشمال في الإنجليزي', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    final ar = tester.getCenter(find.byKey(const Key('menuBtn')).first);
    expect(ar.dx, greaterThan(390 / 2), reason: 'في العربي الزرار لازم يبقى على اليمين');

    Lang.en = true;
    await tester.pumpWidget(shell(st, en: true));
    await tester.pump(const Duration(milliseconds: 60));
    final en = tester.getCenter(find.byKey(const Key('menuBtn')).first);
    expect(en.dx, lessThan(390 / 2), reason: 'في الإنجليزي الزرار لازم يبقى على الشمال');
  });

  testWidgets('القايمة بتفتح من اليمين في العربي', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byKey(const Key('drawer')));
    expect(r.right, closeTo(390, 1), reason: 'القايمة لازم تلزق في اليمين');
    expect(r.left, greaterThan(1), reason: 'مش بعرض الشاشة كلها');
  });

  testWidgets('القايمة بتفتح من الشمال في الإنجليزي', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    Lang.en = true;
    await tester.pumpWidget(shell(st, en: true));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byKey(const Key('drawer')));
    expect(r.left, closeTo(0, 1), reason: 'القايمة لازم تلزق في الشمال');
  });


  testWidgets('زرار اضافة تمرين في صفحات التمرين بس، وشريط الكوتش في كل الصفحات', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byKey(const Key('addExPill')), findsOneWidget);
    expect(find.byKey(const Key('coachDock')), findsOneWidget);

    for (final tab in ['lib', 'food', 'log', 'me', 'ai']) {
      st.tabReq = tab;
      st.bump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const Key('addExPill')), findsNothing, reason: 'pill should be hidden on ' + tab);
      expect(find.byKey(const Key('coachDock')), findsOneWidget, reason: 'coach bar must stay on ' + tab);
    }

    st.tabReq = 'day';
    st.bump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byKey(const Key('addExPill')), findsOneWidget);
  });
  testWidgets('الدوس على الكوتش بيفتح شات المدرب', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text(CoachDock.hintAr), findsOneWidget);
    await tester.tap(find.byKey(const Key('coachDock')));
    await tester.pumpAndSettle();
    expect(find.text('اسأل المدرب'), findsWidgets);
  });

  testWidgets('زرار اضافة تمرين بيفتح الشيت ويضيف فعلا', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text(CoachDock.addAr), findsOneWidget);
    final k = E.keys.firstWhere((x) => !st.inToday(x, 0));
    await tester.tap(find.byKey(const Key('addExPill')));
    await tester.pumpAndSettle();
    expect(find.byType(AddExerciseSheet), findsOneWidget);
    await tester.tap(find.byKey(Key('addEx-$k')));
    await tester.pumpAndSettle();
    expect(st.inToday(k, 0), isTrue);
  });

  testWidgets('الكوتش بيشجّع في نفس الشريط بعد المجموعة', (tester) async {
    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 60));
    st.cheer('set');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(st.cheerText.isNotEmpty, isTrue);
    expect(find.text(tr(st.cheerText)), findsWidgets);
    expect(find.text(CoachDock.hintAr), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(CoachDock.hintAr), findsOneWidget);
  });
}
