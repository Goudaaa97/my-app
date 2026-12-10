// سكريبت مش جزء من التستات العادية: بيطلع صور الشاشات للمراجعة.
// التشغيل: flutter test tool/shots_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/add_exercise_sheet.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';

import '../test/test_fonts.dart';

Future<Store> boot(WidgetTester tester) async {
  final st = Store();
  await tester.runAsync(() async {
    await st.init();
    await st.loadSite();
  });
  st.onb = -1;
  st.tour = -1;
  return st;
}

Widget shell(Store st, {bool en = false}) => AnimatedBuilder(
      animation: st,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: PalScope(
          pal: DarkPal,
          child: Directionality(
            textDirection: en ? TextDirection.ltr : TextDirection.rtl,
            child: Material(color: DarkPal.bg, child: Root(st)),
          ),
        ),
      ),
    );

/// صور الـasset بتتحوّل لصورة جاهزة في التست بس بعد runAsync.
Future<void> precacheAvatar(WidgetTester tester) async {
  final ctx = tester.element(find.byType(MaterialApp));
  await tester.runAsync(() async {
    for (final f in const [
      'rafiq-neutral',
      'rafiq-encouraging',
      'rafeeqa-neutral',
      'rafeeqa-encouraging',
    ]) {
      await precacheImage(AssetImage('assets/coach/$f.png'), ctx);
    }
  });
  await tester.pump();
}

void main() {
  setUpAll(loadAppFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.en = false;
    Lang.fem = false;
  });
  tearDown(() {
    Lang.en = false;
    Lang.fem = false;
  });

  testWidgets('shots', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));
    await precacheAvatar(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/01-ar-page.png'));

    // القايمة في العربي
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/02-ar-drawer.png'));
    await tester.tapAt(const Offset(20, 400));
    await tester.pumpAndSettle();

    // التشجيع بعد مجموعة
    st.cheer('set');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/03-ar-cheer.png'));

    // كارت التمرين بعد السكرول: زرار «شيله من المقترح» و«+ مجموعة» و«بدّل التمرين»
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/19-ar-card.png'));
    await tester.pump(const Duration(seconds: 3));

    // زرار اضافة تمرين
    await tester.tap(find.byKey(const Key('addExPill')));
    await tester.pumpAndSettle();
    expect(find.byType(AddExerciseSheet), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/04-ar-addex.png'));
    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
  });

  testWidgets('shots en', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    Lang.en = true;
    await tester.pumpWidget(shell(st, en: true));
    await tester.pump(const Duration(milliseconds: 80));
    await precacheAvatar(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/05-en-page.png'));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/06-en-drawer.png'));
    await tester.tapAt(const Offset(370, 400));
    await tester.pumpAndSettle();

    Future<void> shot(String tab, String name) async {
      st.tabReq = tab;
      st.bump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name'));
    }

    await shot('lib', '07-en-lib.png');
    await shot('food', '08-en-food.png');
    await shot('log', '09-en-log.png');
    await shot('me', '10-en-me.png');
    await shot('ai', '11-en-coach.png');
    await shot('day', '12-en-today.png');

    await tester.tap(find.byKey(const Key('addExPill')));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/13-en-addex.png'));
  });

  testWidgets('shots ar female', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    st.P['sex'] = 'f';
    st.syncSex();
    st.bump();
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));
    await precacheAvatar(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/14-ar-f-page.png'));

    st.cheer('set');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/15-ar-f-cheer.png'));
    await tester.pump(const Duration(seconds: 3));

    st.tabReq = 'ai';
    st.bump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/16-ar-f-coach.png'));

    st.tabReq = 'lib';
    st.bump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/17-ar-f-lib.png'));

    st.tabReq = 'food';
    st.bump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/18-ar-f-food.png'));
  });
}
