import 'dart:async';

import 'package:flutter/material.dart';

import 'add_exercise_sheet.dart';
import 'coach_dock.dart';
import 'data.dart';
import 'extras.dart';
import 'screens_auth.dart';
import 'screens_coach.dart';
import 'screens_food.dart';
import 'screens_lib.dart';
import 'screens_me.dart';
import 'screens_today.dart';
import 'push.dart';
import 'store.dart';
import 'theme.dart';
import 'update.dart';
import 'version.dart';

void main() {
  // أي خطأ في الفتح بيتسجل وبيتعرض بدل ما التطبيق يفضل شاشة سودا من غير رسالة.
  runZonedGuarded(() async {
    FlutterError.onError = (FlutterErrorDetails d) {
      FlutterError.presentError(d);
      debugPrint('flutter error: ${d.exception}');
    };
    WidgetsFlutterBinding.ensureInitialized();
    // قبل أول فريم: بريفز وملفات مدمجة بس، وكل واحدة ليها سقف زمني ومحاولة
    // إنقاذ، عشان أي تعليق أو خطأ ما يمنعش الشاشة إنها تظهر خالص.
    try {
      await X.sp.timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('boot prefs: $e');
    }
    final st = Store();
    try {
      await st.init().timeout(const Duration(seconds: 8));
      await st.loadSite().timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('boot local: $e');
    }
    wireEffects(st);
    st.beginBoot();
    runApp(RafiqApp(st));
    // وكل اللي بياخد وقت (الشبكة، الإشعارات، Firebase) بعد أول فريم.
    unawaited(bootAfterFrame(st));
  }, (e, s) => debugPrint('uncaught: $e\n$s'));
}

/// الخطوات اللي بتعتمد على الشبكة أو على إضافات (Firebase/الإشعارات)، بعد أول فريم.
///
/// كل خطوة ليها سقف زمني وبتتبلع لوحدها: فشل واحدة مش بيمنع الباقي ولا بيمنع
/// التطبيق إنه يشتغل. قبل كده كانت كلها متستنية قبل runApp، فأي تعليق في أي
/// واحدة كان بيسيب شاشة سودا من غير أي رسالة.
Future<void> bootAfterFrame(Store st) async {
  unawaited(_bootStep(Reminder.init, 'reminder.init'));
  unawaited(_bootStep(Reminder.schedule, 'reminder.schedule'));
  unawaited(_bootStep(Push.init, 'push.init'));
  await _bootStep(st.bootAccount, 'account');
  try {
    await X.setStr('boot_step', 'done');
  } catch (_) {}
  if (st.signedIn) Push.sync();
}

/// سقف زمني + ابتلاع للخطأ لأي خطوة في الفتح.
Future<void> _bootStep(Future<void> Function() step, String tag) async {
  // أثر محفوظ في البريفز: لو الشاشة علّقت، آخر خطوة وصلها التطبيق بتتقرا بعد كده.
  try {
    await X.setStr('boot_step', tag);
  } catch (_) {}
  try {
    await step().timeout(const Duration(seconds: 20));
  } catch (e) {
    debugPrint('boot $tag: $e');
    try {
      await X.setStr('boot_fail', '$tag: $e');
    } catch (_) {}
  }
}

class RafiqApp extends StatefulWidget {
  final Store st;
  const RafiqApp(this.st, {super.key});
  @override
  State<RafiqApp> createState() => _RafiqAppState();
}

class _RafiqAppState extends State<RafiqApp> with WidgetsBindingObserver {
  int? _stopAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.st.signedIn && X.flag('bio', false)) widget.st.locked = true;
    // إذن الإشعارات لازم يتطلب والشاشة مفتوحة: من main() قبل runApp مفيش Activity
    // فالطلب بيرمي استثناء في صمت، ومن غير الإذن والتوكن الجهاز ما بيتسجلش على السيرفر.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (!X.flag('push_asked', false)) {
        await X.setFlag('push_asked', true);
        await Push.askPermission();
      }
      Push.sync();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      widget.st.flushNow();
      _stopAt = DateTime.now().millisecondsSinceEpoch;
    } else if (state == AppLifecycleState.resumed) {
      final s = widget.st;
      final at = _stopAt;
      if (at != null && s.signedIn && X.flag('bio', false) && DateTime.now().millisecondsSinceEpoch - at > 30000) {
        s.locked = true;
        s.notifyListeners();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.st,
      builder: (context, _) {
        final dark = widget.st.themeMode == 'light'
            ? false
            : (widget.st.themeMode == 'system'
                ? WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark
                : true);
        final pal = dark ? DarkPal : LightPal;
        return MaterialApp(
          title: 'رفيق الحديد',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            brightness: dark ? Brightness.dark : Brightness.light,
            scaffoldBackgroundColor: pal.bg,
            fontFamily: PlexF,
            colorScheme: ColorScheme.fromSeed(seedColor: Red, brightness: dark ? Brightness.dark : Brightness.light),
          ),
          home: PalScope(
            pal: pal,
            child: Directionality(
              textDirection: Lang.en ? TextDirection.ltr : TextDirection.rtl,
              child: Material(
                color: pal.bg,
                child: !widget.st.signedIn
                    ? AuthScreen(widget.st)
                    : (widget.st.locked ? LockScreen(widget.st) : Root(widget.st)),
              ),
            ),
          ),
        );
      },
    );
  }
}

class Root extends StatefulWidget {
  final Store st;
  const Root(this.st, {super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  String tab = 'day';
  bool menu = false;

  /// أيقونة كل تاب في الدرج (زي أيقونات الموقع، مش إيموجي).
  static IconData _tabIcon(String k) {
    switch (k) {
      case 'day':
        return Icons.fitness_center_rounded;
      case 'lib':
        return Icons.menu_book_rounded;
      case 'food':
        return Icons.restaurant_rounded;
      case 'log':
        return Icons.trending_up_rounded;
      case 'ai':
        return Icons.chat_bubble_rounded;
      case 'me':
        return Icons.person_rounded;
      default:
        return Icons.circle_outlined;
    }
  }

  static const List<List<String>> _tabs = [
    ['day', 'النهارده', '🏋️'],
    ['lib', 'التمارين', '📚'],
    ['food', 'الأكل', '🍽️'],
    ['log', 'السجل', '📈'],
    ['ai', 'المدرب', '💬'],
    ['me', 'بياناتي', '👤'],
  ];

  @override
  void initState() {
    super.initState();
    // فحص التحديث أول ما التطبيق يفتح (مرة كل ٦ ساعات على الأكثر).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) UpdateChecker.checkOnLaunch(context);
    });
    widget.st.openMenu = () => setState(() => menu = true);
    widget.st.maybeOnboard();
    final req = widget.st.tabReq;
    if (req != null) {
      tab = req;
      widget.st.tabReq = null;
    }
  }

  Color _tabColor(String k, Pal p) {
    switch (k) {
      case 'day':
        return Red;
      case 'food':
        return Grn;
      case 'ai':
        return Yel;
      case 'me':
        return Blue;
      default:
        return p.mute;
    }
  }

  Widget _body() {
    final st = widget.st;
    switch (tab) {
      case 'lib':
        return LibTab(st);
      case 'food':
        return FoodTab(st);
      case 'log':
        return LogTab(st);
      case 'ai':
        return CoachTab(st);
      case 'me':
        return MeTab(st);
      default:
        return TodayTab(st);
    }
  }

  Widget _drawer(BuildContext context, Pal p) {
    final st = widget.st;
    return Stack(children: [
      GestureDetector(onTap: () => setState(() => menu = false), child: Container(color: const Color(0x99000000))),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: _DrawerIn(
          child: Container(
          key: const Key('drawer'),
          width: MediaQuery.of(context).size.width * 0.8,
          constraints: const BoxConstraints(maxWidth: 330),
          color: p.bg,
          child: SafeArea(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                child: Row(children: [
                  const Logo(size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TC('رفيق الحديد', size: 20, w: FontWeight.w800),
                        T('${Lang.en ? 'Version' : 'الإصدار'} $kAppVersion ($kAppBuild)',
                            size: 11, c: p.mute),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => menu = false),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p.panel),
                      alignment: Alignment.center,
                      child: Icon(Icons.close_rounded, size: 20, color: p.ink),
                    ),
                  ),
                ]),
              ),
              Container(height: 1, color: p.line),
              Expanded(
                child: ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
                  for (final t in _tabs.where((t) => t[0] != 'ai'))
                    GestureDetector(
                      onTap: () => setState(() {
                        tab = t[0];
                        menu = false;
                      }),
                      child: Container(
                        color: tab == t[0] ? p.panel : Colors.transparent,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                        child: Row(children: [
                          Container(width: 5, height: 26, color: tab == t[0] ? _tabColor(t[0], p) : Colors.transparent),
                          const SizedBox(width: 12),
                          Icon(_tabIcon(t[0]),
                              size: 22,
                              color: tab == t[0] ? _tabColor(t[0], p) : p.mute),
                          const SizedBox(width: 10),
                          Expanded(child: T(t[1], size: 17, w: FontWeight.w700)),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Container(height: 1, color: p.line),
                  GestureDetector(
                    onTap: () {
                      setState(() => menu = false);
                      UpdateChecker.checkNow(context);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      child: Row(children: [
                        Container(width: 5, height: 26, color: Colors.transparent),
                        const SizedBox(width: 12),
                        Icon(Icons.refresh_rounded, size: 22, color: p.mute),
                        const SizedBox(width: 10),
                        Expanded(
                            child: T(Lang.en ? 'Check for update' : 'تحقق من التحديث',
                                size: 17, w: FontWeight.w700)),
                      ]),
                    ),
                  ),
                ]),
              ),
              if (st.signedIn)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: T('${st.saveState}', size: 12, c: p.mute),
                ),
            ]),
          ),
        ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final p = palOf(context);
    final req = st.tabReq;
    if (req != null) {
      tab = req;
      st.tabReq = null;
    }
    return Stack(children: [
      Column(children: [
        // شريط علوي ثابت: اسم التطبيق واسم المستخدم وزرار القايمة ما بيتحركوش مع السكرول.
        TopBand(st),
        Expanded(
          child: Stack(children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, anim) {
                final slide = Tween<Offset>(begin: const Offset(0.2, 0), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut));
                return FadeTransition(opacity: anim, child: SlideTransition(position: slide, child: child));
              },
              child: KeyedSubtree(key: ValueKey(tab), child: _body()),
            ),
            if (st.warnText.isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14, left: 16, right: 16),
                  decoration: BoxDecoration(color: Red, borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: TC(st.warnText, size: 15, w: FontWeight.w800, c: Colors.white),
                ),
              ),
            if (st.toast.isNotEmpty && st.signedIn)
              Align(
                alignment: Alignment.bottomCenter,
                child: GestureDetector(
                  onTap: () {
                    st.toast = '';
                    st.bump();
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 14, left: 16, right: 16),
                    decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: TC(st.toast, size: 15, w: FontWeight.w800, c: p.bg),
                  ),
                ),
              ),
            Align(alignment: Alignment.topCenter, child: SafeArea(child: Padding(padding: const EdgeInsets.only(top: 6), child: RestOverlay()))),
          ]),
        ),
        CoachDock(
          st: st,
          onCoach: () => setState(() => tab = 'ai'),
          onAddExercise: tab == 'day' ? () => AddExerciseSheet.open(context, st) : null,
        ),
        SizedBox(height: MediaQuery.of(context).padding.bottom),
      ]),
      // أول تحميل بعد الفتح: شاشة تحميل، ولو فشل أو عدّى الوقت شاشة خطأ وزرار
      // «جرّب تاني». مفيش محتوى حساب بيتعرض قبل ما السيرفر يأكّد الجلسة، ومفيش
      // وضع أوفلاين: التطبيق محتاج نت عشان يفتح الحساب.
      if (st.booting)
        Positioned.fill(
          child: Container(
            color: p.bg,
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: Yel)),
              const SizedBox(height: 16),
              T(Lang.en ? 'Loading your data…' : 'بنحمّل بياناتك…', size: 15, c: p.mute),
            ]),
          ),
        ),
      if (st.bootFailed)
        Positioned.fill(
          child: Container(
            color: p.bg,
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Logo(size: 76),
              const SizedBox(height: 18),
              T(Lang.en ? "Couldn't load your data" : 'مش قادرين نحمّل بياناتك',
                  size: 18, w: FontWeight.w800, align: TextAlign.center),
              const SizedBox(height: 8),
              T(
                  Lang.en
                      ? 'Check your connection and try again. The app needs a connection to open your account.'
                      : 'اتأكد من النت وجرّب تاني. التطبيق محتاج نت عشان يفتح حسابك.',
                  size: 13,
                  c: p.mute,
                  align: TextAlign.center),
              const SizedBox(height: 18),
              Btn(Lang.en ? 'Try again' : 'جرّب تاني', full: false, onClick: () => st.retryAccount()),
            ]),
          ),
        ),
      if (menu) Positioned.fill(child: _drawer(context, p)),
      if (st.onb >= 0) Positioned.fill(child: Onboarding(st)),
      if (st.tour >= 0)
        Positioned.fill(
          child: Stack(children: [
            const SizedBox.expand(),
            Tour(st, (t) => setState(() => tab = t)),
          ]),
        ),
      if (st.achCur != null) Positioned.fill(child: AchDialog(st, st.achCur!)),
    ]);
  }
}

/// بيدخل قايمة التنقل من ناحية بداية اللغة: يمين في العربي، شمال في الإنجليزي.
/// الناحية بتتحدد من اتجاه الصفحة نفسه (Directionality)، مش رقم ثابت في الكود.
class _DrawerIn extends StatelessWidget {
  final Widget child;
  const _DrawerIn({required this.child});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => FractionalTranslation(
        translation: Offset((rtl ? 1 : -1) * (1 - v), 0),
        child: c,
      ),
      child: child,
    );
  }
}
