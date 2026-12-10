import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

// ================= exercises =================
class Ex {
  final String ar, en, cue;
  final String t; // c = compound, i = isolation, k = timed
  final List<String> alts;
  const Ex(this.ar, this.en, this.t, this.cue, this.alts);
}

const Map<String, Ex> E = {
  'squat': Ex('سكوات بالبار', 'Back Squat', 'c', 'انزل لحد ما فخدك يوازي الأرض وضهرك مفرود.', ['Goblet Squat', 'Hack Squat']),
  'bench': Ex('بنش برس', 'Bench Press', 'c', 'لوحين الكتف مقفولين لورا، والبار ينزل على أسفل الصدر.', ['Dumbbell Press', 'Chest Press Machine']),
  'latpd': Ex('سحب أمامي', 'Lat Pulldown', 'c', 'اسحب لأعلى صدرك وفكّر إن كوعك هو اللي بينزل.', ['Assisted Pull-up', 'Single-arm Pulldown']),
  'rdl': Ex('رومانيان ديدلفت', 'Romanian Deadlift', 'c', 'ركبتك مثنية خفيف، وسطك يرجع لورا، والبار لازق في رجلك.', ['Dumbbell RDL', 'Back Extension']),
  'ohp': Ex('ضغط كتف دمبل', 'Seated DB Shoulder Press', 'c', 'ما تقفلش كوعك فوق وضهرك لازق في الكرسي.', ['Machine Shoulder Press', 'Barbell OHP']),
  'plank': Ex('بلانك', 'Plank', 'k', 'جسمك خط واحد، شد بطنك ومقعدتك.', ['Dead Bug', 'Cable Crunch']),
  'legpress': Ex('ليج برس', 'Leg Press', 'c', 'رجلك في نص المنصة، وما ترفعش وسطك.', ['Hack Squat', 'Goblet Squat']),
  'incdb': Ex('صدر عالي دمبل', 'Incline DB Press', 'c', 'البنش على 30 درجة والدمبل ينزل جنب صدرك.', ['Incline Barbell', 'Incline Machine']),
  'cablerow': Ex('سحب أرضي', 'Seated Cable Row', 'c', 'صدرك لقدام واسحب لبطنك.', ['One-arm DB Row', 'Machine Row']),
  'row': Ex('تجديف بالبار', 'Barbell Row', 'c', 'انحني حوالي 45 درجة واسحب لبطنك.', ['T-Bar Row', 'Chest-supported Row']),
  'hipthrust': Ex('هيب ثرست', 'Hip Thrust', 'c', 'اقفل مقعدتك فوق وما تقوّسش ضهرك.', ['Glute Bridge', 'Cable Pull-through']),
  'lunge': Ex('طعن بالمشي', 'Walking Lunges', 'c', 'الركبة اللي ورا تقرّب من الأرض.', ['Bulgarian Split Squat', 'Step-ups']),
  'lat': Ex('رفرفة جانبي', 'Lateral Raise', 'i', 'وزن خفيف، ارفع لمستوى كتفك بس.', ['Cable Lateral Raise', 'Machine Lateral']),
  'facepull': Ex('فيس بول', 'Face Pull', 'i', 'اسحب الحبل لمستوى عينك.', ['Rear Delt Fly', 'Reverse Pec Deck']),
  'curl': Ex('باي بار', 'Barbell Curl', 'i', 'كوعك ثابت جنبك وما تهزّش جسمك.', ['Dumbbell Curl', 'Cable Curl']),
  'hammer': Ex('هامر كيرل', 'Hammer Curl', 'i', 'كف إيدك ناحية جسمك طول الحركة.', ['Rope Cable Curl', 'Cross-body Curl']),
  'pushdown': Ex('تراي حبل', 'Triceps Pushdown', 'i', 'كوعك ثابت جنبك وافرد دراعك للآخر.', ['Straight-bar Pushdown', 'Bench Dips']),
  'ohtri': Ex('تراي خلف الراس', 'Overhead Triceps Extension', 'i', 'كوعك يفضل ناحية السقف.', ['Skull Crushers', 'Cable Overhead']),
  'legcurl': Ex('ليج كيرل (خلفي)', 'Leg Curl', 'i', 'انزل ببطء وما ترميش الوزن.', ['Swiss Ball Curl', 'Nordic Curl']),
  'calf': Ex('سمانة واقف', 'Standing Calf Raise', 'i', 'اطلع على أطراف صوابعك واقف ثانية.', ['Seated Calf Raise', 'Leg Press Calf']),
  'pullup': Ex('عقلة', 'Pull-up', 'c', 'امسك البار بقبضة أعرض من كتفك واسحب لحد ما ذقنك تعدّي البار.',
      ['Band-assisted Pull-up', 'Inverted Row']),
  'pushup': Ex('ضغط', 'Push-up', 'c', 'جسمك خط واحد، صدرك ينزل قريب من الأرض وكوعك حوالي 45 درجة.',
      ['Knee Push-up', 'Incline Push-up']),
};

class Day {
  final String name;
  final List<String> ex;
  const Day(this.name, this.ex);
}

Day _d(String n, List<String> k) => Day(n, k);

final List<Day> pplDays = [
  _d('صدر · كتف · تراي', ['bench', 'incdb', 'ohp', 'lat', 'pushdown', 'ohtri']),
  _d('ضهر · باي', ['latpd', 'row', 'cablerow', 'facepull', 'curl', 'hammer']),
  _d('رجل · بطن', ['squat', 'rdl', 'legpress', 'legcurl', 'calf', 'plank']),
];
final List<Day> fullDays = [
  _d('جسم كامل A', ['squat', 'bench', 'row', 'lat', 'curl', 'plank']),
  _d('جسم كامل B', ['rdl', 'ohp', 'latpd', 'legpress', 'pushdown']),
  _d('جسم كامل C', ['hipthrust', 'incdb', 'cablerow', 'lunge', 'hammer', 'facepull']),
];
final List<Day> d6 = [
  _d('صدر · كتف · تراي A', ['bench', 'incdb', 'ohp', 'lat', 'pushdown', 'ohtri']),
  _d('ضهر · باي A', ['latpd', 'row', 'cablerow', 'facepull', 'curl', 'hammer']),
  _d('رجل · بطن A', ['squat', 'rdl', 'legpress', 'legcurl', 'calf', 'plank']),
  _d('صدر · كتف · تراي B', ['ohp', 'incdb', 'bench', 'lat', 'ohtri', 'pushdown']),
  _d('ضهر · باي B', ['row', 'latpd', 'facepull', 'cablerow', 'hammer', 'curl']),
  _d('رجل · بطن B', ['legpress', 'hipthrust', 'lunge', 'legcurl', 'calf', 'plank']),
];

final Map<String, List<Day>> PLANS = {
  'd1': [_d('جسم كامل', ['squat', 'bench', 'row', 'ohp', 'rdl', 'curl', 'plank'])],
  'd2': [
    _d('جسم كامل A', ['squat', 'bench', 'row', 'lat', 'curl', 'plank']),
    _d('جسم كامل B', ['rdl', 'ohp', 'latpd', 'legpress', 'pushdown', 'calf']),
  ],
  'd4': [
    _d('علوي A', ['bench', 'row', 'ohp', 'latpd', 'curl', 'pushdown']),
    _d('سفلي A', ['squat', 'rdl', 'legcurl', 'calf', 'plank']),
    _d('علوي B', ['incdb', 'cablerow', 'lat', 'facepull', 'hammer', 'ohtri']),
    _d('سفلي B', ['legpress', 'hipthrust', 'lunge', 'calf', 'plank']),
  ],
  'd5': [
    _d('صدر · كتف · تراي', ['bench', 'incdb', 'ohp', 'lat', 'pushdown']),
    _d('ضهر · باي', ['latpd', 'row', 'cablerow', 'facepull', 'curl']),
    _d('رجل · بطن', ['squat', 'rdl', 'legcurl', 'calf', 'plank']),
    _d('علوي', ['incdb', 'cablerow', 'lat', 'hammer', 'ohtri']),
    _d('سفلي', ['legpress', 'hipthrust', 'lunge', 'calf']),
  ],
  'd6': d6,
  'd7': [...d6, _d('استشفاء + كارديو', ['plank', 'facepull', 'calf'])],
  'ppl': pplDays,
  'loss': [
    _d('دايرة تخسيس A', ['legpress', 'incdb', 'latpd', 'lunge', 'lat', 'plank']),
    _d('دايرة تخسيس B', ['squat', 'cablerow', 'ohp', 'hipthrust', 'pushdown', 'plank']),
    _d('دايرة تخسيس C', ['rdl', 'bench', 'row', 'calf', 'curl', 'plank']),
  ],
  'full': fullDays,
};

const List<List<String>> PLAN_LABELS = [
  ['d1', 'يوم واحد: جسم كامل'],
  ['d2', 'يومين: جسم كامل A/B'],
  ['ppl', '3 أيام: صدر/ضهر/رجل'],
  ['full', '3 أيام: جسم كامل'],
  ['loss', '3 أيام: تخسيس'],
  ['d4', '4 أيام: علوي/سفلي'],
  ['d5', '5 أيام'],
  ['d6', '6 أيام'],
  ['d7', '7 أيام'],
];

const List<List<String>> PLAN_LABELS_FULL = [
  ['d1', 'يوم واحد: جسم كامل'],
  ['d2', 'يومين: جسم كامل A/B'],
  ['ppl', '3 أيام: صدر/ضهر/رجل'],
  ['full', '3 أيام: جسم كامل'],
  ['d4', '4 أيام: علوي/سفلي'],
  ['d5', '5 أيام: صدر/ضهر/رجل + علوي/سفلي'],
  ['d6', '6 أيام: صدر/ضهر/رجل مرتين'],
  ['loss', '3 أيام: دواير تخسيس (جسم كامل)'],
  ['d7', '7 أيام: 6 حديد + يوم استشفاء'],
];

const List<List<String>> GOALS = [
  ['recomp', 'أخس وأبني عضل مع بعض'],
  ['cut', 'تنشيف أسرع'],
  ['loss', 'خسارة وزن (برنامج تخسيس)'],
  ['bulk', 'تضخيم'],
];

const List<List<String>> ACTS = [
  ['1.375', 'مكتب + 3 أيام جيم'],
  ['1.55', 'حركة متوسطة + 3 أيام جيم'],
  ['1.725', 'شغل فيه حركة كتير'],
];

const List<List<String>> JOBS = [
  ['office', 'مكتب'],
  ['mid', 'حركة متوسطة'],
  ['act', 'شغل فيه حركة كتير'],
];

double actBase(String job) => job == 'office' ? 1.30 : (job == 'mid' ? 1.475 : 1.65);
double actOf(String job, int gym) => ((actBase(job) + 0.025 * gym) * 1000).round() / 1000;
String gymDaysLabel(int n) => n == 0 ? 'من غير جيم' : (n == 1 ? 'يوم جيم واحد' : (n == 2 ? 'يومين جيم' : '$n أيام جيم'));
String jobWithGym(String label, int gym) => gym <= 0 ? '$label من غير جيم' : '$label + ${gymDaysLabel(gym)}';
String actLabel(String job, int gym) => jobWithGym(JOBS.firstWhere((j) => j[0] == job, orElse: () => ['office', 'مكتب'])[1], gym);

/// Reads the old act value and derives job + gym (backwards compatible).
void ensureJobGym(Map<String, dynamic> p) {
  if (p.containsKey('job') && p.containsKey('gym')) return;
  var a = dbl(p['act']);
  if (a <= 0) a = 1.375;
  var best = 'office';
  var bd = 9.0;
  for (final j in JOBS) {
    final d = (actBase(j[0]) + 0.075 - a).abs();
    if (d < bd) {
      bd = d;
      best = j[0];
    }
  }
  final g = ((a - actBase(best)) / 0.025).round().clamp(0, 6);
  p['job'] = best;
  p['gym'] = g;
}

const Map<String, int> DAYS_N = {'d1': 1, 'd2': 2, 'full': 3, 'ppl': 3, 'loss': 3, 'd4': 4, 'd5': 5, 'd6': 6, 'd7': 7};

List<int> range(String goal, String t) {
  if (t == 'c') return goal == 'loss' ? [10, 15] : [6, 10];
  if (t == 'i') return goal == 'loss' ? [12, 20] : [10, 15];
  return [30, 60];
}

double dbl(dynamic s) {
  if (s == null) return 0;
  if (s is num) return s.toDouble();
  return double.tryParse(s.toString().trim()) ?? 0;
}

class Macros {
  final double tdee, t, p, f, c;
  /// true when the numbers are built on an InBody report (Katch-McArdle).
  final bool ib;
  const Macros(this.tdee, this.t, this.p, this.f, this.c, {this.ib = false});
}

/// The InBody report to calculate from, or null when there is none (or the
/// user switched back to the standard calculation).
Map<String, dynamic>? ibNow(Map<String, dynamic> P) {
  if (P['ibOff'] == true) return null;
  final r = P['ib'];
  if (r is! Map) return null;
  final o = r.cast<String, dynamic>();
  return dbl(o['lbm']) > 0 ? o : null;
}

Macros calc(Map<String, dynamic> P) {
  final w = dbl(P['w']), h = dbl(P['h']), age = dbl(P['age']);
  final male = (P['sex'] ?? 'm') == 'm';
  final ib = ibNow(P);
  final goal = P['goal'] ?? 'recomp';
  final bmrIb = ib == null ? 0.0 : dbl(ib['bmr']);
  final bmr = ib != null
      ? (bmrIb > 700 && bmrIb < 4000 ? bmrIb : 370 + 21.6 * dbl(ib['lbm']))
      : 10 * w + 6.25 * h - 5 * age + (male ? 5 : -161);
  final tdee = bmr * dbl(P['act'] ?? '1.375');
  final f0 = goal == 'cut' ? 0.78 : (goal == 'loss' ? 0.75 : (goal == 'bulk' ? 1.1 : 0.85));
  final t = (male ? 1500.0 : 1200.0) > tdee * f0 ? (male ? 1500.0 : 1200.0) : tdee * f0;
  final lbm = ib == null ? 0.0 : dbl(ib['lbm']);
  final p = ib != null ? lbm * (goal == 'bulk' ? 2.0 : ((goal == 'cut' || goal == 'loss') ? 2.6 : 2.4)) : w * (goal == 'bulk' ? 1.8 : 2.2);
  final fIb = lbm * 0.9;
  final f = ib != null ? (fIb > t * 0.25 / 9 ? fIb : t * 0.25 / 9) : w * 0.8;
  final c = (t - p * 4 - f * 9) / 4;
  return Macros(tdee, t, p, f, c < 0 ? 0 : c, ib: ib != null);
}

String fmt(double x) => x.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
String n1(double x) {
  final r = (x * 10).round() / 10.0;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toString();
}

// ================= meals =================
class Item {
  final String n;
  final double k, p;
  const Item(this.n, this.k, this.p);
}
Item _i(String n, int k, int p) => Item(n, k.toDouble(), p.toDouble());

class Meal {
  final String n, o;
  final List<Item> items;
  const Meal(this.n, this.o, this.items);
  double get k => items.fold(0.0, (a, b) => a + b.k);
  double get p => items.fold(0.0, (a, b) => a + b.p);
}

class Bf {
  final String n;
  final List<Item> it;
  final double bread;
  const Bf(this.n, this.it, this.bread);
}

class Lu {
  final String n;
  final Item pr;
  final String cbName, cbUnit;
  final double cbK, cbP;
  const Lu(this.n, this.pr, this.cbName, this.cbUnit, this.cbK, this.cbP);
}

class Sn {
  final String n;
  final List<Item> it;
  const Sn(this.n, this.it);
}

final List<List<dynamic>> FQ = [
  ['3 بيضات مسلوقة', 215, 19],
  ['طبق فول (200 جم) بزيت قليل', 250, 15],
  ['رغيف عيش بلدي', 250, 9],
  ['صدور فراخ مشوية 150 جم', 250, 46],
  ['كوباية رز مطبوخ', 205, 4],
  ['كوباية مكرونة مطبوخة', 220, 8],
  ['علبة تونة مصفّاة', 130, 28],
  ['لحمة مشوية قليلة الدهن 150 جم', 300, 40],
  ['سمكة بلطي مشوية', 220, 40],
  ['جبنة قريش 100 جم', 100, 13],
  ['زبادي عادي', 110, 6],
  ['زبادي يوناني', 130, 17],
  ['كوباية لبن', 150, 8],
  ['شوفان 50 جم', 190, 7],
  ['موزة', 105, 1],
  ['تفاحة', 95, 0],
  ['سكوب واي بروتين', 120, 24],
  ['طبق سلطة خضرا', 50, 2],
  ['طبق كشري وسط', 650, 18],
  ['3 أقراص طعمية', 250, 8],
  ['بطاطس مسلوقة متوسطة', 160, 4],
  ['حفنة مكسرات 30 جم', 180, 6],
];

final List<Bf> BF = [
  Bf('بيض وفول', [_i('3 بيضات (2 كاملين + 1 بياض زيادة)', 190, 19), _i('نص طبق فول بزيت قليل', 125, 8), _i('خيار وطماطم', 30, 1)], 1.0),
  Bf('شوفان باللبن', [_i('شوفان 50 جم بكوباية لبن خالي الدسم', 280, 16), _i('موزة', 105, 1), _i('2 بياض بيض مسلوق', 35, 7)], 0.0),
  Bf('جبنة قريش وبيض', [_i('150 جم جبنة قريش', 150, 20), _i('2 بيضة مسلوقة', 145, 13), _i('خيار وطماطم', 30, 1)], 1.0),
  Bf('سندوتشات فول وبيض', [_i('ربع طبق فول بزيت قليل', 65, 4), _i('2 بيضة أومليت', 180, 13), _i('جرجير وطماطم', 20, 1)], 1.0),
];

final List<Lu> LU = [
  Lu('فراخ ورز', _i('صدور فراخ مشوية', 165, 31), 'رز مطبوخ', 'كوباية', 205.0, 4.0),
  Lu('لحمة ومكرونة', _i('لحمة مشوية قليلة الدهن', 200, 27), 'مكرونة مطبوخة', 'كوباية', 220.0, 8.0),
  Lu('سمك وبطاطس', _i('سمك بلطي مشوي', 130, 26), 'بطاطس مسلوقة', 'حباية متوسطة', 160.0, 4.0),
  Lu('كفتة فراخ ورز', _i('كفتة فراخ مشوية', 170, 25), 'رز مطبوخ', 'كوباية', 205.0, 4.0),
];

final List<Sn> SN = [
  Sn('زبادي وموز', [_i('زبادي يوناني', 130, 17), _i('موزة', 105, 1)]),
  Sn('بروتين شيك', [_i('سكوب واي بروتين بالمية', 120, 24), _i('تفاحة', 95, 0)]),
  Sn('قريش ومكسرات', [_i('100 جم جبنة قريش', 100, 13), _i('حفنة مكسرات 30 جم', 180, 6)]),
  Sn('لبن وتمر', [_i('كوباية لبن خالي الدسم', 90, 9), _i('3 تمرات', 70, 1), _i('2 بيضة مسلوقة', 145, 13)]),
];

final List<Bf> DN = [
  Bf('تونة وسلطة', [_i('علبة تونة مصفّاة', 130, 28), _i('طبق سلطة', 50, 2)], 0.5),
  Bf('أومليت خضار', [_i('3 بيضات أومليت بالخضار', 230, 19), _i('طبق سلطة', 50, 2)], 0.5),
  Bf('زبادي وشوفان', [_i('زبادي يوناني', 130, 17), _i('شوفان 30 جم', 115, 4), _i('معلقة عسل', 60, 0)], 0.0),
  Bf('فراخ وخضار', [_i('150 جم فراخ مشوية', 250, 46), _i('خضار سوتيه', 80, 3)], 0.0),
];

String _bw(double b) => b == 0.5 ? 'نص رغيف بلدي' : (b == 1.0 ? 'رغيف بلدي' : (b == 1.5 ? 'رغيف ونص بلدي' : '${n1(b)} رغيف بلدي'));
String _qty(double c, String u) => c == 0.5 ? 'نص $u' : (c == 1.0 ? u : (c == 1.5 ? '$u ونص' : '${n1(c)} $u'));

List<Meal> buildPlan(Map<String, dynamic> P) {
  final k = calc(P);
  final T = k.t, Pt = k.p;
  final pk = (P['meals'] is List) ? P['meals'] as List : [0, 0, 0, 0];
  int pick(int i) => (((i < pk.length ? (pk[i] as num).toInt() : 0) % 4) + 4) % 4;
  final bf = BF[pick(0)], lu = LU[pick(1)], sn = SN[pick(2)], dn = DN[pick(3)];
  final m0 = List<Item>.from(bf.it);
  final m1 = <Item>[_i('سلطة خضرا', 50, 2)];
  final m2 = List<Item>.from(sn.it);
  final m3 = List<Item>.from(dn.it);
  var fk = 0.0, fp = 0.0;
  for (final l in [m0, m1, m2, m3]) {
    for (final x in l) {
      fk += x.k;
      fp += x.p;
    }
  }
  final dnB = dn.bread * 250, dnBp = dn.bread * 9;
  fk += dnB;
  fp += dnBp;
  var bread = bf.bread > 0 ? 1.0 : 0.0;
  var carb = 1.0;
  final g = (300.0 < (100.0 > (((Pt - fp - bread * 9 - carb * lu.cbP) / (lu.pr.p / 100)) / 10).round() * 10.0 ? 100.0 : (((Pt - fp - bread * 9 - carb * lu.cbP) / (lu.pr.p / 100)) / 10).round() * 10.0) ? 300.0 : (100.0 > (((Pt - fp - bread * 9 - carb * lu.cbP) / (lu.pr.p / 100)) / 10).round() * 10.0 ? 100.0 : (((Pt - fp - bread * 9 - carb * lu.cbP) / (lu.pr.p / 100)) / 10).round() * 10.0));
  final pk2 = g * lu.pr.k / 100, pp = g * lu.pr.p / 100;
  fk += pk2;
  fp += pp;
  var left = T - fk - bread * 250 - carb * lu.cbK;
  final hc = lu.cbK / 2;
  while (left > hc + 30 && carb < 3) {
    carb += 0.5;
    left -= hc;
  }
  while (bf.bread > 0 && left > 155 && bread < 2.5) {
    bread += 0.5;
    left -= 125;
  }
  while (left < -120 && carb > 0.5) {
    carb -= 0.5;
    left += hc;
  }
  while (bf.bread > 0 && left < -120 && bread > 0.5) {
    bread -= 0.5;
    left += 125;
  }
  if (bread > 0) m0.add(Item(_bw(bread), bread * 250, bread * 9));
  m1.insert(0, Item('${lu.pr.n} ${fmt(g)} جم', pk2.roundToDouble(), pp.roundToDouble()));
  m1.add(Item('${_qty(carb, lu.cbUnit)} ${lu.cbName}', (carb * lu.cbK).roundToDouble(), (carb * lu.cbP).roundToDouble()));
  if (dn.bread > 0) m3.add(Item(_bw(dn.bread), dnB, dnBp));
  return [
    Meal('الفطار', bf.n, m0),
    Meal('الغدا', lu.n, m1),
    Meal('سناك (قبل أو بعد الجيم)', sn.n, m2),
    Meal('العشا', dn.n, m3),
  ];
}

String todayKey([int offsetDays = 0]) {
  final c = DateTime.now().add(Duration(days: offsetDays));
  return '${c.year.toString().padLeft(4, '0')}-${c.month.toString().padLeft(2, '0')}-${c.day.toString().padLeft(2, '0')}';
}

// ================= i18n =================
class Lang {
  static bool en = false;
  /// لما تكون المستخدمة أنثى، النصوص اللي بتكلّمها بتتحوّل للصيغة المؤنثة من fem.json.
  static bool fem = false;
  static Map<String, String> exact = {};
  static List<List<dynamic>> pats = []; // [RegExp, template]
  static Map<String, String> fExact = {};
  static List<List<dynamic>> fPats = []; // [RegExp, template]

  static List<List<dynamic>> _compile(List p) {
    final l = <List<dynamic>>[];
    final ph = RegExp(r'^\{#?(\d+)\}');
    for (final a in p) {
      final raw = a[0] as String;
      final sb = StringBuffer('^');
      var i = 0;
      while (i < raw.length) {
        if (raw[i] == '{') {
          final m = ph.firstMatch(raw.substring(i));
          if (m != null) {
            sb.write(raw[i + 1] == '#' ? r'([0-9٠-٩٫٬.,]+)' : r'(.+?)');
            i += m.group(0)!.length;
            continue;
          }
        }
        sb.write(RegExp.escape(raw[i]));
        i++;
      }
      sb.write(r'$');
      l.add([RegExp(sb.toString()), a[1] as String]);
    }
    return l;
  }

  static Future<void> load() async {
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/en.json')) as Map<String, dynamic>;
      exact = (j['exact'] as Map).cast<String, String>();
      pats = _compile(j['pat'] as List);
    } catch (_) {}
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/fem.json')) as Map<String, dynamic>;
      fExact = (j['exact'] as Map).cast<String, String>();
      fPats = _compile(j['pat'] as List);
    } catch (_) {}
  }
}

final RegExp _arRe = RegExp('[\u0600-\u06FF]');
String _dg(String s) {
  final sb = StringBuffer();
  for (final r in s.runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      sb.writeCharCode(0x30 + (r - 0x0660));
    } else if (r == 0x066B) {
      sb.write('.');
    } else if (r == 0x066C) {
      sb.write(',');
    } else if (r == 0x066A) {
      sb.write('%');
    } else {
      sb.writeCharCode(r);
    }
  }
  return sb.toString();
}

/// الصيغة المؤنثة لأي جملة بتكلّم المستخدمة. بتتطبّق على العربية بس؛ الإنجليزي محايد أصلاً.
String femOf(String s) {
  if (s.isEmpty || !_arRe.hasMatch(s)) return s;
  final ex = Lang.fExact[s];
  if (ex != null) return ex;
  final t = s.trim();
  if (t != s) return s.replaceAll(t, femOf(t));
  if (s.endsWith(' ✓')) return '${femOf(s.substring(0, s.length - 2))} ✓';
  if (s.startsWith('•')) {
    final m = RegExp(r'^(•\s*)(.*)$').firstMatch(s);
    if (m != null) return '${m.group(1)}${femOf(m.group(2)!)}';
  }
  for (final p in Lang.fPats) {
    final m = (p[0] as RegExp).firstMatch(s);
    if (m == null) continue;
    var o = p[1] as String;
    for (var i = 0; i < m.groupCount; i++) {
      o = o.replaceAll('{$i}', m.group(i + 1) ?? '');
    }
    return o;
  }
  if (s.contains(' · ')) return s.split(' · ').map(femOf).join(' · ');
  return s;
}

String tr(String s) {
  if (s.isEmpty) return s;
  if (!Lang.en) return Lang.fem ? femOf(s) : s;
  if (!_arRe.hasMatch(s)) return _dg(s);
  final ex = Lang.exact[s];
  if (ex != null) return ex;
  final t = s.trim();
  if (t != s) return s.replaceAll(t, tr(t));
  if (s.endsWith(' ✓')) return '${tr(s.substring(0, s.length - 2))} ✓';
  if (s.startsWith('•')) {
    final m = RegExp(r'^(•\s*)(.*)$').firstMatch(s);
    if (m != null) return '${m.group(1)}${tr(m.group(2)!)}';
  }
  for (final p in Lang.pats) {
    final m = (p[0] as RegExp).firstMatch(s);
    if (m == null) continue;
    var o = p[1] as String;
    for (var i = 0; i < m.groupCount; i++) {
      o = o.replaceAll('{$i}', tr(m.group(i + 1) ?? ''));
    }
    return o;
  }
  if (s.contains('·')) return s.split('·').map(tr).join('·');
  return _dg(s);
}
