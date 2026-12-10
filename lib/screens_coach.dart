import 'package:flutter/material.dart';

import 'coach_dock.dart';
import 'store.dart';
import 'theme.dart';
import 'screens_today.dart' show PAD;

class CoachTab extends StatefulWidget {
  final Store st;
  const CoachTab(this.st, {super.key});
  @override
  State<CoachTab> createState() => _CoachTabState();
}

class _CoachTabState extends State<CoachTab> {
  String q = '';
  final _scroll = ScrollController();

  static const List<String> quick = [
    'أتمرّن إيه النهارده وأشيل قد إيه؟',
    'راجع آخر جلسة وقولي أزوّد ولا أخفّف',
    'عندي 40 دقيقة بس النهارده',
    'كتفي واجعني، أغيّر إيه؟',
    'وزني مش بينزل، أعمل إيه؟',
  ];

  void _send(String text) {
    if (text.trim().isEmpty || widget.st.coachBusy) return;
    setState(() => q = '');
    widget.st.ask(text);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final p = palOf(context);
    return Column(children: [
      Expanded(
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
                Padding(
              padding: const EdgeInsets.only(left: PAD, right: PAD, top: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  ClipOval(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p.panel, border: Border.all(color: Yel, width: 2)),
                      child: Image.asset(CoachDock.avatarFor(st), fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TC(CoachDock.nameFor(st), size: 26, w: FontWeight.w800),
                      T('بيشوف سجلّك وجلسة النهارده، ويقدر يعدّل الأوزان في الجدول بنفسه. اسأله عن تمرينك، أكلك، أو أي وجع.',
                          size: 15, c: p.mute),
                    ]),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: quick.map((t) => ChipBtn(t, onClick: () => _send(t))).toList(),
                  ),
                ),
              ]),
            ),
            ...List.generate(st.chat.length, (i) {
              final m = st.chat[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: PAD, vertical: 5),
                child: Row(
                  mainAxisAlignment: m.me ? MainAxisAlignment.start : MainAxisAlignment.end,
                  children: [
                    if (m.me)
                      Container(
                        constraints: const BoxConstraints(maxWidth: 320),
                        decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: T(m.text, size: 16, c: p.bg),
                      )
                    else
                      Container(
                        constraints: const BoxConstraints(maxWidth: 320),
                        decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(14)),
                        child: IntrinsicHeight(
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: T(m.text, size: 16),
                              ),
                            ),
                            Container(width: 4, color: Yel),
                          ]),
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
      Container(
        color: p.bg,
        padding: const EdgeInsets.symmetric(horizontal: PAD, vertical: 8),
        child: Row(children: [
          Expanded(
            child: Field(q, onChange: (v) => setState(() => q = v), placeholder: 'اكتب سؤالك… مثلًا: كتفي واجعني أعمل إيه؟', onDone: () => _send(q)),
          ),
          const SizedBox(width: 8),
          Btn('ابعت', full: false, enabled: !st.coachBusy && q.trim().isNotEmpty, onClick: () => _send(q)),
        ]),
      ),
    ]);
  }
}
