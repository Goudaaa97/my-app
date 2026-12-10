import 'package:flutter/material.dart';

import 'data.dart';
import 'store.dart';
import 'theme.dart';

/// شيت «عايز تضيف تمرين؟»: بحث سريع وكل التمارين، ودوسة واحدة تضيفه لتمرينة النهارده.
class AddExerciseSheet extends StatefulWidget {
  final Store st;
  const AddExerciseSheet(this.st, {super.key});

  /// بيفتح الشيت. بيرجع true لو المستخدم ضاف تمرين.
  static Future<bool> open(BuildContext context, Store st) async {
    final r = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: palOf(context).bg,
      builder: (_) => AddExerciseSheet(st),
    );
    return r ?? false;
  }

  @override
  State<AddExerciseSheet> createState() => _AddExerciseSheetState();
}

class _AddExerciseSheetState extends State<AddExerciseSheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final st = widget.st;
    final p = palOf(context);
    final qq = q.trim().toLowerCase();
    final keys = E.keys.where((k) {
      if (qq.isEmpty) return true;
      final e = E[k]!;
      final hay = '${e.ar} ${e.en} ${e.alts.join(' ')}'.toLowerCase();
      return qq.split(RegExp(r'\s+')).every(hay.contains);
    }).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TC(Lang.en ? 'Add an exercise' : 'ضيف تمرين', size: 22, w: FontWeight.w800),
              T(
                Lang.en
                    ? 'It goes straight into today\'s workout with 3 sets, weights suggested for you.'
                    : 'هينزل على تمرينة النهارده بـ ٣ مجموعات، والأوزان مقترحة على مقاسك.',
                size: 13,
                c: p.mute,
              ),
              const SizedBox(height: 10),
              Field(q, onChange: (v) => setState(() => q = v), placeholder: Lang.en ? 'Search exercises' : 'دوّر على تمرين…'),
            ]),
          ),
          Container(height: 1, color: p.line),
          Expanded(
            child: keys.isEmpty
                ? Center(child: T(Lang.en ? 'Nothing matches.' : 'مفيش تمرين بالاسم ده.', size: 14, c: p.mute))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: keys.length,
                    itemBuilder: (_, i) {
                      final k = keys[i];
                      final e = E[k]!;
                      final has = st.inToday(k, 0);
                      return GestureDetector(
                        key: Key('addEx-$k'),
                        behavior: HitTestBehavior.opaque,
                        onTap: has
                            ? null
                            : () {
                                final ok = st.addToToday(k, 0);
                                if (ok) {
                                  st.say(Lang.en ? 'Added ${e.en} to today' : 'ضفناه لتمرينة النهارده: ${e.ar}');
                                }
                                Navigator.pop(context, ok);
                              },
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(color: p.panel, borderRadius: BorderRadius.circular(12)),
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                T(e.ar, size: 16, w: FontWeight.w800),
                                T(e.en, size: 12, c: p.mute),
                              ]),
                            ),
                            T(
                              has ? (Lang.en ? '✓ in today' : '✓ في تمرينة النهارده') : (Lang.en ? '+ Add' : '+ ضيف'),
                              size: 13,
                              w: FontWeight.w800,
                              c: has ? p.mute : Yel,
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
