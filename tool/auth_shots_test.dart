// صور شاشة الدخول على مقاسات شاشات مختلفة (مش جزء من التستات العادية).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/screens_auth.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';

import '../test/test_fonts.dart';

Future<Store> boot(WidgetTester tester) async {
  final st = Store();
  await tester.runAsync(() async {
    await st.init();
    await st.loadSite();
  });
  return st;
}

Widget shell(Store st) => AnimatedBuilder(
      animation: st,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: PalScope(
          pal: DarkPal,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(color: DarkPal.bg, child: AuthScreen(st)),
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final s in const [
    ['360x780', 360.0, 780.0],
    ['390x844', 390.0, 844.0],
    ['412x915', 412.0, 915.0],
    ['393x873', 393.0, 873.0],
  ]) {
    testWidgets('auth ${s[0]}', (tester) async {
      tester.view.physicalSize = Size((s[1] as double) * 3, (s[2] as double) * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      Lang.en = false;
      Lang.fem = false;
      final st = await boot(tester);
      st.onb = -1;
      st.tour = -1;
      st.signedIn = false;
      await tester.pumpWidget(shell(st));
      await tester.pump(const Duration(milliseconds: 80));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/auth-${s[0]}.png'));
    });
  }
}
