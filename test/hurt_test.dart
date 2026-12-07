import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:elhadid/store.dart';
import 'package:elhadid/data.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('marking a lift as painful swaps it for a comfortable alternative in today', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.newCur();
    final first = (st.cur!['ex'] as List).first as Map;
    final k = first['k'] as String;
    expect(first['alt'], 0);

    st.setExSt(st.nameOf(k, 0), 'hurt', true);
    st.applyOff();

    final after = (st.cur!['ex'] as List).whereType<Map>().firstWhere((e) => e['k'] == k);
    expect(after['alt'], isNot(0), reason: 'main lift is swapped out');
    expect(st.exOff(st.nameOf(k, (after['alt'] as num).toInt())), false);
    // sets of the swapped exercise are re-suggested from scratch
    expect(st.setsOf(after).every((s) => (s['d'] as num?)?.toInt() == 0), true);
  });

  test('a started exercise is never swapped mid-session', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.newCur();
    final first = (st.cur!['ex'] as List).first as Map<String, dynamic>;
    final k = first['k'] as String;
    final s = st.setsOf(first).first;
    s['w'] = '20';
    s['r'] = '10';
    st.toggleSet(first, 0);
    expect((st.setsOf(first).first['d'] as num?)?.toInt(), 1);

    st.setExSt(st.nameOf(k, 0), 'hurt', true);
    st.applyOff();
    final after = (st.cur!['ex'] as List).whereType<Map>().firstWhere((e) => e['k'] == k);
    expect(after['alt'], 0);
  });

  test('pausing a lift removes it from new sessions; un-pausing brings it back', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.newCur();
    final keys = (st.cur!['ex'] as List).whereType<Map>().map((e) => e['k'] as String).toList();
    final k = keys.first;
    st.setExSt(E[k]!.en, 'pause', true);
    expect(st.pickAlt(k), -1);
    st.newCur();
    expect((st.cur!['ex'] as List).whereType<Map>().any((e) => e['k'] == k), false);
    st.setExSt(E[k]!.en, 'pause', false);
    expect(st.pickAlt(k), 0);
  });

  test('add to today only adds once', () async {
    final st = Store();
    await st.init();
    await st.loadSite();
    st.newCur();
    final before = (st.cur!['ex'] as List).length;
    final k = (st.cur!['ex'] as List).whereType<Map>().first['k'] as String;
    expect(st.inToday(k, 0), true);
    expect(st.addToToday(k, 0), false);
    expect((st.cur!['ex'] as List).length, before);
    final alt = E[k]!.alts.isNotEmpty ? 1 : 0;
    if (alt == 1) {
      expect(st.addToToday(k, 1), true);
      expect((st.cur!['ex'] as List).length, before + 1);
    }
  });
}
