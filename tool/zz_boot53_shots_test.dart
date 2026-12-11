// صور شاشات الفتح لمراجعة build 53: شاشة التحميل، شاشة الفشل، والنسخة في القايمة.
// التشغيل: flutter test tool/zz_boot53_shots_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';
import 'package:elhadid/version.dart';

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

void main() {
  setUpAll(loadAppFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Lang.en = false;
    Lang.fem = false;
  });

  testWidgets('boot screens', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));

    // 1) شاشة التحميل: زي ما بتظهر بعد أول فريم والحساب لسه بيحمّل.
    st.booting = true;
    st.bootFailed = false;
    st.bump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('b53/01-loading.png'));

    // 2) شاشة الفشل: التحميل عدّى وقته أو فشل، فيها زرار «جرّب تاني».
    st.booting = false;
    st.bootFailed = true;
    st.bump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('b53/02-retry.png'));

    // 3) القايمة وفيها رقم النسخة.
    st.bootFailed = false;
    st.bump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('b53/03-drawer-version.png'));
    debugPrint('VERSION $kAppVersion build $kAppBuild');
  });
}
