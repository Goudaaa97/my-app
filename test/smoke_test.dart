import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/data.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('today screen renders with the default profile', (tester) async {
    final st = Store();
    await tester.runAsync(() async {
      await st.init();
      await st.loadSite();
    });
    expect(st.cur, isNotNull);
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
    expect(find.text(tr('رفيق الحديد')), findsWidgets);
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 60)));

  testWidgets('saving a session advances to the next day and logs volume', (tester) async {
    final st = Store();
    await tester.runAsync(() async {
      await st.init();
      await st.loadSite();
    });
    final exs = (st.cur!['ex'] as List).whereType<Map>().toList();
    final sets = (exs.first['sets'] as List).whereType<Map>().toList();
    (sets[0] as Map)['w'] = '40';
    (sets[0] as Map)['r'] = '8';
    final msg = st.saveSession();
    expect(st.ses.length, 1);
    expect(st.ses.first['vol'], 320);
    expect(msg.contains('اتحفظت'), true);
  }, timeout: const Timeout(Duration(seconds: 60)));
}
