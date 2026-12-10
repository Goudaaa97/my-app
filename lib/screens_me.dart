import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'extras.dart';
import 'figure.dart';
import 'screens_food.dart' show movAvg;
import 'screens_today.dart' show Divider1, PAD;
import 'health_sync.dart';
import 'store.dart';
import 'theme.dart';

final List<List<String>> GYM_OPTS = List.generate(7, (i) => [i.toString(), i == 0 ? 'مفيش' : (i == 1 ? 'يوم واحد' : (i == 2 ? 'يومين' : '$i أيام'))]);

class NumF extends StatelessWidget {
  final Store st;
  final String f;
  const NumF(this.st, this.f, {super.key});
  @override
  Widget build(BuildContext context) {
    final cur = (st.P[f] ?? '').toString();
    return Field(cur, center: true, kb: const TextInputType.numberWithOptions(decimal: true), onChange: (v) {
      final d = double.tryParse(v);
      if (d != null) st.setP(f, d % 1 == 0 ? d.toInt() : d);
    });
  }
}

class NumAnim extends StatelessWidget {
  final double v;
  final double size;
  const NumAnim(this.v, this.size, {super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: v),
        duration: const Duration(milliseconds: 600),
        builder: (_, val, __) => TC(fmt(val), size: size, w: FontWeight.w900),
      );
}

class PayBox extends StatelessWidget {
  final Store st;
  final String title;
  final String value;
  final String? link;
  const PayBox(this.st, this.title, this.value, this.link, {super.key});
  @override
  Widget build(BuildContext context) {
    final p = palOf(context);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(color: p.bg, borderRadius: BorderRadius.circular(10)),
      child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(width: 5, color: Yel),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(title, size: 16, w: FontWeight.bold),
              TC(value, size: 24, w: FontWeight.w900),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                ChipBtn(link == null ? 'انسخ الرقم' : 'انسخ العنوان', onClick: () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  st.subMsg = link == null ? 'اتنسخ الرقم.' : 'اتنسخ العنوان.';
                  st.bump();
                }),
                if (link != null)
                  ChipBtn('افتح رابط الدفع', onClick: () => launchUrl(Uri.parse(link!), mode: LaunchMode.externalApplication)),
                ChipBtn('ابعت سكرين شوت الدفع', onClick: () => launchUrl(Uri.parse('https://wa.me/message/AKHD5VTVA3NWK1'), mode: LaunchMode.externalApplication)),
                ChipBtn('دفعت؟ اتأكد', onClick: () => st.loadSub2(checking: true)),
              ]),
              const SizedBox(height: 6),
              T('بعد التحويل ابعت سكرين شوت الدفع على واتساب. التفعيل بيتم يدوي بعد ما نتأكد من التحويل، فممكن ياخد شوية وقت.', size: 14, c: p.mute),
            ]),
          ),
        ),
      ])),
    );
  }
}

class MeTab extends StatefulWidget {
  final Store st;
  const MeTab(this.st, {super.key});
  @override
  State<MeTab> createState() => _MeTabState();
}

class _MeTabState extends State<MeTab> {
  String wIn = '';
  String gT = 'bw';
  String gV = '';
  String gEx = '';
  bool showIp = false;
  bool showW = false;
  String plan = 'monthly';
  String phone = '';
  String ibMsg = '';
  bool ibBusy = false;

  Future<void> _pickInbody() async {
    final st = widget.st;
    if (ibBusy) return;
    setState(() => ibMsg = '');
    PlatformFile? f;
    try {
      f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      );
    } catch (_) {
      if (mounted) setState(() => ibMsg = 'مقدرتش أفتح مختار الملفات، جرّب تاني.');
      return;
    }
    if (f == null) return;
    final ext = (f.extension ?? '').toLowerCase();
    final pdf = ext == 'pdf';
    final bytes = await f.readAsBytes();
    if (bytes == null) {
      if (mounted) setState(() => ibMsg = 'مقدرتش أفتح الملف ده، جرّب تاني.');
      return;
    }
    if (bytes.length > 4000000) {
      if (mounted) {
        setState(() => ibMsg = pdf
            ? 'الملف كبير، ابعت صورة (سكرين شوت) للتقرير بدل الـ PDF.'
            : 'الصورة كبيرة، اعملها سكرين شوت أو صوّرها تاني.');
      }
      return;
    }
    final mt = pdf
        ? 'application/pdf'
        : (ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));
    setState(() {
      ibBusy = true;
      ibMsg = 'بيقرا التقرير… ده ممكن ياخد نص دقيقة.';
    });
    final m = await st.analyzeInbody(base64Encode(bytes), mt);
    if (mounted) {
      setState(() {
        ibBusy = false;
        ibMsg = m;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // بعد أول فريم: loadSub2 بتعمل bump، ولو نُدت من جوه البناء بتكسر الفريم.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.st.loadSub2();
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final p = palOf(context);
    final P = st.P;
    final k = calc(P);
    final allEx = E.values.where((e) => e.t != 'k').expand((e) => [e.en, ...e.alts]).toSet().toList()..sort();
    if (gEx.isEmpty && allEx.isNotEmpty) gEx = allEx.first;
    final r10 = (double x) => (x / 10).round() * 10.0;
    final ws = ((P['weights'] as List?) ?? []).whereType<Map>().toList();
    final jg = st.jobGym();
    final goal = P['goal'] as String? ?? 'recomp';

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: PAD, right: PAD, top: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TC('بياناتي وسعراتي', size: 30, w: FontWeight.w800),
            T(
              st.ibOn
                  ? 'الحساب مبني على تقرير InBody بتاعك (كتلة جسمك من غير دهون) بمعادلة Katch-McArdle، فهو أدق من الحساب بالوزن بس.'
                  : 'غيّر الأرقام دي لأرقامك. الحساب بمعادلة Mifflin-St Jeor وتقديري. ارفع تقرير InBody تحت عشان حساب أدق.',
              size: 16,
              c: p.mute,
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: Lbl('النوع', child: SelectBox(options: const [['m', 'ذكر'], ['f', 'أنثى']], value: (P['sex'] ?? 'm') as String, onPick: (v) => setState(() => st.setP('sex', v)))),
              ),
              const SizedBox(width: 10),
              Expanded(child: Lbl('السن', child: NumF(st, 'age'))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Lbl('الوزن كجم', child: NumF(st, 'w'))),
              const SizedBox(width: 10),
              Expanded(child: Lbl('الطول سم', child: NumF(st, 'h'))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Lbl('نوع شغلك',
                    child: SelectBox(
                      options: JOBS.map((j) => [j[0], jobWithGym(j[1], jg.gym)]).toList(),
                      value: jg.job,
                      onPick: (v) => setState(() => st.setJobGym(v, jg.gym)),
                    )),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Lbl('أيام الجيم في الأسبوع',
                    child: SelectBox(options: GYM_OPTS, value: jg.gym.toString(), onPick: (v) => setState(() => st.setJobGym(jg.job, int.parse(v))))),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: T('${actLabel(jg.job, jg.gym)} · معامل النشاط ${dbl(P['act']).toStringAsFixed(3)}', size: 13, c: p.mute),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Lbl('الهدف', child: SelectBox(options: GOALS, value: goal, onPick: (v) => setState(() => st.setP('goal', v)))),
              ),
              const Spacer(),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: Lbl('الجدول',
                    child: SelectBox(options: PLAN_LABELS_FULL, value: (P['plan'] ?? 'ppl') as String, onPick: (v) => setState(() => st.setP('plan', v)))),
              ),
              const Spacer(),
            ]),
            if (st.signedIn && st.saveState.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Expanded(
                    child: T(st.saveState, size: 13, c: st.saveState.startsWith('اتحفظ') ? Grn : Red),
                  ),
                  if (st.saveState.startsWith('مش'))
                    GhostBtn('جرّب تاني', full: false, onClick: () => setState(st.retrySave)),
                ]),
              ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _stat(context, r10(k.t), 'سعرة في اليوم', Grn)),
              const SizedBox(width: 12),
              Expanded(child: _stat(context, k.p, 'جرام بروتين', Red)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _stat(context, k.c, 'جرام كارب', Yel)),
              const SizedBox(width: 12),
              Expanded(child: _stat(context, k.f, 'جرام دهون', Blue)),
            ]),
            const SizedBox(height: 12),
            Builder(builder: (_) {
              final mx = (208 - 0.7 * dbl(P['age'])).roundToDouble();
              return BulletList([
                'حرقك اليومي حوالي ${fmt(r10(k.tdee))} سعرة. ${goal == 'recomp' ? 'عجز صغير (15٪) مع بروتين عالي يخليك تخس دهون وتبني عضل.' : (goal == 'loss' ? 'برنامج التخسيس: عجز 25٪ يعني حوالي ½–¾ كجم في الأسبوع، والبروتين العالي بيحافظ على عضلك.' : '')}',
                'البروتين على 4 وجبات: حوالي ${fmt(k.p / 4)} جرام في الوجبة (≈ ${fmt(k.p / 4 / 31 * 100)} جرام صدور فراخ).',
                'نبض الكارديو المريح (Zone 2): ${fmt(mx * 0.6)}–${fmt(mx * 0.7)} نبضة في الدقيقة.',
                'وزن نفسك الصبح 3 مرات في الأسبوع وخد المتوسط؛ لو ما اتحركش أسبوعين، اسأل المدرب.',
              ], size: 16);
            }),
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: TC('وزنك', size: 18, w: FontWeight.w800)),
                  Builder(builder: (_) {
                    final a = ws.map((e) => dbl(e['w'])).toList();
                    String txt;
                    if (a.length < 2) {
                      txt = a.isNotEmpty ? 'آخر وزن: ${n1(a.last)} كجم' : '';
                    } else {
                      final avg = movAvg(a);
                      final ch = avg.last - avg.first;
                      txt = 'المتوسط ${ch <= 0 ? 'نزل' : 'زاد'} ${n1(ch.abs())} كجم';
                    }
                    return T(txt, size: 13, c: p.mute);
                  }),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: Field(wIn, onChange: (v) => setState(() => wIn = v), placeholder: 'وزن النهارده الصبح (كجم)', kb: const TextInputType.numberWithOptions(decimal: true)),
                  ),
                  const SizedBox(width: 8),
                  Btn('سجّل', full: false, onClick: () {
                    final d = double.tryParse(wIn);
                    if (d != null) {
                      st.addWeight(d);
                      setState(() => wIn = '');
                    }
                  }),
                ]),
                Builder(builder: (_) {
                  final a = ws.map((e) => dbl(e['w'])).toList();
                  if (a.length < 2) {
                    return SizedBox(
                      height: 170,
                      child: Center(child: T('سجّل وزنك 3 مرات في الأسبوع والرسم هيظهر هنا', size: 14, c: p.mute, align: TextAlign.center)),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: LineChart(a, color: Blue, avgLine: movAvg(a), padLo: 1, padHi: 1, height: 170),
                  );
                }),
              ]),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TC('أهدافي', size: 18, w: FontWeight.w800),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 10),
                  child: T('حط هدف، ولما توصله هيطلع لك إنجاز ويتسجّل في السجل.', size: 13, c: p.mute),
                ),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Lbl('نوع الهدف',
                        child: SelectBox(
                          options: const [['bw', 'أوصل لوزن جسم'], ['lift', 'أشيل وزن في تمرين'], ['ses', 'عدد جلسات']],
                          value: gT,
                          onPick: (v) => setState(() => gT = v),
                        )),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Lbl(gT == 'ses' ? 'عدد الجلسات' : 'الوزن المطلوب (كجم)',
                        child: Field(gV, onChange: (v) => setState(() => gV = v), kb: const TextInputType.numberWithOptions(decimal: true))),
                  ),
                ]),
                if (gT == 'lift')
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Lbl('التمرين', child: SelectBox(options: allEx.map((e) => [e, e]).toList(), value: gEx, onPick: (v) => setState(() => gEx = v))),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Btn('ضيف الهدف', onClick: () {
                    st.addGoal(gT, double.tryParse(gV) ?? 0, gT == 'lift' ? gEx : null);
                    setState(() => gV = '');
                  }),
                ),
                Builder(builder: (_) {
                  final gl = ((P['goals'] as List?) ?? []).whereType<Map>().toList();
                  if (gl.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: T('مفيش أهداف لسه.', size: 13, c: p.mute),
                    );
                  }
                  return Column(children: List.generate(gl.length, (i) {
                    final g = gl[i];
                    final done = dbl(g['done']) > 0;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          Expanded(child: T('${st.goalText(g)}${done ? ' ✓' : ''}', size: 16)),
                          GestureDetector(
                            onTap: () => setState(() => st.delGoal(i)),
                            child: SizedBox(width: 36, height: 36, child: Center(child: T('×', size: 20, c: p.mute))),
                          ),
                        ]),
                        Meter(done ? 1 : st.goalProg(g), done ? Grn : Yel),
                        const SizedBox(height: 4),
                        const Divider1(),
                      ]),
                    );
                  }));
                }),
              ]),
            ),
            const SizedBox(height: 14),
            Panel(
              startBar: Blue,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TC('تحليل تقرير InBody', size: 18, w: FontWeight.w800),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 10),
                  child: T('ارفع صورة أو PDF لتقرير InBody، والمدرب يقرا الأرقام ويحسب سعراتك على عضلك ودهونك. تحليل التقرير في Pro.', size: 13, c: p.mute),
                ),
                Builder(builder: (_) {
                  final r = st.ib;
                  if (r == null) return const SizedBox.shrink();
                  final cells = <List<Object?>>[
                    ['الوزن', r['w'], 'كجم', Blue],
                    ['نسبة الدهون', r['bf'], '٪', Red],
                    ['العضل الهيكلي', r['smm'], 'كجم', Grn],
                    ['الجسم من غير دهون', r['lbm'], 'كجم', Grn],
                    ['الحرق الأساسي', r['bmr'], 'سعرة', Yel],
                    ['الدهون الحشوية', r['vf'], 'مستوى', Red],
                    ['ماء الجسم', r['water'], 'كجم', Blue],
                    ['المعادن', r['minerals'], 'كجم', Yel],
                    ['الطول', r['h'], 'سم', Grn],
                    ['السن', r['age'], 'سنة', Blue],
                  ].where((c) => c[1] != null).toList();
                  final noHeight = r['h'] == null;
                  final notes = ((r['notes'] as List?) ?? const []).map((e) => e.toString()).toList();
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    T('آخر تقرير: ${r['d']}', size: 13, c: p.mute),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final c in cells)
                        Container(
                          decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            TC('${n1(dbl(c[1]))}', size: 22, w: FontWeight.w900, c: c[3] as Color),
                            T('${c[0]} (${c[2]})', size: 12, c: p.mute),
                          ]),
                        ),
                    ]),
                    if (noHeight)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: T('التقرير ده مفيهوش طول، فالطول في بياناتك سايب زي ما هو.', size: 13, c: p.mute),
                      ),
                    if (notes.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 4),
                        child: TC('قراءة المدرب للتقرير', size: 16, w: FontWeight.w800),
                      ),
                      BulletList(notes, size: 15, raw: true),
                    ],
                    if (st.ibPrev != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Container(
                          decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.all(10),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            TC('قبل وبعد', size: 15, w: FontWeight.w800),
                            const SizedBox(height: 6),
                            Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  T('قبل', size: 12, c: p.mute),
                                  T('${fmt(dbl(st.ibPrev!['t']))} سعرة · ${fmt(dbl(st.ibPrev!['p']))} بروتين', size: 14),
                                ]),
                              ),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  T('بعد', size: 12, c: p.mute),
                                  T('${fmt((calc(st.P).t / 10).round() * 10.0)} سعرة · ${fmt(calc(st.P).p)} بروتين', size: 14, w: FontWeight.w700),
                                ]),
                              ),
                            ]),
                            const SizedBox(height: 8),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: ChipBtn('رجّع القديم', onClick: () => setState(() => st.revertIb())),
                            ),
                          ]),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(spacing: 6, runSpacing: 6, children: [
                        ChipBtn('استخدم أرقام InBody في الحساب', on: st.ibOn, onClick: () => setState(() => st.setIbOff(false))),
                        ChipBtn('ارجع للحساب العادي (من غير InBody)', on: !st.ibOn, onClick: () => setState(() => st.setIbOff(true))),
                      ]),
                    ),
                  ]);
                }),
                const SizedBox(height: 10),
                Btn(ibBusy ? 'بيقرا التقرير…' : '📄 ارفع تقرير InBody', onClick: _pickInbody),
                if (ibMsg.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: T(ibMsg, size: 14, c: ibBusy ? p.mute : (ibMsg.startsWith('تمام') ? Grn : Red)),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            const HealthConnectCard(),
            const SizedBox(height: 14),
            WeeklyHealthCard(st),
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TC('المظهر', size: 18, w: FontWeight.w800),
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 8),
                  child: T('الافتراضي داكن زي الموقع.', size: 13, c: p.mute),
                ),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final v in const [
                    ['dark', 'داكن'],
                    ['light', 'فاتح'],
                    ['system', 'زي الجهاز']
                  ])
                    ChipBtn(v[1], on: st.themeMode == v[0], onClick: () => setState(() => st.setTheme(v[0]))),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TC('اللغة', size: 18, w: FontWeight.w800),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  ChipBtn('عربي', on: !Lang.en, onClick: () => setState(() => st.setLang('ar'))),
                  ChipBtn('English', on: Lang.en, onClick: () => setState(() => st.setLang('en'))),
                ]),
              ]),
            ),
            const SizedBox(height: 6),
            ExtrasPanels(st),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: GhostBtn('اتفرّج على شرح التطبيق تاني', onClick: () => setState(() => st.onb = 0)),
            ),
            T('بياناتك محفوظة في حسابك وخاصة بيك، وتلاقيها من أي جهاز.', size: 13, c: p.mute),
            if (st.signedIn) ...[
              const SizedBox(height: 14),
              Panel(
                startBar: Yel,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TC('اشتراك Pro', size: 18, w: FontWeight.w800),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: T(st.subText, size: 16),
                  ),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    ChipBtn('${st.priceM} جنيه / شهري', on: plan == 'monthly', onClick: () => setState(() => plan = 'monthly')),
                    ChipBtn('${st.priceQ} جنيه / 3 شهور', on: plan == 'quarterly', onClick: () => setState(() => plan = 'quarterly')),
                    ChipBtn('${st.priceY} جنيه / سنوي (بدل ${st.priceYW})',
                        on: plan == 'yearly', onClick: () => setState(() => plan = 'yearly')),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 6),
                    child: T('Pro = المدرب الذكي 30 رسالة في اليوم بدل 5.', size: 13, c: p.mute),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(children: [
                      GhostBtn('ادفع بمحفظة (فودافون كاش)', onClick: () => setState(() => showW = true)),
                      const SizedBox(height: 8),
                      GhostBtn('ادفع بإنستا باي', onClick: () {
                        setState(() => showIp = true);
                        launchUrl(Uri.parse('https://ipn.eg/S/goudaaz/instapay/'), mode: LaunchMode.externalApplication);
                      }),
                    ]),
                  ),
                  if (showW) PayBox(st, 'حوّل ${st.priceFor(plan)} جنيه على محفظة فودافون كاش:', '01070642722', null),
                  if (showIp) PayBox(st, 'حوّل ${st.priceFor(plan)} جنيه على عنوان إنستا باي:', 'goudaaz@instapay', 'https://ipn.eg/S/goudaaz/instapay/'),
                  if (st.subMsg.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: T(st.subMsg, size: 13, c: p.mute),
                    ),
                ]),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: GhostBtn('خروج من الحساب', onClick: () => st.signOut()),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: T('الأرقام تقديرية. لو عندك إصابة أو مشكلة صحية اسأل دكتور.', size: 13, c: p.mute),
            ),
          ]),
        ),
      ],
    );
  }

  Widget _stat(BuildContext context, double v, String label, Color c) {
    final p = palOf(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(height: 4, color: c),
      const SizedBox(height: 6),
      NumAnim(v, 32),
      T(label, size: 13, c: p.mute),
    ]);
  }
}



/// كارت Health Connect: صلاحية + مزامنة آخر ٧ أيام.
class HealthConnectCard extends StatefulWidget {
  const HealthConnectCard({super.key});

  @override
  State<HealthConnectCard> createState() => _HealthConnectCardState();
}

class _HealthConnectCardState extends State<HealthConnectCard> {
  bool _busy = false;
  bool? _avail;
  bool _ok = false;
  String _msg = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final a = await HealthSync.available();
    final g = a ? await HealthSync.granted() : false;
    if (!mounted) return;
    setState(() {
      if (_ok && !g) {
        _msg = 'الصلاحية اتشالت من إعدادات Health Connect، فالمزامنة وقفت. '
            'لو رجّعتها من الإعدادات، اضغط «مزامنة آخر ٧ أيام».';
      }
      _avail = a;
      _ok = g;
    });
  }

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _msg = '';
    });
    final ok = await HealthSync.ask();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = ok;
      _msg = ok ? 'تمام، مسموح للتطبيق يقرا من Health Connect.' : 'مفيش صلاحية. تقدر تديها من إعدادات Health Connect.';
    });
  }

  Future<void> _sync() async {
    setState(() {
      _busy = true;
      _msg = '';
    });
    try {
      final n = await HealthSync.sync(days: 7);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _msg = n < 0
            ? 'محتاج صلاحية Health Connect الأول.'
            : (n == 0 ? 'مفيش بيانات في آخر ٧ أيام.' : 'اترفع $n صف من آخر ٧ أيام.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _msg = 'مش عارف أزامن دلوقتي. جرّب تاني.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _avail;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TC('Health Connect', size: 18, w: FontWeight.w800),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: T(
            a == null
                ? 'بنتأكد من الجهاز…'
                : (a
                    ? 'التطبيق بيقرا خطواتك ونبضك ونومك ووزنك وسعراتك، ومبيكتبش حاجة في Health Connect. مفيش ضغط دم خالص.'
                    : 'Health Connect مش متاح على الجهاز ده.'),
            size: 13,
          ),
        ),
        if (a == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: T(
              'ملخص الساعة بيتفضل على جهازك، ومش بيتبعت للمدرب غير لو فعّلته بنفسك من «ملخص الأسبوع» تحت. '
              'لو صلاحية Health Connect اتشالت من إعدادات الجهاز، المزامنة بتقف لوحدها.',
              size: 12,
            ),
          ),
        if (a == true)
          Wrap(spacing: 6, runSpacing: 6, children: [
            Btn(_busy ? 'لحظة…' : (_ok ? 'مزامنة آخر ٧ أيام' : 'اربط Health Connect'),
                onClick: _busy ? () {} : (_ok ? _sync : _connect)),
            if (_ok) ChipBtn('متزامن', on: true, onClick: _refresh),
          ]),
        if (_msg.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: T(_msg, size: 13),
          ),
      ]),
    );
  }
}


/// ملخص أسبوعي لبيانات الساعة.
class WeeklyHealthCard extends StatelessWidget {
  final Store st;
  const WeeklyHealthCard(this.st, {super.key});

  @override
  Widget build(BuildContext context) {
    final h = st.health;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TC('ملخص الأسبوع', size: 18, w: FontWeight.w800),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: T(h.headline, size: 13),
        ),
        for (final f in h.flags)
          Padding(padding: const EdgeInsets.only(bottom: 4), child: T('• $f', size: 13)),
        if (!h.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: T('${h.daysWithData} يوم فيه بيانات من آخر ٧ أيام.', size: 13),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: T(
            st.sendHealthToCoach
                ? 'لو فعّلتها: وقت ما تطلب من المدرب رأي في يومك، بيوصله متوسط آخر ٧ أيام من الساعة — '
                    'الخطوات، النوم، نبض الراحة، سعرات النشاط، وتغيّر الوزن — ومش بيوصله أي حاجة تانية من جهازك.'
                : 'الملخص ده ليك على جهازك، ومش بيتبعت لحد. لو عايز المدرب يشوفه وقت ما تطلب منه رأي في يومك، '
                    'فعّل الخيار ده — هيوصله متوسط آخر ٧ أيام من الساعة بس (خطوات، نوم، نبض الراحة، سعرات، تغيّر الوزن). '
                    'المزامنة والملخص شغالين سواء فعّلته ولا لأ.',
            size: 12,
          ),
        ),
        Row(children: [
          Expanded(
            child: T(
              st.sendHealthToCoach
                  ? 'المدرب بيشوف ملخص الساعة'
                  : 'خلّي المدرب يشوف ملخص الساعة',
              size: 13,
              w: FontWeight.w700,
            ),
          ),
          Switch(
            value: st.sendHealthToCoach,
            onChanged: (v) => st.setSendHealthToCoach(v),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Btn('حدّث من Health Connect', onClick: () => st.loadHealth()),
        ),
      ]),
    );
  }
}
