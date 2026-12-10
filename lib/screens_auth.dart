import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'store.dart';
import 'theme.dart';

const Color _AuthLbl = Color(0xFFC9CBD1);
const Color _AuthDim = Color(0xFFA3A6AD);
const Color _AuthField = Color(0xFF24262B);
const Color _AuthLine = Color(0xFF3A3D44);
const Color _Ink = Color(0xFF141518);

// ===================== Auth =====================
class AuthScreen extends StatefulWidget {
  final Store st;
  const AuthScreen(this.st, {super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool signUp = false;
  String email = '', pass = '', name = '', phone = '', birth = '', msg = '';

  @override
  void initState() {
    super.initState();
    widget.st.addListener(_onStore);
  }

  @override
  void dispose() {
    widget.st.removeListener(_onStore);
    super.dispose();
  }

  /// Sign-in/sign-up errors land on the store's toast; show them right here,
  /// otherwise the button stays on "لحظة…" with no reason.
  void _onStore() {
    final t = widget.st.toast;
    if (t.isEmpty || t == msg) return;
    widget.st.toast = '';
    if (mounted) setState(() => msg = t);
  }

  Future<void> _pickBirth() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime(2000, 1, 1),
      firstDate: DateTime(1930, 1, 1),
      lastDate: DateTime(2014, 12, 31),
    );
    if (d == null) return;
    setState(() => birth = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    return Container(
      color: Rack,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          children: [
            const SizedBox(height: 24),
            const Center(child: TC('رفيق الحديد', size: 44, c: Colors.white)),
            const SizedBox(height: 12),
            const Center(child: Logo(size: 76)),
            const SizedBox(height: 12),
            const T('ادخل بحسابك عشان تمارينك وأكلك يتحفظوا ويتابعوك من أي موبايل.', size: 16, c: DimTxt),
            const SizedBox(height: 12),
            if (signUp) ...[
              Lbl('اسمك', c: _AuthLbl, child: Field(name, onChange: (v) => setState(() => name = v), dark: true)),
              const SizedBox(height: 12),
              Lbl('رقم الموبايل', c: _AuthLbl, child: Field(phone, onChange: (v) => setState(() => phone = v), placeholder: '01xxxxxxxxx', kb: TextInputType.phone, dark: true, latin: true)),
              const SizedBox(height: 12),
              Lbl(
                'تاريخ الميلاد',
                c: _AuthLbl,
                child: GestureDetector(
                  onTap: _pickBirth,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    decoration: BoxDecoration(color: _AuthField, borderRadius: BorderRadius.circular(9), border: Border.all(color: _AuthLine)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    alignment: AlignmentDirectional.centerStart,
                    child: T(birth.isEmpty ? 'اختار التاريخ' : birth, size: 16, c: birth.isEmpty ? const Color(0xFF8A8D94) : Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Lbl('الإيميل', c: _AuthLbl, child: Field(email, onChange: (v) => setState(() => email = v), kb: TextInputType.emailAddress, dark: true, latin: true)),
            const SizedBox(height: 12),
            // من غير أي كلام عن الحد الأدنى في الدخول: السيرفر هو اللي بيحكم،
            // وحساب قديم بـ6-7 خانات لازم يقدر يدخل. الحد الأدنى بيتقال في
            // إنشاء الحساب بس (تحت الخانة).
            Lbl('الباسورد', c: _AuthLbl, child: Field(pass, onChange: (v) => setState(() => pass = v), kb: TextInputType.visiblePassword, dark: true, password: true, latin: true)),
            if (signUp)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: T('8 خانات على الأقل، حروف أو أرقام', size: 12, c: _AuthLbl),
              ),
            const SizedBox(height: 12),
            Btn(st.loading ? 'لحظة…' : (signUp ? 'اعمل الحساب' : 'دخول'), enabled: !st.loading, onClick: () {
              final ph = phone.replaceAll(RegExp(r'[^0-9]'), '');
              if (email.trim().isEmpty || pass.isEmpty) {
                setState(() => msg = 'اكتب الإيميل والباسورد.');
                return;
              }
              // الحد الأدنى بيتفرض عند إنشاء الحساب بس؛ وقت الدخول السيرفر هو
              // اللي بيحكم، عشان حساب قديم ما يتقفلش على صاحبه.
              if (signUp && pass.length < 8) {
                setState(() => msg = 'الباسورد لازم يكون 8 خانات على الأقل.');
                return;
              }
              if (signUp && name.trim().length < 2) {
                setState(() => msg = 'اكتب اسمك.');
                return;
              }
              if (signUp && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(birth)) {
                setState(() => msg = 'اختار تاريخ ميلادك.');
                return;
              }
              if (signUp && !RegExp(r'^01[0125]\d{8}$').hasMatch(ph)) {
                setState(() => msg = 'اكتب رقم موبايل مصري صح (11 رقم يبدأ بـ 01).');
                return;
              }
              setState(() => msg = 'لحظة…');
              if (signUp) {
                st.signUp(email, pass, name, ph, birth);
              } else {
                st.signIn(email, pass);
              }
            }),
            const SizedBox(height: 10),
            Btn(signUp ? 'عندي حساب، دخول' : 'معنديش حساب، اعمل حساب جديد', bg: _AuthField, fg: Colors.white, onClick: () {
              setState(() {
                signUp = !signUp;
                msg = '';
              });
            }),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () async {
                if (email.trim().isEmpty) {
                  setState(() => msg = 'اكتب إيميلك فوق الأول.');
                  return;
                }
                setState(() => msg = 'لحظة…');
                final r = await st.forgot(email);
                if (mounted) setState(() => msg = r);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: const T('نسيت الباسورد', size: 15, w: FontWeight.w600, c: Yel),
              ),
            ),
            if (msg.isNotEmpty) T(msg, size: 14, c: DimTxt),
          ],
        ),
      ),
    );
  }
}

// ===================== Onboarding =====================
class Onboarding extends StatefulWidget {
  final Store st;
  const Onboarding(this.st, {super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  int pg = 0;
  String w = '', h = '', a = '';
  String sex = 'm';
  int days = 3;
  String goal = 'recomp';

  @override
  void initState() {
    super.initState();
    w = (widget.st.P['w'] ?? '').toString();
    h = (widget.st.P['h'] ?? '').toString();
    a = (widget.st.P['age'] ?? '').toString();
  }

  String get _daysNote {
    switch (days) {
      case 1:
        return 'جلسة واحدة جسم كامل.';
      case 2:
        return 'يومين جسم كامل A/B.';
      case 3:
        return 'صدر/ضهر/رجل (أو دواير تخسيس لو هدفك تخسيس).';
      case 4:
        return 'علوي/سفلي.';
      case 5:
        return 'صدر/ضهر/رجل + علوي/سفلي.';
      case 6:
        return 'صدر/ضهر/رجل مرتين.';
      default:
        return '6 أيام حديد + يوم استشفاء.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    return PopScope(
      canPop: false,
      child: Container(
        color: Rack,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(3, (i) {
                final on = i == pg;
                return Container(
                  width: on ? 22 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(color: on ? Yel : const Color(0xFF444850), borderRadius: BorderRadius.circular(4)),
                );
              })),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(children: [
                  if (pg == 0) ...[
                    Container(
                      decoration: BoxDecoration(color: Yel, borderRadius: BorderRadius.circular(28)),
                      padding: const EdgeInsets.only(top: 34, bottom: 26),
                      child: Column(children: [
                        SizedBox(
                          width: 260,
                          height: 96,
                          child: CustomPaint(painter: _BarPainter()),
                        ),
                        const SizedBox(height: 8),
                        const TC('شد حيلك، أنا معاك', size: 17, w: FontWeight.w800, c: _Ink),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    const TC('أهلًا يا بطل،\nأنا رفيقك في الجيم', size: 28, w: FontWeight.w800, c: Colors.white, align: TextAlign.center),
                    const SizedBox(height: 8),
                    const T('هقولك تتمرّن إيه كل يوم، وتشيل قد إيه، وتاكل إيه. وأفرح معاك بكل رقم جديد.', size: 17, c: _AuthLbl, align: TextAlign.center),
                  ] else if (pg == 1) ...[
                    const TC('كل اللي محتاجه في مكان واحد', size: 28, w: FontWeight.w800, c: Colors.white),
                    const SizedBox(height: 12),
                    for (final it in const [
                      [Red, 'تمرين النهارده', 'جدول 3 أيام، وكل تمرين بشرح ورسم متحرك واسم الجهاز.'],
                      [Blue, 'يزوّد معاك الوزن', 'سجّل اللي شلته، وهو يقولك تزوّد ولا تثبّت ولا تخفّف.'],
                      [Grn, 'أكل مصري على قدّك', 'خطة بالفول والفراخ والرز، متظبطة على سعراتك.'],
                      [Yel, 'أهداف وإنجازات ومدرب ذكي', 'حط هدفك، واحتفل لما توصله، واسأل المدرب في أي حاجة.'],
                    ])
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(color: const Color(0xFF1F2024), borderRadius: BorderRadius.circular(12)),
                        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Container(width: 5, color: it[0] as Color),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                TC(it[1] as String, size: 17, w: FontWeight.w800, c: Colors.white),
                                T(it[2] as String, size: 14, c: _AuthLbl),
                              ]),
                            ),
                          ),
                        ])),
                      ),
                  ] else ...[
                    const TC('عرّفني بيك', size: 28, w: FontWeight.w800, c: Colors.white),
                    const T('عشان أحسب سعراتك وأوزانك صح. تقدر تغيّرهم بعدين من "بياناتي".', size: 15, c: _AuthDim),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: Lbl('الوزن (كجم)', c: _AuthLbl, child: Field(w, onChange: (v) => setState(() => w = v), kb: const TextInputType.numberWithOptions(decimal: true), dark: true, latin: true))),
                      const SizedBox(width: 10),
                      Expanded(child: Lbl('الطول (سم)', c: _AuthLbl, child: Field(h, onChange: (v) => setState(() => h = v), kb: TextInputType.number, dark: true, latin: true))),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: Lbl('السن', c: _AuthLbl, child: Field(a, onChange: (v) => setState(() => a = v), kb: TextInputType.number, dark: true, latin: true))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Lbl('النوع', c: _AuthLbl, child: Wrap(spacing: 6, children: [
                          ChipBtn('ذكر', on: sex == 'm', onClick: () => setState(() => sex = 'm')),
                          ChipBtn('أنثى', on: sex == 'f', onClick: () => setState(() => sex = 'f')),
                        ])),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    const TC('هتروح الجيم كام يوم في الأسبوع؟', size: 18, w: FontWeight.w800, c: Colors.white),
                    Wrap(spacing: 6, runSpacing: 6, children: List.generate(7, (i) {
                      final n = i + 1;
                      return ChipBtn(fmt(n.toDouble()), on: days == n, onClick: () => setState(() => days = n));
                    })),
                    const SizedBox(height: 6),
                    T(_daysNote, size: 13, c: _AuthDim),
                    const SizedBox(height: 12),
                    const TC('هدفك إيه؟', size: 18, w: FontWeight.w800, c: Colors.white),
                    ...GOALS.map((g) {
                      final on = goal == g[0];
                      return GestureDetector(
                        onTap: () => setState(() => goal = g[0]),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(color: on ? Yel : _AuthField, borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.all(14),
                          child: TC(g[1], size: 16, w: FontWeight.w800, c: on ? _Ink : Colors.white),
                        ),
                      );
                    }),
                  ],
                ]),
              ),
              const SizedBox(height: 6),
              Btn(pg < 2 ? 'التالي' : 'يلا نبدأ', onClick: () {
                if (pg < 2) {
                  setState(() => pg++);
                  return;
                }
                final ww = double.tryParse(w);
                final hh = double.tryParse(h);
                final aa = int.tryParse(a);
                if (ww != null) st.P['w'] = ww;
                if (hh != null) st.P['h'] = hh;
                if (aa != null) st.P['age'] = aa;
                st.P['sex'] = sex;
                st.setPlanDays(days);
                st.setGoalOnb(goal);
                st.finishOnb(true);
              }),
              GestureDetector(
                onTap: () => st.finishOnb(false),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: T('تخطّي', size: 15, c: _AuthDim),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 260;
    void r(double x, double y, double w, double h, Color c, double rr) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x * s, y * s, w * s, h * s), Radius.circular(rr * s)), Paint()..color = c);
    }

    r(6, 43, 248, 10, _Ink, 5);
    r(30, 14, 16, 68, Red, 5);
    r(50, 6, 18, 84, Blue, 5);
    r(72, 28, 7, 40, _Ink, 2);
    r(181, 28, 7, 40, _Ink, 2);
    r(192, 6, 18, 84, Blue, 5);
    r(214, 14, 16, 68, Red, 5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// ===================== Tour =====================
class Tour extends StatefulWidget {
  final Store st;
  final ValueChanged<String> setTab;
  const Tour(this.st, this.setTab, {super.key});
  @override
  State<Tour> createState() => _TourState();
}

class _TourState extends State<Tour> {
  @override
  void initState() {
    super.initState();
    final t = widget.st.site['TOUR'] as List?;
    if (t != null && widget.st.tour < t.length) {
      widget.setTab((t[widget.st.tour] as List)[0] as String);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final T0 = st.site['TOUR'] as List?;
    if (T0 == null) {
      st.tour = -1;
      return const SizedBox.shrink();
    }
    final i = st.tour;
    if (i >= T0.length) {
      st.tour = -1;
      return const SizedBox.shrink();
    }
    final s = T0[i] as List;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
        decoration: BoxDecoration(
          color: Rack,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Yel, width: 2),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          T('جولة سريعة · ${fmt((i + 1).toDouble())} من ${fmt(T0.length.toDouble())}', size: 12, c: Yel),
          const SizedBox(height: 6),
          TC(s[2].toString(), size: 19, w: FontWeight.w800, c: Colors.white),
          const SizedBox(height: 6),
          T(s[3].toString(), size: 15, c: _AuthLbl),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            GestureDetector(
              onTap: () => setState(() => st.tour = -1),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: T('تخطّي الجولة', size: 15, c: _AuthDim),
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => st.tour = (i + 1 >= T0.length) ? -1 : i + 1),
              child: Container(
                decoration: BoxDecoration(color: Yel, borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: TC(i == T0.length - 1 ? 'خلاص، فهمت' : 'التالي', size: 15, w: FontWeight.w800, c: _Ink),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ===================== Achievement dialog =====================
class AchDialog extends StatefulWidget {
  final Store st;
  final ({String t, String d}) a;
  const AchDialog(this.st, this.a, {super.key});
  @override
  State<AchDialog> createState() => _AchDialogState();
}

class _AchDialogState extends State<AchDialog> with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..forward();

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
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
      onTap: () {},
      child: Container(
        color: const Color(0xB30A0A0C),
        alignment: Alignment.center,
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(painter: _Confetti(t: _c.value)),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Container(
                decoration: BoxDecoration(color: p.bg, borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ScaleTransition(
                    scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Yel, border: Border.all(color: const Color(0xFF8B6803), width: 14)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const T('إنجاز جديد', size: 13, w: FontWeight.w600, c: Red),
                  TC(widget.a.t, size: 24, w: FontWeight.w800, align: TextAlign.center),
                  T(widget.a.d, size: 16, align: TextAlign.center),
                  const SizedBox(height: 8),
                  Btn('يلا نكمّل', onClick: () => widget.st.closeAch()),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Confetti extends CustomPainter {
  final double t;
  _Confetti({required this.t});
  @override
  void paint(Canvas canvas, Size size) {
    const cols = [Red, Blue, Yel, Grn];
    for (var i = 0; i < 60; i++) {
      final x = ((i * 53) % 100) / 100 * size.width;
      final y = (t * size.height * (0.7 + (i % 5) * 0.1)) - 40 + (i % 7) * 10;
      final dx = math.sin(t * 6 + i) * 20;
      canvas.drawRect(Rect.fromLTWH(x + dx, y, 8, 14), Paint()..color = cols[i % 4]);
    }
  }

  @override
  bool shouldRepaint(covariant _Confetti old) => old.t != t;
}
