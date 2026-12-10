import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'ex_thumbs.dart';
import 'figure.dart';
import 'store.dart';
import 'theme.dart';

const double PAD = 16;

String _weekday(int wd) {
  const ar = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  const en = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return Lang.en ? en[wd - 1] : ar[wd - 1];
}

String _monthName(int m) {
  const ar = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
  const en = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  return Lang.en ? en[m - 1] : ar[m - 1];
}

String dateStr(String kind, [int? ms]) {
  final d = ms == null ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(ms);
  switch (kind) {
    case 'band':
      return '${_weekday(d.weekday)}${Lang.en ? ',' : '،'} ${d.day} ${_monthName(d.month)}';
    case 'short':
      return '${_weekday(d.weekday)} ${d.day} ${_monthName(d.month)}';
    case 'long':
      return '${_weekday(d.weekday)} ${d.day} ${_monthName(d.month)}';
    default:
      return '${d.day}/${d.month}';
  }
}

Widget boldMarks(String s, Color c, {double size = 14, int? maxLines}) {
  final spans = <TextSpan>[];
  var bold = false;
  final buf = StringBuffer();
  void flush() {
    if (buf.isEmpty) return;
    spans.add(TextSpan(
      text: tr(buf.toString()),
      style: TextStyle(color: c, fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontFamily: PlexF, fontSize: size, height: 1.5),
    ));
    buf.clear();
  }

  for (final ch in s.split('')) {
    if (ch == '\u0001') {
      flush();
      bold = true;
    } else if (ch == '\u0002') {
      flush();
      bold = false;
    } else {
      buf.write(ch);
    }
  }
  flush();
  return RichText(
    text: TextSpan(children: spans),
    textDirection: Lang.en ? TextDirection.ltr : TextDirection.rtl,
    maxLines: maxLines,
    overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
  );
}

class Divider1 extends StatelessWidget {
  const Divider1({super.key});
  @override
  Widget build(BuildContext context) => Container(height: 1, color: palOf(context).line);
}

class TopBand extends StatelessWidget {
  final Store st;
  const TopBand(this.st, {super.key});
  @override
  Widget build(BuildContext context) {
    final n = st.ses.where((s) => num_(s['at']) > DateTime.now().millisecondsSinceEpoch - 6 * 86400000).length;
    final D = st.nDays();
    final name = (st.P['name'] ?? '') as String;
    final first = name.isEmpty ? '' : name.split(' ').first;
    return Container(
      color: Rack,
      padding: const EdgeInsets.only(left: PAD, right: PAD, top: 22, bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        T('${first.isNotEmpty ? 'أهلًا يا $first · ' : ''}${dateStr('band')}', size: 15, c: DimTxt),
        Row(children: [
          if (st.openMenu != null) ...[
            GestureDetector(
              key: const Key('menuBtn'),
              onTap: st.openMenu,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: const Color(0xFF2C2E33), borderRadius: BorderRadius.circular(12)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: 20,
                      height: 2.5,
                      margin: const EdgeInsets.symmetric(vertical: 2.5),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(2)),
                    ),
                ]),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: TC('رفيق الحديد', size: 40, c: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          const Logo(size: 44),
          const Spacer(),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            ...List.generate(D, (i) {
              final on = i < n;
              return Container(
                width: 14,
                height: 14,
                margin: const EdgeInsetsDirectional.only(end: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? Grn : Colors.transparent,
                  border: Border.all(color: on ? Grn : const Color(0xFF555555), width: 2),
                ),
              );
            }),
            const SizedBox(width: 6),
            T('آخر 7 أيام: ${fmt(math.min(n, 14).toDouble())} من ${fmt(D.toDouble())} جلسات', size: 14, c: DimTxt),
          ]),
        ),
      ]),
    );
  }
}

// ===================== Today =====================
class TodayTab extends StatefulWidget {
  final Store st;
  const TodayTab(this.st, {super.key});
  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  String? how;
  String msg = '';

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final p = palOf(context);
    final c = st.cur;
    if (c == null) return const SizedBox.shrink();
    final goal = st.P['goal'] as String? ?? 'recomp';
    final exs = (c['ex'] as List).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
    final done = exs.where((e) => st.setsOf(e).isNotEmpty && st.setsOf(e).every((s) => (s['d'] as num?)?.toInt() == 1)).length;
    final cd = (c['cardio'] as Map).cast<String, dynamic>();

    return Stack(children: [
      ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
            Padding(
            padding: const EdgeInsets.only(left: PAD, right: PAD, top: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TC('النهارده: ${c['name']}', size: 30, w: FontWeight.w800),
              T(
                'اليوم ${fmt(((c['day'] as num).toInt() + 1).toDouble())} من ${fmt(st.nSess().toDouble())} · ${fmt(exs.length.toDouble())} تمارين · حوالي ${fmt((exs.length * 9 + num_(cd['min']) + 10).roundToDouble())} دقيقة',
                size: 16,
                c: p.mute,
              ),
              const SizedBox(height: 12),
              Builder(builder: (_) {
                final q = st.quest();
                final need = (q['need'] as int).toDouble();
                final got = (q['done'] as int).toDouble();
                return Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: TC('🎯 مهمة الأسبوع', size: 18, w: FontWeight.w800)),
                      T('${fmt(got)} / ${fmt(need)}', size: 15, w: FontWeight.w700),
                    ]),
                    const SizedBox(height: 4),
                    T(q['label'] as String, size: 14, c: p.mute),
                    const SizedBox(height: 6),
                    Meter(need <= 0 ? 0 : (got / need).clamp(0.0, 1.0), Yel),
                    if (q['ok'] == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: T('خلصتها ✓', size: 13, w: FontWeight.w700, c: Grn),
                      ),
                  ]),
                );
              }),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  color: Rack,
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const T('كلمة النهارده', size: 13, w: FontWeight.w600, c: Yel),
                        TC(st.quote(), size: 18, w: FontWeight.w800, c: Colors.white, lh: 26),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => setState(st.nextQuote),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2C2E33)),
                        alignment: Alignment.center,
                        child: const T('↻', size: 18, c: Colors.white),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              BarbellView(n: exs.length, d: done),
              const SizedBox(height: 8),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: exs.isEmpty ? 0 : done / exs.length),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                builder: (_, v, __) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    height: 6,
                    color: p.line,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: v.clamp(0.0, 1.0),
                        child: Container(color: Yel),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: st.plan().asMap().entries.map((en) {
                    final i = en.key;
                    final d = en.value;
                    return ChipBtn(d.name, on: i == (c['day'] as num).toInt(), onClick: () => setState(() => st.chooseDay(i)));
                  }).toList(),
                ),
              ),
              T('الإحماء: 5 دقايق مشي سريع، وبعدين مجموعتين خفاف من أول تمرين.', size: 13, c: p.mute),
              const SizedBox(height: 12),
            ]),
          ),
          ...List.generate(exs.length, (i) => _exCard(context, st, c, exs, i, goal)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PAD),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              BorderCard(
                color: Blue,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: TC('كارديو بعد الحديد', size: 18, w: FontWeight.w800)),
                    if (num_(cd['min']) > 0)
                      TC('≈ ${fmt(st.tmk(num_(cd['v']), num_(cd['g']), num_(cd['min'])).roundToDouble())} سعرة', size: 16, w: FontWeight.w800),
                  ]),
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(8)),
                    child: T(
                      goal == 'loss'
                          ? 'برنامج التخسيس: 35–45 دقيقة مشي على ميل (5 كم/س، ميل 10٪) بعد الحديد، و10,000 خطوة في اليوم. ده بيحرق تقريبًا 300–450 سعرة زيادة.'
                          : goal == 'bulk'
                              ? '15–20 دقيقة مشي خفيف لصحة القلب. ما تزوّدش عشان ما تحرقش الفايض.'
                              : 'هدفك تخس وتبني عضل: 20–30 دقيقة مشي على ميل (5 كم/س، ميل 8–10٪) بعد الحديد، و8,000 خطوة في اليوم.',
                      size: 14,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(children: [
                      for (final f in [
                        ['min', 'دقايق'],
                        ['v', 'السرعة كم/س'],
                        ['g', 'الميل ٪']
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: Lbl(f[1], child: Field((cd[f[0]] ?? '').toString(), onChange: (v) => setState(() => st.cardioField(f[0], v)), kb: TextInputType.numberWithOptions(decimal: true))),
                          ),
                        ),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Lbl('ملاحظات (تعب، وجع، نوم…)', child: Field((c['notes'] ?? '').toString(), onChange: (v) => setState(() => st.notes(v)), singleLine: false, minLines: 2)),
              const SizedBox(height: 12),
              Btn('احفظ تمرين النهارده', onClick: () => setState(() => msg = st.saveSession())),
              if (msg.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: T(msg, size: 13, c: p.mute, align: TextAlign.center),
                ),
            ]),
          ),
        ],
      ),
      if (how != null) HowSheet(st, how!, (exs.firstWhere((e) => e['k'] == how, orElse: () => {'alt': 0})['alt'] as num?)?.toInt() ?? 0, () => setState(() => how = null)),
    ]);
  }

  Widget _exCard(BuildContext context, Store st, Map<String, dynamic> c, List<Map<String, dynamic>> exs, int i, String goal) {
    final p = palOf(context);
    final e = exs[i];
    final k = e['k'] as String;
    final alt = (e['alt'] as num?)?.toInt() ?? 0;
    final ee = E[k]!;
    final rg = range(goal, ee.t);
    final g = st.suggest(k, alt);
    final L = st.lastOf(st.nameOf(k, alt)).isNotEmpty ? st.lastOf(st.nameOf(k, alt)).first : null;
    final col = PCol[i % 4];
    final sets = st.setsOf(e);
    final all = sets.isNotEmpty && sets.every((s) => (s['d'] as num?)?.toInt() == 1);
    final open = st.openEx == i;

    return Padding(
      padding: const EdgeInsets.only(left: PAD, right: PAD, bottom: 12),
      child: BorderCard(
        color: col,
        faded: all,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => st.openEx = open ? null : i),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            _exThumb(context, k, alt),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TC(st.arOf(k, alt), size: 18, w: FontWeight.w800),
                if (alt > 0)
                  T('بديل لـ ${ee.en}', size: 13, c: p.mute)
                else if (!Lang.en)
                  T(ee.en, size: 13, c: p.mute),
              ]),
            ),
            TC('${fmt(sets.length.toDouble())} × ${fmt(rg[0].toDouble())}–${fmt(rg[1].toDouble())}${ee.t == 'k' ? ' ث' : ''}', size: 16, w: FontWeight.w800),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: const Duration(milliseconds: 180),
              child: Icon(Icons.keyboard_arrow_down_rounded, size: 22, color: p.mute),
            ),
            ]),
          ),
          if (open)
            Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: GestureDetector(
                onTap: () => setState(() => how = k),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 36),
                  decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(50)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: TC('إزاي يتلعب؟ (رسم + الجهاز)', size: 14, w: FontWeight.bold, c: p.bg),
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(top: 6, bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(8)),
            child: boldMarks(g.m, col, maxLines: open ? null : 2),
          ),
          if (open) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: T(
              L != null
                  ? 'المرة اللي فاتت: ${((L['sets'] as List).whereType<Map>().where((x) => num_(x['r']) > 0).map((x) => (ee.t == 'k' ? '' : '${n1(num_(x['w']))}×') + n1(num_(x['r']))).join(' · '))}'
                  : ee.cue,
              size: 13,
              c: p.mute,
            ),
          ),
          ...List.generate(
              sets.length,
              (j) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _setRow(context, st, e, sets[j], j, ee, g)),
                    if (sets.length > 1)
                      GestureDetector(
                        onTap: () {
                          setState(() => st.removeSet(e, j));
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: T('اتمسحت المجموعة'),
                            duration: Duration(seconds: 2),
                          ));
                        },
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 4, top: 10),
                          child: T('✕', size: 16, w: FontWeight.w700, c: p.mute),
                        ),
                      ),
                  ])),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T('المجهود في آخر مجموعة (RIR):', size: 13, c: p.mute),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final o in const <List<Object>>[[0, 'فشلت'], [1, '1 احتياطي'], [2, '2 احتياطي'], [3, '3+ احتياطي']])
                  ChipBtn(o[1] as String, on: ((e['rir'] as num?)?.toInt() ?? -1) == (o[0] as int), onClick: () => setState(() => st.setRir(e, o[0] as int))),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              GestureDetector(onTap: () => setState(() => st.addSet(e)), child: const T('+ مجموعة', size: 14, w: FontWeight.w600, c: Blue)),
              const SizedBox(width: 8),
              T('·', size: 14, c: p.mute),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  final has = (e['sets'] as List).any((x) => ((x['w'] ?? '').toString().trim().isNotEmpty) || ((x['r'] ?? '').toString().trim().isNotEmpty));
                  if (has) {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        content: const T('عندك أرقام مسجّلة في التمرين ده. لو بدّلته الأرقام هتتمسح. تبدّله؟', size: 15),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const T('لأ', size: 14)),
                          TextButton(onPressed: () => Navigator.of(c).pop(true), child: const T('أيوه، بدّله', size: 14)),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    if (!mounted) return;
                  }
                  setState(() => st.swapEx(e));
                },
                child: const T('بدّل التمرين', size: 14, w: FontWeight.w600, c: Blue),
              ),
              const SizedBox(width: 8),
              T('·', size: 14, c: p.mute),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  final has = (e['sets'] as List).any((x) =>
                      ((x['w'] ?? '').toString().trim().isNotEmpty) ||
                      ((x['r'] ?? '').toString().trim().isNotEmpty) ||
                      ((x['d'] as num?)?.toInt() == 1));
                  if (has) {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        content: const T('التمرين ده فيه أرقام مسجّلة. أشيله من المقترح؟', size: 15),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const T('لأ', size: 14)),
                          TextButton(onPressed: () => Navigator.of(c).pop(true), child: const T('أيوه، شيله', size: 14)),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    if (!mounted) return;
                  }
                  final m = ScaffoldMessenger.maybeOf(context);
                  setState(() => st.dropFromPlan(e));
                  m?.showSnackBar(const SnackBar(content: T('اتشال من مقترح النهارده — ترجّعه من المكتبة')));
                },
                child: const T('شيله من المقترح', size: 14, w: FontWeight.w600, c: Red),
              ),
            ]),
          ),
          ],
        ]),
      ),
    );
  }

  // The exercise illustration the site shows on its cards: a white 52x52 tile
  // with the clip thumbnail, and the book icon when there is no clip for the
  // exercise. Tapping it opens "how to play" without collapsing the card.
  Widget _exThumb(BuildContext context, String k, int alt) {
    final th = exThumb(widget.st.nameOf(k, alt));
    return GestureDetector(
      onTap: () => setState(() => how = k),
      child: Container(
        width: 52,
        height: 52,
        margin: const EdgeInsetsDirectional.only(end: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: th == null
            ? const Icon(Icons.menu_book_rounded, size: 24, color: Color(0xFF141518))
            : Image.asset(th, width: 52, height: 52, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
      ),
    );
  }

  Widget _setRow(BuildContext context, Store st, Map<String, dynamic> e, Map<String, dynamic> s, int j, Ex ee, Sug g) {
    final p = palOf(context);
    final on = (s['d'] as num?)?.toInt() == 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        SizedBox(width: 28, child: TC(fmt((j + 1).toDouble()), size: 15, w: FontWeight.w800, c: p.mute, align: TextAlign.center)),
        if (ee.t == 'k')
          Expanded(child: T('بدون وزن', size: 13, c: p.mute, align: TextAlign.center))
        else
          Expanded(
            child: Field((s['w'] ?? '').toString(), onChange: (v) => setState(() => st.setField(s, 'w', v)), placeholder: 'كجم', center: true, kb: TextInputType.numberWithOptions(decimal: true)),
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Field((s['r'] ?? '').toString(), onChange: (v) => setState(() => st.setField(s, 'r', v)), placeholder: '${g.r}${ee.t == 'k' ? ' ث' : ' عدّة'}', center: true, kb: TextInputType.number),
        ),
        const SizedBox(width: 8),
        _SetCheck(on: on, onTap: () => setState(() => st.toggleSet(e, j))),
      ]),
    );
  }
}

/// The tick box with the pop + draw animation (animation #1 of the 7).
class _SetCheck extends StatefulWidget {
  final bool on;
  final VoidCallback onTap;
  const _SetCheck({required this.on, required this.onTap});
  @override
  State<_SetCheck> createState() => _SetCheckState();
}

class _SetCheckState extends State<_SetCheck> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  @override
  void initState() {
    super.initState();
    if (widget.on) _c.value = 1;
  }

  @override
  void didUpdateWidget(covariant _SetCheck old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) {
      _pop.forward(from: 0);
      _c.forward(from: 0);
    } else if (!widget.on && old.on) {
      _c.value = 0;
      _pop.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([_c, _pop]),
        builder: (_, __) {
          final scale = 0.8 + 0.2 * Curves.easeOutBack.transform(_pop.value.clamp(0.0, 1.0));
          return Transform.scale(
            scale: widget.on ? scale : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 48,
              height: 44,
              decoration: BoxDecoration(
                color: widget.on ? Grn : p.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: widget.on ? Grn : p.line, width: 2),
              ),
              alignment: Alignment.center,
              child: CustomPaint(
                size: const Size(22, 22),
                painter: _TickPainter(progress: _c.value, color: widget.on ? Colors.white : p.mute.withValues(alpha: 0.45)),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TickPainter extends CustomPainter {
  final double progress;
  final Color color;
  _TickPainter({required this.progress, required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.1, size.height * 0.55)
      ..lineTo(size.width * 0.4, size.height * 0.84)
      ..lineTo(size.width * 0.92, size.height * 0.2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (progress >= 0.999) {
      canvas.drawPath(path, paint);
    } else if (progress > 0.001) {
      final m = path.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * progress), paint);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TickPainter old) => old.progress != progress || old.color != color;
}

// ===================== How sheet =====================
class HowSheet extends StatefulWidget {
  final Store st;
  final String k;
  final int alt;
  final VoidCallback onClose;
  const HowSheet(this.st, this.k, this.alt, this.onClose, {super.key});
  @override
  State<HowSheet> createState() => _HowSheetState();
}

class _HowSheetState extends State<HowSheet> {
  Map<String, dynamic>? alts;

  @override
  void initState() {
    super.initState();
    _loadAlts();
  }

  Future<void> _loadAlts() async {
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/alts.json')) as Map<String, dynamic>;
      if (mounted) setState(() => alts = j);
    } catch (_) {}
  }

  String get _name => widget.st.nameOf(widget.k, widget.alt);

  void _toggleHurt() {
    final st = widget.st;
    final n = _name;
    final on = !st.exHurt(n);
    st.setExSt(n, 'hurt', on);
    if (on) {
      st.applyOff();
      final a = st.pickAlt(widget.k);
      st.warn(a < 0
          ? 'شلناه من جدولك، ومفيش بديل مريح. اسأل المدرب على تمرين تاني'
          : 'بدّلناه بـ ${st.nameOf(widget.k, a)} في جدولك');
    } else {
      st.warn('رجّعناه 💪');
    }
    setState(() {});
  }

  void _togglePause() {
    final st = widget.st;
    final n = E[widget.k]!.en;
    final on = !st.exPaused(n);
    st.setExSt(n, 'pause', on);
    if (on) {
      st.applyOff();
      st.warn('وقّفناه من جدولك لحد ما ترجّعه');
    } else {
      st.warn('رجع لجدولك ✓');
    }
    setState(() {});
  }

  void _addToday() {
    final st = widget.st;
    final ok = st.addToToday(widget.k, widget.alt);
    st.warn(ok ? 'اتضاف لتمرينة النهارده ✓' : 'موجود في تمرينة النهارده بالفعل');
    setState(() {});
  }

  Widget _act(String label, bool on, Color tint, VoidCallback tap, {bool disabled = false}) {
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: GestureDetector(
        onTap: disabled ? null : tap,
        child: Container(
          decoration: BoxDecoration(
            color: on ? tint.withValues(alpha: 0.22) : palOf(context).panel,
            border: Border.all(color: on ? tint : Colors.transparent, width: 1.4),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: T(label, size: 14, w: FontWeight.w700),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    final e = E[widget.k]!;
    final baseG = ((widget.st.site['G'] as Map?)?[widget.k] as Map?)?.cast<String, dynamic>();
    if (baseG == null) return const SizedBox.shrink();
    final altName = widget.alt > 0 ? e.alts[widget.alt - 1] : null;
    final ag = altName == null ? null : (alts?[altName] as Map?)?.cast<String, dynamic>();
    final li = Lang.en ? 1 : 0;
    final figKey = altName == null ? widget.k : 'alt:$altName';
    final figG = altName == null ? baseG : (ag?['fig'] as Map?)?.cast<String, dynamic>();
    final title = altName ?? e.ar;
    final muscles = (ag != null ? ((ag['m'] as List)[li] as String) : (baseG['m'] ?? '') as String);
    final eq = ag != null
        ? '<b>${Lang.en ? 'Equipment:' : 'الجهاز:'}</b> ${(ag['eq'] as List)[li]}'
        : (baseG['eq'] ?? '') as String;
    final steps = ag != null ? ((ag['st'] as List)[li] as List) : (baseG['st'] as List);
    final errs = ag != null ? ((ag['er'] as List)[li] as List) : (baseG['er'] as List);
    final bi = eq.indexOf('</b>');

    return GestureDetector(
      onTap: widget.onClose,
      child: Container(
        color: const Color(0x8C0A0A0C),
        alignment: Alignment.bottomCenter,
        child: GestureDetector(
          onTap: () {},
          child: Container(
            constraints: BoxConstraints(maxWidth: 640, maxHeight: MediaQuery.of(context).size.height * 0.92),
            decoration: BoxDecoration(color: p.bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(PAD, 18, PAD, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TC(title, size: 26, w: FontWeight.w800),
                      if (altName != null)
                        T('${Lang.en ? 'Alternative to ' : 'بديل لـ '}${Lang.en ? e.en : e.ar}', size: 13, c: p.mute)
                      else if (!Lang.en)
                        T(e.en, size: 13, c: p.mute),
                    ]),
                  ),
                  GestureDetector(
                    onTap: widget.onClose,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p.panel),
                      alignment: Alignment.center,
                      child: Icon(Icons.close_rounded, size: 22, color: p.ink),
                    ),
                  ),
                ]),
                if (figG != null)
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    height: 220,
                    decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(14)),
                    child: HowFigure(exKey: figKey, g: figG),
                  )
                else
                  const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: muscles.split(' · ').map((m) {
                      return Container(
                        decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(50)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: T(m, size: 14),
                      );
                    }).toList(),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(10)),
                  child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(width: 5, color: Blue),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: RichText(
                          textDirection: Lang.en ? TextDirection.ltr : TextDirection.rtl,
                          text: TextSpan(children: [
                            if (bi > 0)
                              TextSpan(
                                text: tr(eq.substring(3, bi)),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: PlexF, fontSize: 16),
                              ),
                            TextSpan(
                              text: ' ${tr(eq.substring(bi > 0 ? bi + 4 : 0).trim())}',
                              style: const TextStyle(fontFamily: PlexF, fontSize: 16),
                            ),
                          ], style: TextStyle(color: p.ink)),
                        ),
                      ),
                    ),
                  ])),
                ),
                TC('الخطوات', size: 18, w: FontWeight.w800),
                ...List.generate(steps.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      T('${fmt((i + 1).toDouble())}.', size: 16),
                      const SizedBox(width: 8),
                      Expanded(child: T(steps[i].toString(), size: 16)),
                    ]),
                  );
                }),
                const SizedBox(height: 10),
                TC('أخطاء شائعة', size: 18, w: FontWeight.w800),
                const SizedBox(height: 4),
                BulletList(errs.map((x) => x.toString()).toList(), size: 16),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _act(
                        widget.st.inToday(widget.k, widget.alt) ? '✓ في تمرينة النهارده' : '＋ ضيفه لتمرينة النهارده',
                        widget.st.inToday(widget.k, widget.alt),
                        Blue,
                        _addToday,
                        disabled: widget.st.inToday(widget.k, widget.alt),
                      ),
                      _act(widget.st.exHurt(_name) ? '🤕 بيوجعني (اضغط لو خف)' : '🤕 بيوجعني', widget.st.exHurt(_name), Red, _toggleHurt),
                      _act(widget.st.exPaused(e.en) ? '▶ رجّعه لجدولي' : '⏸ وقّفه من جدولي', widget.st.exPaused(e.en), Red, _togglePause),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: T(
                    '"بيوجعني" بيبدّله ببديل مريح في كل الجداول. ده مش تشخيص؛ لو الألم جديد أو مستمر اسأل دكتور أو أخصائي علاج طبيعي.',
                    size: 12,
                    c: p.mute,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: T(
                    'لو الجهاز مشغول أو مش موجود، بدائله: ${e.alts.join(' · ')}${widget.alt > 0 ? ' (انت مختار دلوقتي: ${e.alts[widget.alt - 1]})' : ''}',
                    size: 13,
                    c: p.mute,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: GestureDetector(
                    onTap: () {
                      final q = Uri.encodeComponent('${widget.alt > 0 ? e.alts[widget.alt - 1] : e.en} proper form');
                      launchUrl(Uri.parse('https://www.youtube.com/results?search_query=$q'), mode: LaunchMode.externalApplication);
                    },
                    child: Container(
                      decoration: BoxDecoration(color: Red, borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      alignment: Alignment.center,
                      child: TC('شوف فيديو للحركة على يوتيوب', size: 16, w: FontWeight.w800, c: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
