// بوابة الإصدار — بتتشغّل قبل أي نشر.
// التشغيل: flutter test test/startup_gate_test.dart
//
// اللي بتتأكد منه:
//   G1  أول فريم بيطلع بمحتوى فعلي (مش شاشة فاضية) من غير أي استثناء.
//   G2  لو التهيئة المحلية فشلت، التطبيق بيفضل يرسم أول فريم (مش بيقف قبل runApp).
//   G3  من غير نت، الفتح بيوصل لشاشة «مش قادرين نحمّل بياناتك» بزرار محاولة، مش شاشة سودا.
//   G4  العربي بيرسم والنصوص موجودة، من غير overflow.
//   G5  الإنجليزي نفس الحكاية.
// صور الشاشات بتتكتب في test/gate/ للمراجعة بالعين (توفو / قص / RTL).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';
import 'package:elhadid/version.dart';

import 'test_fonts.dart';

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

/// صور الشاشات بتتكتب بس لما GATE_SHOTS=1، عشان الفحص في CI يفضل على السلوك
/// مش على مطابقة بيكسل بين أجهزة مختلفة.
final bool shots = Platform.environment['GATE_SHOTS'] == '1';

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.en = false;
    Lang.fem = false;
  });

  testWidgets('G1 first frame renders real content', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('menuBtn')), findsWidgets,
        reason: 'أول فريم لازم يبان فيه الهيدر ومش شاشة فاضية');
    if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('gate/g1-ar-first-frame.png'));
  });

  testWidgets('G2 startup survives a failed local init', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    // زي main() لما init/loadSite يقعوا: التطبيق لازم يفضل يرسم.
    final st = Store();
    st.onb = -1;
    st.tour = -1;
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.takeException(), isNull);
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('G3 no network: retry screen, never a blank window', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    st.signedIn = true;
    st.booting = false;
    st.bootFailed = true;
    st.bump();
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.takeException(), isNull);
    expect(find.text('مش قادرين نحمّل بياناتك'), findsOneWidget);
    expect(find.text('جرّب تاني'), findsOneWidget);
    if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('gate/g3-ar-retry.png'));
  });

  testWidgets('G4 Arabic renders with no overflow', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('الإصدار $kAppVersion ($kAppBuild)'), findsOneWidget);
    if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('gate/g4-ar-menu.png'));
  });

  testWidgets('G5 English renders with no overflow', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    Lang.en = true;
    await tester.pumpWidget(shell(st, en: true));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Version $kAppVersion ($kAppBuild)'), findsOneWidget);
    if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('gate/g5-en-menu.png'));
  });
}
