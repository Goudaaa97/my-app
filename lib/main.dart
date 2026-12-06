import 'dart:async';

import 'package:flutter/material.dart';

import 'data.dart';
import 'extras.dart';
import 'screens_auth.dart';
import 'screens_coach.dart';
import 'screens_food.dart';
import 'screens_me.dart';
import 'screens_today.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await X.sp; // extras prefs (reminder/rest/cheer/fingerprint) must be readable first
  final st = Store();
  await st.init();
  await st.loadSite();
  wireEffects(st);
  await Reminder.init();
  await Reminder.schedule();
  runApp(RafiqApp(st));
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

  static const List<List<String>> _tabs = [
    ['day', 'النهارده', '🏋️'],
    ['food', 'الأكل', '🍽️'],
    ['log', 'السجل', '📈'],
    ['ai', 'المدرب', '💬'],
    ['me', 'بياناتي', '👤'],
  ];

  @override
  void initState() {
    super.initState();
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
            if (st.cheerText.isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  builder: (_, v, child) => Opacity(
                    opacity: v.clamp(0.0, 1.0),
                    child: Transform.scale(scale: 0.85 + 0.15 * v, child: child),
                  ),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(color: st.cheerBig ? Yel : p.ink, borderRadius: BorderRadius.circular(50)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    child: TC(st.cheerText, size: st.cheerBig ? 18 : 15, w: FontWeight.w800, c: st.cheerBig ? const Color(0xFF141518) : p.bg),
                  ),
                ),
              ),
          ]),
        ),
        Container(height: 1, color: p.line),
        Container(
          height: 62,
          color: p.bg,
          child: Row(children: _tabs.map((t) {
            final on = tab == t[0];
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => tab = t[0]),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 30, height: 3, color: on ? _tabColor(t[0], p) : Colors.transparent),
                  T(t[2], size: 20, c: on ? p.ink : p.mute),
                  TC(t[1], size: 12, w: FontWeight.w800, c: on ? p.ink : p.mute),
                ]),
              ),
            );
          }).toList()),
        ),
        SizedBox(height: MediaQuery.of(context).padding.bottom),
      ]),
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
