import 'package:flutter/material.dart';

import 'data.dart';
import 'store.dart';
import 'theme.dart';

/// اللي تحت في كل الصفحات: زرار «عايز تضيف تمرين؟» وصورة الكوتش رفيق مع سطر
/// المساعدة. الاتنين جزء من تخطيط الصفحة (مش فوق المحتوى)، فمش بيغطّوا أي حاجة،
/// وبعد كل مجموعة ناجحة الكوتش بيشجّع في نفس الشريط.
class CoachDock extends StatelessWidget {
  final Store st;
  final VoidCallback onCoach;

  /// بيبان زرار «عايز تضيف تمرين؟» بس في صفحات التمرين (تمرينة النهارده).
  final VoidCallback? onAddExercise;

  const CoachDock({
    super.key,
    required this.st,
    required this.onCoach,
    this.onAddExercise,
  });

  static const String hintAr = 'لو احتجت أي مساعدة ادخل كلم الكوتش رفيق';
  static const String hintEn = 'Need a hand? Talk to Coach Rafiq';
  static const String addAr = 'عايز تضيف تمرين؟';
  static const String addEn = 'Add an exercise?';

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (onAddExercise != null) _addPill(context),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: _coachBar(context),
      ),
    ]);
  }

  Widget _addPill(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: GestureDetector(
        key: const Key('addExPill'),
        onTap: onAddExercise,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: Yel,
            borderRadius: BorderRadius.circular(50),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.add_rounded, size: 18, color: Color(0xFF141518)),
            const SizedBox(width: 6),
            TC(Lang.en ? addEn : addAr, size: 14, w: FontWeight.w800, c: const Color(0xFF141518)),
          ]),
        ),
      ),
    );
  }

  Widget _coachBar(BuildContext context) {
    final p = palOf(context);
    final msg = st.cheerText;
    final on = msg.isNotEmpty;
    final big = st.cheerBig;
    final dark = big && on;
    return GestureDetector(
      key: const Key('coachDock'),
      onTap: onCoach,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: dark ? Yel : p.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? Yel : p.line, width: on ? 1.6 : 1),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(children: [
          AnimatedScale(
            duration: const Duration(milliseconds: 160),
            scale: on ? 1.1 : 1,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Rack,
                border: Border.all(color: Yel, width: 2),
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/coach/rafiq.png',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(child: Logo(size: 20)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              child: T(
                msg.isEmpty ? (Lang.en ? hintEn : hintAr) : msg,
                key: ValueKey<String>(msg),
                size: on ? 14.5 : 12.5,
                w: on ? FontWeight.w800 : FontWeight.w500,
                c: dark ? const Color(0xFF141518) : (on ? p.ink : p.mute),
                maxLines: 2,
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chat_bubble_rounded, size: 17, color: Yel),
        ]),
      ),
    );
  }
}
