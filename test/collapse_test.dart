// Collapsible exercise cards on the Today screen.
// One card open at a time, collapsed by default, the recommendation clamped to
// two lines while collapsed, and typed values kept across collapse / re-render.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:elhadid/ex_thumbs.dart';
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
  st.onb = -1;
  st.tour = -1;
  st.P['plan'] = 'ppl';
  st.P['idx'] = 0;
  st.P['goal'] = 'recomp';
  st.P['sex'] = 'm';
  st.tabReq = 'day';
  st.bump();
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
            child: Material(color: DarkPal.bg, child: Root(st)),
          ),
        ),
      ),
    );

Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 80));
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('cards start collapsed, one opens, another closes the first, tapping again closes',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await settle(tester);

    final exs = (st.cur!['ex'] as List).whereType<Map>().toList();
    expect(exs.length, greaterThan(2), reason: 'the day needs a few exercises');
    String title(int i) =>
        st.arOf(exs[i]['k'] as String, (exs[i]['alt'] as num?)?.toInt() ?? 0);
    Finder header(int i) => find.text(title(i)).first;

    // collapsed on load: none of the set rows are in the tree
    final base = find.byType(TextField).evaluate().length;
    expect(st.openEx, isNull);

    await tester.tap(header(0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(st.openEx, 0);
    // two fields per set row: weight and reps
    expect(find.byType(TextField).evaluate().length, base + 2 * st.setsOf(exs[0]).length);

    // opening another closes the first
    await tester.tap(header(1));
    await tester.pump(const Duration(milliseconds: 250));
    expect(st.openEx, 1);
    expect(find.byType(TextField).evaluate().length, base + 2 * st.setsOf(exs[1]).length);

    // tapping the open header again closes it
    await tester.tap(header(1));
    await tester.pump(const Duration(milliseconds: 250));
    expect(st.openEx, isNull);
    expect(find.byType(TextField).evaluate().length, base);
  });

  testWidgets('recommendation is clamped to two lines only while collapsed', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await settle(tester);

    final exs = (st.cur!['ex'] as List).whereType<Map>().toList();
    String title(int i) =>
        st.arOf(exs[i]['k'] as String, (exs[i]['alt'] as num?)?.toInt() ?? 0);
    Finder clamped() => find.byWidgetPredicate((w) => w is RichText && w.maxLines == 2);

    final before = clamped().evaluate().length;
    expect(before, greaterThanOrEqualTo(exs.length));

    await tester.tap(find.text(title(0)).first);
    await tester.pump(const Duration(milliseconds: 250));

    // the open card's recommendation is no longer clamped
    expect(clamped().evaluate().length, before - 1);
  });

  testWidgets('every card carries the site illustration for its exercise', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await settle(tester);

    final assets = tester
        .widgetList<Image>(find.byType(Image))
        .map((w) => w.image)
        .whereType<AssetImage>()
        .map((i) => i.assetName)
        .where((a) => a.startsWith('assets/ex/'))
        .toList();

    // one 52x52 tile per card, the same art the site shows
    final exs = (st.cur!['ex'] as List).whereType<Map>().toList();
    expect(assets.length, exs.length);
    expect(assets, contains('assets/ex/bench-press-t.webp'));
    expect(find.byIcon(Icons.menu_book_rounded), findsNothing);
  });

  test('exThumb follows the site: slug of the English name, null when there is no clip', () {
    expect(exThumb('Bench Press'), 'assets/ex/bench-press-t.webp');
    expect(exThumb('Seated DB Shoulder Press'), 'assets/ex/seated-db-shoulder-press-t.webp');
    expect(exThumb('Assisted Pull-up'), 'assets/ex/assisted-pull-up-t.webp');
    expect(exThumb('Push-up'), isNull);
    expect(exThumb(null), isNull);
  });

  testWidgets('a typed weight survives collapsing and a re-render', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final st = await boot(tester);
    await tester.pumpWidget(shell(st));
    await settle(tester);

    final exs = (st.cur!['ex'] as List).whereType<Map>().toList();
    String title(int i) =>
        st.arOf(exs[i]['k'] as String, (exs[i]['alt'] as num?)?.toInt() ?? 0);
    Finder header(int i) => find.text(title(i)).first;

    await tester.tap(header(0));
    await tester.pump(const Duration(milliseconds: 250));

    // the first field in the tree is the weight of the first set of the first card
    await tester.enterText(find.byType(TextField).first, '42');
    await tester.pump();
    expect(st.setsOf(exs[0]).first['w'], '42');
    expect(find.text('42'), findsOneWidget);

    // collapse: the value leaves the screen but stays in the store
    await tester.tap(header(0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('42'), findsNothing);

    // reopen: it is back, and the card is still the open one
    await tester.tap(header(0));
    await tester.pump(const Duration(milliseconds: 250));
    expect(st.openEx, 0);
    expect(find.text('42'), findsOneWidget);

    // a store-driven re-render keeps both the open card and the value
    st.bump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(st.openEx, 0);
    expect(find.text('42'), findsOneWidget);
  });
}
