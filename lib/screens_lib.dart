import 'package:flutter/material.dart';

import 'data.dart';
import 'screens_today.dart' show TopBand, HowSheet, PAD;
import 'store.dart';
import 'theme.dart';

/// Every lift plus its alternatives, with the same groups, badges and how-to
/// sheet as the website's library tab.
class LibTab extends StatefulWidget {
  final Store st;
  const LibTab(this.st, {super.key});
  @override
  State<LibTab> createState() => _LibTabState();
}

class _LibTabState extends State<LibTab> {
  String q = '';
  String g = 'all';
  String? openK;
  int openAlt = 0;

  static const List<List<Object>> groups = [
    ['all', 'الكل', <String>[]],
    ['chest', 'صدر', ['الصدر']],
    ['back', 'ضهر', ['المجنص', 'وسط الضهر', 'الترابيس', 'أسفل الضهر']],
    ['legs', 'رجل', ['الفخد الأمامي', 'الفخد الخلفي', 'المقعدة', 'السمانة', 'الفخد الداخلي']],
    ['sh', 'كتف', ['الكتف الأمامي', 'الكتف الجانبي', 'الكتف الخلفي']],
    ['arms', 'دراع', ['الباي', 'التراي', 'الساعد']],
    ['core', 'بطن', ['البطن', 'الجنب']],
    ['off', 'متشالة', <String>[]],
  ];

  String _mus(String k) {
    final g = (widget.st.site['G'] as Map?)?[k];
    if (g is Map) return (g['m'] ?? '').toString();
    return '';
  }

  List<Map<String, dynamic>> _items() {
    final out = <Map<String, dynamic>>[];
    E.forEach((k, e) {
      out.add({'k': k, 'alt': 0, 'ar': e.ar, 'n': e.en});
      for (var i = 0; i < e.alts.length; i++) {
        out.add({'k': k, 'alt': i + 1, 'ar': e.alts[i], 'n': e.alts[i], 'par': e.ar});
      }
    });
    return out;
  }

  bool _matchesGroup(Map<String, dynamic> x) {
    final st = widget.st;
    final k = x['k'] as String;
    final alt = x['alt'] as int;
    final off = st.exOff(st.nameOf(k, alt)) || (alt == 0 && st.exPaused(E[k]!.en));
    if (g == 'off') return off;
    if (g == 'all') return true;
    final grp = groups.firstWhere((z) => z[0] == g, orElse: () => groups[0]);
    final mus = _mus(k);
    return (grp[2] as List<String>).any(mus.contains);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final p = palOf(context);
    final qq = q.trim().toLowerCase();
    final all = _items();
    final shown = all.where((x) {
      if (!_matchesGroup(x)) return false;
      if (qq.isEmpty) return true;
      final k = x['k'] as String;
      final hay = '${x['ar']} ${x['n']} ${x['par'] ?? ''} ${_mus(k)}'.toLowerCase();
      return qq.split(RegExp(r'\s+')).every(hay.contains);
    }).toList();
    final offs = all.where((x) {
      final k = x['k'] as String;
      return st.exOff(st.nameOf(k, x['alt'] as int)) || ((x['alt'] as int) == 0 && st.exPaused(E[k]!.en));
    }).toList();

    return Stack(children: [
      ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          TopBand(st),
          Padding(
            padding: const EdgeInsets.only(left: PAD, right: PAD, top: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TC('التمارين', size: 30, w: FontWeight.w800),
              T('كل تمرين مع طريقة أدائه وخريطة العضلات. افتح أي تمرين تشوف آخر مرة، تكتب ملاحظة، تضيفه لتمرينة النهارده، أو تقول إنه بيوجعك.', size: 16, c: p.mute),
              const SizedBox(height: 10),
              Field(q, onChange: (v) => setState(() => q = v), placeholder: 'دوّر على تمرين… سكوات، صدر، Lat'),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final grp in groups)
                  ChipBtn(grp[1] as String, on: g == grp[0], onClick: () => setState(() => g = grp[0] as String)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(PAD),
              child: T('مفيش تمارين هنا.', size: 15, c: p.mute),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PAD),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final x in shown) _row(context, st, x),
              ]),
            ),
          if (offs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PAD),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TC('تمارين متشالة من جدولك', size: 16, w: FontWeight.w800),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final x in offs)
                    ChipBtn('↩ رجّع ${x['ar']}', onClick: () {
                      final k = x['k'] as String;
                      final alt = x['alt'] as int;
                      st.setExSt(st.nameOf(k, alt), 'hurt', false);
                      if (alt == 0) st.setExSt(E[k]!.en, 'pause', false);
                      setState(() {});
                    }),
                ]),
              ]),
            ),
          ],
        ],
      ),
      if (openK != null) HowSheet(st, openK!, openAlt, () => setState(() => openK = null)),
    ]);
  }

  Widget _row(BuildContext context, Store st, Map<String, dynamic> x) {
    final p = palOf(context);
    final k = x['k'] as String;
    final alt = x['alt'] as int;
    final n = st.nameOf(k, alt);
    final hurt = st.exHurt(n);
    final paused = alt == 0 && st.exPaused(E[k]!.en);
    final note = ((st.P['exn'] as Map?)?[n] ?? '').toString().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: () => setState(() {
          openK = k;
          openAlt = alt;
        }),
        child: Container(
          decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(x['ar'] as String, size: 17, w: FontWeight.w800),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: T(
                    '${alt > 0 ? 'بديل لـ ${x['par']}' : n} · ${_mus(k)}',
                    size: 12,
                    c: p.mute,
                  ),
                ),
              ]),
            ),
            if (hurt) _badge('بيوجعني', Red),
            if (paused) _badge('موقوف', p.mute),
            if (note) _badge('📝 ملاحظة', Yel),
          ]),
        ),
      ),
    );
  }

  Widget _badge(String t, Color c) => Container(
        margin: const EdgeInsetsDirectional.only(start: 6),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(50),
          border: Border.all(color: c, width: 1),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: T(t, size: 11, w: FontWeight.w700, c: c),
      );
}
