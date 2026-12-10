import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/data.dart';
import 'package:elhadid/main.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/theme.dart';

import 'test_fonts.dart';

final RegExp _ar = RegExp(r'[\u0600-\u06FF]');

/// أسماء علم/براند مسموح تفضل عربي في الإنجليزي.
const Set<String> _allowed = {
  'رفيق الحديد',
};

Future<Store> boot(WidgetTester tester) async {
  final st = Store();
  await tester.runAsync(() async {
    await st.init();
    await st.loadSite();
  });
  return st;
}

Widget shell(Store st, {bool en = true}) => AnimatedBuilder(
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

/// بيرجّع كل النصوص العربي الظاهرة على الشاشة.
Set<String> arabicOnScreen(WidgetTester tester) {
  final bad = <String>{};
  for (final w in tester.widgetList<Text>(find.byType(Text))) {
    final t = w.data ?? w.textSpan?.toPlainText() ?? '';
    if (_ar.hasMatch(t) && !_allowed.contains(t.trim())) bad.add(t);
  }
  for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
    final t = w.text.toPlainText();
    if (_ar.hasMatch(t) && !_allowed.contains(t.trim())) bad.add(t);
  }
  return bad;
}

Future<void> expectEnglishOnly(WidgetTester tester, String where) async {
  final bad = arabicOnScreen(tester);
  expect(bad, isEmpty, reason: 'نصوص عربي في وضع الإنجليزي داخل $where');
}


/// بيلف على الصفحة لتحت ويفحص كل شاشة في الطريق.
Future<void> expectEnglishWhileScrolling(WidgetTester tester, String where) async {
  await expectEnglishOnly(tester, where);
  final sc = find.byType(Scrollable);
  if (sc.evaluate().isEmpty) return;
  for (var i = 0; i < 8; i++) {
    await tester.drag(sc.first, const Offset(0, -450));
    await tester.pump(const Duration(milliseconds: 120));
    await expectEnglishOnly(tester, '$where (scroll $i)');
  }
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Lang.en = true;
    await Lang.load();
  });
  tearDown(() => Lang.en = false);

  Future<Store> open(WidgetTester tester, {String tab = 'day'}) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final st = await boot(tester);
    Lang.en = true;
    await tester.runAsync(() async {
      await Lang.load();
    });
    await tester.pumpWidget(shell(st));
    await tester.pump(const Duration(milliseconds: 80));
    if (tab != 'day') {
      st.tabReq = tab;
      st.bump();
      await tester.pump(const Duration(milliseconds: 120));
    }
    return st;
  }

  testWidgets('الترجمة بتحمّل', (tester) async {
    await tester.runAsync(() async {
      await Lang.load();
    });
    expect(tr('تمرينة خلصت'), 'Workout done');
    expect(tr('اليوم ١ من ٣ · ٦ تمارين · حوالي ٨٩ دقيقة'), 'Day 1 of 3 · 6 exercises · about 89 minutes');
  });

  testWidgets('EN: الصفحة الرئيسية', (tester) async {
    await open(tester);
    await expectEnglishWhileScrolling(tester, 'today');
  });

  testWidgets('EN: التمارين', (tester) async {
    await open(tester, tab: 'lib');
    await expectEnglishWhileScrolling(tester, 'lib');
  });

  testWidgets('EN: الأكل', (tester) async {
    await open(tester, tab: 'food');
    await expectEnglishWhileScrolling(tester, 'food');
  });

  testWidgets('EN: السجل', (tester) async {
    await open(tester, tab: 'log');
    await expectEnglishWhileScrolling(tester, 'log');
  });

  testWidgets('EN: بياناتي', (tester) async {
    await open(tester, tab: 'me');
    await expectEnglishWhileScrolling(tester, 'me');
  });

  testWidgets('EN: المدرب', (tester) async {
    await open(tester, tab: 'ai');
    await expectEnglishOnly(tester, 'coach');
  });


  testWidgets('EN: شيت إضافة تمرين', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('addExPill')));
    await tester.pump(const Duration(milliseconds: 400));
    await expectEnglishOnly(tester, 'add sheet');
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await tester.pump(const Duration(milliseconds: 150));
    await expectEnglishOnly(tester, 'add sheet scroll');
  });


  testWidgets('EN: تفاصيل تمرين', (tester) async {
    await open(tester, tab: 'lib');
    await tester.tapAt(const Offset(195, 470));
    await tester.pump(const Duration(milliseconds: 400));
    await expectEnglishOnly(tester, 'exercise detail');
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
    await tester.pump(const Duration(milliseconds: 150));
    await expectEnglishOnly(tester, 'exercise detail scroll');
  });

  testWidgets('EN: بحث الأكل', (tester) async {
    await open(tester, tab: 'food');
    final field = find.byType(TextField);
    if (field.evaluate().isNotEmpty) {
      await tester.enterText(field.first, 'chicken');
      await tester.pump(const Duration(milliseconds: 300));
      await expectEnglishOnly(tester, 'food search');
    }
  });

  testWidgets('EN: القايمة', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const Key('menuBtn')).first);
    await tester.pump(const Duration(milliseconds: 300));
    await expectEnglishOnly(tester, 'drawer');
  });
}
