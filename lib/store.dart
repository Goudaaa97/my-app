import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'push.dart';
import 'data.dart';
import 'health_summary.dart';

class Sug {
  final String w;
  final int r;
  final String m;
  const Sug(this.w, this.r, this.m);
}

class ChatMsg {
  final bool me;
  String text;
  ChatMsg(this.me, this.text);
}

Map<String, dynamic> _deep(Map<String, dynamic> m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;
double num_(dynamic v) => dbl(v);


/// بيشيل مجموعة واحدة من قايمة المجموعات ويرجّع قايمة جديدة.
/// بيسيب مجموعة واحدة على الأقل، وأي رقم برّه المدى مش بيعمل حاجة.
List<Map<String, dynamic>> dropSetAt(List<Map<String, dynamic>> sets, int i) {
  if (sets.length <= 1 || i < 0 || i >= sets.length) return List.of(sets);
  return List.of(sets)..removeAt(i);
}

class Store extends ChangeNotifier {
  late SharedPreferences sp;

  bool locked = false;
  String warnText = '';
  Timer? _warnTimer;
  void warn(String t) {
    warnText = t;
    notifyListeners();
    _warnTimer?.cancel();
    _warnTimer = Timer(const Duration(milliseconds: 2500), () {
      warnText = '';
      notifyListeners();
    });
  }

  final Map<String, Timer> _timers = {};
  final Map<String, Future<void> Function()> _pending = {};

  String saveState = '';
  bool signedIn = false;
  bool loading = false;

  // ---------- الفتح: تحميل الحساب بعد أول فريم ----------
  /// شاشة تحميل لحد ما أول تحميل للحساب يخلص.
  bool booting = false;

  /// التحميل فشل أو عدّى وقته: شاشة خطأ وزرار «جرّب تاني». مفيش محتوى حساب
  /// بيتعرض قبل ما السيرفر يأكّد الجلسة.
  bool bootFailed = false;

  /// نتيجة تحميل قديمة (بعد تسجيل خروج أو محاولة جديدة) ما تطغاش على الحالة.
  int _bootGen = 0;
  int _loadGen = 0;
  Timer? _bootTimer;

  /// بتتنادى قبل runApp على طول: بتحدد إن فيه تحميل جاي.
  void beginBoot() {
    booting = signedIn;
    bootFailed = false;
    _bootTimer?.cancel();
    if (!booting) return;
    // لو التحميل عدّى 20 ثانية، بنطلع شاشة خطأ وزرار محاولة بدل ما نفضل مستنيين.
    _bootTimer = Timer(const Duration(seconds: 20), () {
      if (!booting) return;
      booting = false;
      bootFailed = true;
      notifyListeners();
    });
  }

  /// أول تحميل للحساب بعد الفتح: نجح → المحتوى يظهر، فشل → شاشة خطأ ومحاولة.
  Future<void> bootAccount() async {
    final gen = ++_bootGen;
    if (!signedIn) {
      if (gen == _bootGen) {
        booting = false;
        bootFailed = false;
        notifyListeners();
      }
      return;
    }
    var ok = false;
    try {
      ok = await loadAccount();
    } finally {
      // محاولة أحدث (retry) أو تسجيل خروج بيخلّي النتيجة دي قديمة: بنتجاهلها.
      if (gen == _bootGen) {
        _bootTimer?.cancel();
        booting = false;
        bootFailed = !ok && signedIn;
        notifyListeners();
      }
    }
  }

  Future<void> retryAccount() async {
    if (!signedIn) return;
    bootFailed = false;
    booting = true;
    notifyListeners();
    await bootAccount();
  }
  String toast = '';

  Map<String, dynamic> P = {};
  Map<String, dynamic>? cur;
  List<Map<String, dynamic>> ses = [];
  Map<String, List<dynamic>> food = {};
  final List<ChatMsg> chat = [];
  String subText = '';
  bool coachBusy = false;
  /// Set by Root so the header can open the nav drawer.
  void Function()? openMenu;

  Map<String, dynamic> defaults() => {
        'sex': 'm',
        'age': 28,
        'w': 85,
        'h': 176,
        'act': '1.375',
        'goal': 'recomp',
        'plan': 'ppl',
        'idx': 0,
        'weights': <dynamic>[],
        'goals': <dynamic>[],
        'ach': <dynamic>[],
        'meals': [0, 0, 0, 0],
        'exs': <String, dynamic>{},
        'exn': <String, dynamic>{},
      };

  Future<void> init() async {
    sp = await SharedPreferences.getInstance().timeout(const Duration(seconds: 8));
    Lang.en = (sp.getString('lang') ?? 'ar') == 'en';
    Api.access = sp.getString('access');
    Api.refresh = sp.getString('refresh');
    Api.uid = sp.getString('uid');
    Api.onTokens = () {
      sp.setString('access', Api.access ?? '');
      sp.setString('refresh', Api.refresh ?? '');
      sp.setString('uid', Api.uid ?? '');
    };
    P = defaults();
    try {
      final lp = jsonDecode(sp.getString('P') ?? '{}') as Map<String, dynamic>;
      lp.forEach((k, v) => P[k] = v);
      final c = sp.getString('cur');
      cur = c == null ? null : jsonDecode(c) as Map<String, dynamic>;
      ses = (jsonDecode(sp.getString('ses') ?? '[]') as List).cast<Map<String, dynamic>>();
      final f = jsonDecode(sp.getString('food') ?? '{}') as Map<String, dynamic>;
      f.forEach((k, v) => food[k] = v as List);
    } catch (_) {}
    try {
      syncSex();
      ensureJobGym(P);
    } catch (e) {
      debugPrint('init profile: $e');
    }
    themeMode = sp.getString('theme') ?? 'dark';
    sendHealthToCoach = sp.getBool(kHealthConsentKey) ?? kHealthSendDefault;
    signedIn = Api.access != null && Api.refresh != null;
    notifyListeners();
    // تحميل الحساب من السيرفر بقى بعد أول فريم (bootAccount). أي تعليق في
    // الشبكة هنا كان بيسيب التطبيق من غير أول فريم خالص.
    newCurIfNeeded();
    notifyListeners();
  }

  void bump() => notifyListeners();
  void say(String t) {
    toast = t;
    notifyListeners();
  }

  void saveLocal() {
    sp.setString('P', jsonEncode(P));
    sp.setString('cur', cur == null ? '' : jsonEncode(cur));
    sp.setString('ses', jsonEncode(ses));
    sp.setString('food', jsonEncode(food));
  }

  List<Day> plan() => PLANS[P['plan'] as String? ?? 'ppl'] ?? PLANS['ppl']!;
  int nSess() => plan().length;
  int nDays() => DAYS_N[P['plan'] as String? ?? 'ppl'] ?? 3;

  // ---------------- account ----------------
  /// بترجّع true لو البيانات اتطبقت فعلًا. false معناها فشل أو نتيجة قديمة.
  Future<bool> loadAccount() async {
    final gen = ++_loadGen;
    loading = true;
    notifyListeners();
    try {
      final uid = Api.uid ?? (await Api.user())['id'] as String;
      Api.uid = uid;
      Api.onTokens?.call();
      final since = todayKey(-21);
      final pr = await Api.get('profiles', 'select=data&user_id=eq.$uid');
      final cu = await Api.get('current_session', 'select=data&user_id=eq.$uid');
      final se = await Api.get('sessions', 'select=data&user_id=eq.$uid&order=at.desc&limit=300');
      final fo = await Api.get('food_days', 'select=day,items&user_id=eq.$uid&day=gte.$since');
      // لو اتسجل خروج أو بدأت محاولة أحدث والنتيجة دي رجعت متأخرة: بتترمي قبل
      // ما نكتب أي حاجة في حالة التطبيق. (مش بنستخدم signedIn هنا: عند الدخول
      // اليدوي لسه false لحد آخر loadAccount، فكانت هترمي النتيجة الصح.)
      if (gen != _loadGen) return false;
      Map<String, dynamic>? meta;
      try {
        final u = await Api.user();
        final m = u['user_metadata'];
        if (m is Map) meta = m.cast<String, dynamic>();
      } catch (_) {}
      final np = defaults();
      if (pr.isNotEmpty && pr[0] is Map) {
        final d = (pr[0] as Map)['data'];
        if (d is Map) d.forEach((k, v) => np[k.toString()] = v);
      }
      var retryP = false;
      final up = sp.getString('unsavedP');
      final uu = sp.getString('unsavedUid');
      if (up != null && uu == uid) {
        try {
          final u = jsonDecode(up) as Map<String, dynamic>;
          u.forEach((k, v) => np[k] = v);
          retryP = true;
        } catch (_) {}
        sp.remove('unsavedP');
        sp.remove('unsavedUid');
        sp.remove('unsavedAt');
      }
      if (meta != null) {
        final fn = (meta['full_name'] ?? '') as String;
        if (fn.isNotEmpty && ((np['name'] ?? '') as String).isEmpty) np['name'] = fn;
      }
      P = np;
      syncSex();
      ensureJobGym(P);
      cur = (cu.isNotEmpty && cu[0] is Map) ? ((cu[0] as Map)['data'] as Map?)?.cast<String, dynamic>() : null;
      {
        final dr = P['dr'];
        if (dr is Map) {
          final d = dr[_dkey(((P['idx'] as num?)?.toInt() ?? 0), P['plan'] as String?)];
          if (d is Map &&
              num_(d['savedAt']) > num_((cur ?? const {})['savedAt'])) {
            cur = _deep(Map<String, dynamic>.from(d));
          }
        }
      }
      ses = se.whereType<Map>().map((e) => (e['data'] as Map).cast<String, dynamic>()).toList();
      food = {};
      for (final r in fo.whereType<Map>()) {
        food[r['day'] as String] = (r['items'] as List?) ?? [];
      }
      newCurIfNeeded();
      saveLocal();
      signedIn = true;
      Push.sync();
      if (retryP) persist('p');
      maybeOnboard();
      return true;
    } on ApiError catch (e) {
      if (e.status == 401 || e.status == 403) {
        await signOut();
        say('الجلسة خلصت، ادخل تاني.');
      } else {
        say('مقدرتش أحمّل بياناتك، اتأكد من النت.');
      }
      return false;
    } catch (_) {
      say('مقدرتش أحمّل بياناتك، اتأكد من النت.');
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> signIn(String email, String pass) async {
    loading = true;
    notifyListeners();
    try {
      await Api.signIn(email.trim(), pass);
      await loadAccount();
    } on ApiError catch (e) {
      say(e.status == 400 ? 'الإيميل أو الباسورد غلط.' : 'حصلت مشكلة في الدخول، جرّب تاني.');
    } catch (_) {
      say('اتأكد من النت وجرّب تاني.');
    }
    loading = false;
    notifyListeners();
  }

  Future<void> signUp(String email, String pass, String name, String phone, String birth) async {
    loading = true;
    notifyListeners();
    try {
      final now = await Api.signUp(email.trim(), pass, name.trim(), phone.trim(), birth.trim());
      if (now) {
        await loadAccount();
      } else {
        say('اتعمل الحساب. افتح الإيميل وأكّد، وبعدين ادخل.');
      }
    } on ApiError catch (e) {
      final m = e.json?['msg'] as String?;
      say((m == null || m.isEmpty) ? 'ما قدرتش أعمل الحساب. جرّب إيميل تاني أو باسورد أطول (8 خانات على الأقل).' : m);
    } catch (_) {
      say('اتأكد من النت وجرّب تاني.');
    }
    loading = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    // أي تحميل شغّال دلوقتي بقى قديم، ومحاولات الفتح بتتلغي.
    _loadGen++;
    _bootGen++;
    _bootTimer?.cancel();
    booting = false;
    bootFailed = false;
    await Push.clear();
    await flushSaves();
    Api.access = null;
    Api.refresh = null;
    Api.uid = null;
    final th = sp.getString('theme') ?? 'dark';
    final lg = sp.getString('lang') ?? 'ar';
    await sp.clear();
    sp.setString('theme', th);
    sp.setString('lang', lg);
    signedIn = false;
    P = defaults();
    cur = null;
    ses = [];
    food = {};
    chat.clear();
    saveState = '';
    notifyListeners();
  }

  // ---------------- persistence ----------------
  String _stamp() {
    final c = DateTime.now();
    return '${c.hour.toString().padLeft(2, '0')}:${c.minute.toString().padLeft(2, '0')}';
  }

  void _later(String key, int ms, Future<void> Function() f) {
    _timers[key]?.cancel();
    _pending[key] = f;
    _timers[key] = Timer(Duration(milliseconds: ms), () => runSave(key));
  }

  Future<void> runSave(String key) async {
    final f = _pending.remove(key);
    if (f == null) return;
    try {
      await f();
      if (key == 'p') {
        sp.remove('unsavedP');
        sp.remove('unsavedUid');
        sp.remove('unsavedAt');
      }
      if (_pending.isEmpty) {
        saveState = 'اتحفظ ✓ ${_stamp()}';
        notifyListeners();
      }
    } catch (_) {
      if (key == 'p') {
        saveState = 'مش اتحفظ. جرّب تاني.';
        sp.setString('unsavedP', jsonEncode(P));
        sp.setString('unsavedUid', Api.uid ?? '');
        sp.setInt('unsavedAt', DateTime.now().millisecondsSinceEpoch);
        notifyListeners();
      }
      say('مش قادر أحفظ في حسابك. التعديل لسه على الجهاز وهنحاول تاني.');
    }
  }

  Future<void> flushSaves() async {
    for (final k in _pending.keys.toList()) {
      _timers[k]?.cancel();
      await runSave(k);
    }
  }

  void retrySave() {
    persist('p');
    if (cur != null) persist('c');
  }

  void flushNow() => flushSaves();

  void persist(String what) {
    stashCur();
    saveLocal();
    final uid = Api.uid;
    if (!signedIn || uid == null) {
      notifyListeners();
      return;
    }
    saveState = 'بيتحفظ…';
    notifyListeners();
    if (what == 'p') {
      final d = _deep(P);
      _later('p', 700, () => Api.upsert('profiles', {
            'user_id': uid,
            'data': d,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          }, 'user_id'));
    } else if (what == 'c') {
      final c = cur;
      final d = c == null ? null : _deep(c);
      _later('c', 900, () => d == null ? Api.delete('current_session', 'user_id=eq.$uid') : Api.upsert('current_session', {'user_id': uid, 'data': d}, 'user_id'));
    } else if (what.startsWith('f:')) {
      final day = what.substring(2);
      final items = food[day] ?? [];
      _later('f$day', 500, () => Api.upsert('food_days', {'user_id': uid, 'day': day, 'items': items}, 'user_id,day'));
    }
  }

  // ---------------- training ----------------
  List<Map<String, dynamic>> lastOf(String en) {
    final out = <Map<String, dynamic>>[];
    for (final s in ses) {
      final exs = (s['ex'] as List?) ?? [];
      for (final e in exs.whereType<Map>()) {
        if (e['en'] == en && ((e['sets'] as List?) ?? []).whereType<Map>().any((t) => num_(t['r']) > 0)) {
          out.add(e.cast<String, dynamic>());
          break;
        }
      }
      if (out.length == 2) break;
    }
    return out;
  }

  String nameOf(String k, int alt) => alt > 0 ? E[k]!.alts[alt - 1] : E[k]!.en;
  String arOf(String k, int alt) => alt > 0 ? E[k]!.alts[alt - 1] : E[k]!.ar;

  String _wtxt(double d) => d % 1 == 0 ? d.toInt().toString() : d.toString();

  Sug suggest(String k, int alt) {
    final e = E[k]!;
    final t = e.t;
    final rg = range(P['goal'] as String? ?? 'recomp', t);
    final lo = rg[0], hi = rg[1];
    final inc = t == 'c' ? 2.5 : 1.0;
    final L = lastOf(nameOf(k, alt));
    if (t == 'k') {
      if (L.isEmpty) return Sug('', lo, 'ابدأ بـ $lo ثانية وزوّد 5 ثواني كل مرة.');
      final b = ((L[0]['sets'] as List?) ?? []).whereType<Map>().map((x) => num_(x['r']).toInt()).fold(0, math.max);
      return Sug('', b + 5, 'المرة اللي فاتت $b ثانية. النهارده ${b + 5}.');
    }
    if (L.isEmpty) return Sug('', hi, 'أول مرة: اختار وزن تعمل بيه $hi عدّة وآخر عدّتين صعبين، وسجّله.');
    final sets0 = ((L[0]['sets'] as List?) ?? []).whereType<Map>().where((x) => num_(x['r']) > 0).toList();
    final w = sets0.map((x) => num_(x['w'])).fold(0.0, math.max);
    final top = sets0.where((x) => num_(x['w']) == w).toList();
    bool fail(Map a) => ((a['sets'] as List?) ?? []).whereType<Map>().where((x) => num_(x['r']) > 0 && num_(x['r']) < lo).length >= 2;
    if (top.every((x) => num_(x['r']) >= hi)) return Sug(_wtxt(w + inc), lo, 'كمّلت $hi عدّة في كل المجموعات ← \u0001زوّد ${_wtxt(inc)} كجم\u0002.');
    if (fail(L[0]) && L.length > 1 && fail(L[1])) {
      final nw = math.max(0.0, ((w * 0.9) / 2.5).round() * 2.5);
      return Sug(_wtxt(nw), hi - 2, 'وقفت مرتين ورا بعض ← \u0001خفّف لـ ${_wtxt(nw)} كجم\u0002 وابني تاني.');
    }
    if (fail(L[0])) return Sug(_wtxt(w), lo, 'ثبّت ${_wtxt(w)} كجم لحد ما تكمّل $lo عدّات في كل مجموعة.');
    final avg = (top.map((x) => num_(x['r'])).reduce((a, b) => a + b) / top.length).round();
    final nx = math.min(hi, avg + 1);
    return Sug(_wtxt(w), nx, 'نفس الوزن ${_wtxt(w)} كجم ← \u0001حاول تزوّد عدّة\u0002 ($nx).');
  }

  Map<String, dynamic> _set(String w, [String r = '', int d = 0]) => {'w': w, 'r': r, 'd': d};

  // ---------- per-exercise state: hurts / paused / notes (keyed by English name) ----------
  Map<String, dynamic> exSt(String n) {
    final m = P['exs'];
    if (m is! Map) return <String, dynamic>{};
    final o = m[n];
    return o is Map ? o.cast<String, dynamic>() : <String, dynamic>{};
  }

  void setExSt(String n, String key, bool v) {
    final m = (P['exs'] is Map) ? (P['exs'] as Map).cast<String, dynamic>() : <String, dynamic>{};
    final o = (m[n] is Map) ? (m[n] as Map).cast<String, dynamic>() : <String, dynamic>{};
    if (v) {
      o[key] = DateTime.now().millisecondsSinceEpoch;
    } else {
      o.remove(key);
    }
    if (o.isNotEmpty) {
      m[n] = o;
    } else {
      m.remove(n);
    }
    P['exs'] = m;
    persist('p');
  }

  bool exHurt(String n) => exSt(n)['hurt'] != null;
  bool exPaused(String n) => exSt(n)['pause'] != null;
  bool exOff(String n) => exHurt(n) || exPaused(n);

  /// First comfortable variant of [k]: the main lift, else its alternatives in order.
  /// -1 means every variant is marked, so the lift is out of the plan.
  int pickAlt(String k) {
    final e = E[k]!;
    if (exPaused(e.en)) return -1;
    for (var a = 0; a <= e.alts.length; a++) {
      if (!exOff(nameOf(k, a))) return a;
    }
    return -1;
  }

  /// Swap out (or drop) exercises in today's session that are now marked, but
  /// never touch one the user already started.
  void applyOff() {
    final c = cur;
    if (c == null) return;
    final keep = <dynamic>[];
    var ch = false;
    for (final e in ((c['ex'] as List?) ?? []).whereType<Map>()) {
      final k = e['k'] as String;
      final alt = (e['alt'] as num?)?.toInt() ?? 0;
      final started = setsOf(e).any((x) => (x['d'] as num?)?.toInt() == 1);
      if (!exOff(nameOf(k, alt)) || started) {
        keep.add(e);
        continue;
      }
      final a = pickAlt(k);
      ch = true;
      if (a < 0) continue;
      e['alt'] = a;
      final g = suggest(k, a);
      e['sets'] = setsOf(e).map((_) => _set(g.w)).toList();
      keep.add(e);
    }
    if (ch) {
      c['ex'] = keep;
      persist('c');
      bump();
    }
  }

  /// Add one exercise (main lift or alternative) to today's session.
  bool addToToday(String k, int alt) {
    newCurIfNeeded();
    final c = cur;
    if (c == null) return false;
    final list = (c['ex'] as List?) ?? <dynamic>[];
    if (list.whereType<Map>().any((e) => e['k'] == k && ((e['alt'] as num?)?.toInt() ?? 0) == alt)) return false;
    final g = suggest(k, alt);
    list.add({
      'k': k,
      'alt': alt,
      'sets': [_set(g.w), _set(g.w), _set(g.w)],
    });
    c['ex'] = list;
    persist('c');
    bump();
    return true;
  }

  /// «شيله من المقترح»: بيوقّف التمرين من الجدول عن طريق نفس مسار pause اللي
  /// الجدول بيقراه (pickAlt بيرجّع -1 للتمرين الموقوف)، وبيشيله من جلسة النهارده.
  /// ترجّعه تاني من المكتبة في أي وقت.
  void dropFromPlan(Map<String, dynamic> e) {
    final k = (e['k'] ?? '').toString();
    final alt = (e['alt'] as num?)?.toInt() ?? 0;
    setExSt(nameOf(k, alt), 'pause', true);
    final c = cur;
    if (c != null) {
      final list = ((c['ex'] as List?) ?? <dynamic>[])
          .where((x) => !(x is Map && x['k'] == k && ((x['alt'] as num?)?.toInt() ?? 0) == alt))
          .toList();
      c['ex'] = list;
      persist('c');
    }
    bump();
  }

  bool inToday(String k, int alt) => ((cur?['ex'] as List?) ?? <dynamic>[])
      .whereType<Map>()
      .any((e) => e['k'] == k && ((e['alt'] as num?)?.toInt() ?? 0) == alt);

  void newCur() {
    if (!PLANS.containsKey(P['plan'])) P['plan'] = 'ppl';
    final di = ((P['idx'] as num?)?.toInt() ?? 0) % nSess();
    final day = plan()[di];
    final rec = day.name.contains('استشفاء');
    final goal = P['goal'] as String? ?? 'recomp';
    final cardio = {
      'min': rec || goal == 'loss' ? 40 : (goal == 'bulk' ? 15 : 25),
      'v': 5,
      'g': rec ? 8 : (goal == 'bulk' ? 5 : 10),
    };
    final ex = <dynamic>[];
    for (final k in day.ex) {
      final a = pickAlt(k);
      if (a < 0) continue;
      final g = suggest(k, a);
      ex.add({
        'k': k,
        'alt': a,
        'sets': [_set(g.w), _set(g.w), _set(g.w)],
      });
    }
    cur = {
      'day': di,
      'plan': P['plan'],
      'name': day.name,
      'started': DateTime.now().millisecondsSinceEpoch,
      'notes': '',
      'cardio': cardio,
      'ex': ex,
    };
  }

  String _dkey([int? d, String? pl]) =>
      '${pl ?? P['plan']}:${d ?? ((P['idx'] as num?)?.toInt() ?? 0)}';

  /// keeps whatever is typed right now so switching day/tab/plan never loses it
  void stashCur() {
    final c = cur;
    if (c == null) return;
    c['savedAt'] = DateTime.now().millisecondsSinceEpoch;
    final dr = (P['dr'] is Map)
        ? Map<String, dynamic>.from(P['dr'] as Map)
        : <String, dynamic>{};
    dr[_dkey((c['day'] as num?)?.toInt(), c['plan'] as String?)] = c;
    P['dr'] = dr;
  }

  bool useDraft() {
    final dr = P['dr'];
    if (dr is! Map) return false;
    final d = dr[_dkey()];
    if (d is! Map) return false;
    cur = _deep(Map<String, dynamic>.from(d));
    return true;
  }

  bool hasNums() => ((cur?['ex'] as List?) ?? []).whereType<Map>().any(
      (e) => ((e['sets'] as List?) ?? []).whereType<Map>().any((t) => '${t['w'] ?? ''}'.isNotEmpty || '${t['r'] ?? ''}'.isNotEmpty));

  void newCurIfNeeded() {
    if (cur == null || cur!['plan'] != P['plan']) {
      if (!useDraft()) newCur();
    }
  }

  void chooseDay(int i) {
    if (i == ((P['idx'] as num?)?.toInt() ?? 0) && cur != null) return;
    stashCur();
    P['idx'] = i;
    persist('p');
    final rest = useDraft();
    if (!rest) newCur();
    persist('c');
    bump();
    if (rest && hasNums()) say('أرقام اليوم ده زي ما سيبتها ✓');
  }

  List<Map<String, dynamic>> setsOf(Map ex) => ((ex['sets'] as List?) ?? []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

  void toggleSet(Map<String, dynamic> ex, int j) {
    final arr = ex['sets'] as List;
    final s = (arr[j] as Map).cast<String, dynamic>();
    final k = ex['k'] as String;
    final d = (s['d'] as num?)?.toInt() == 1 ? 0 : 1;
    if (d == 1) {
      final needW = E[k]!.t != 'k';
      final okW = !needW || num_((s['w'] ?? '').toString()) > 0;
      final okR = num_((s['r'] ?? '').toString()) > 0;
      if (!okW || !okR) {
        warn(needW
            ? (Lang.en ? 'Enter both the weight and the reps first.' : 'اكتب الوزن وعدد التكرارات الأول.')
            : (Lang.en ? 'Enter the seconds first.' : 'اكتب عدد الثواني الأول.'));
        return;
      }
    }
    s['d'] = d;
    arr[j] = s;
    persist('c');
    bump();
    if (d == 1) {
      final all = setsOf(ex).every((x) => (x['d'] as num?)?.toInt() == 1);
      final fin = (cur!['ex'] as List).whereType<Map>().every((e2) => setsOf(e2).every((x) => (x['d'] as num?)?.toInt() == 1));
      cheer(fin ? 'done' : (all ? 'ex' : 'set'));
      if (!fin) onRestStart?.call();
    }
  }

  void addSet(Map<String, dynamic> ex) {
    final a = ex['sets'] as List;
    final l = a.isEmpty ? null : a.last as Map;
    a.add(_set((l?['w'] ?? '').toString()));
    persist('c');
    bump();
  }

  /// يشيل مجموعة واحدة بس (زي زر الحذف اللي جنب كل مجموعة في الموقع).
  void removeSet(Map<String, dynamic> ex, int i) {
    final cur = setsOf(ex);
    final next = dropSetAt(cur, i);
    if (next.length == cur.length) return;
    ex['sets'] = next;
    persist('c');
    bump();
  }

  void swapEx(Map<String, dynamic> ex) {
    final k = ex['k'] as String;
    final alt = (((ex['alt'] as num?)?.toInt() ?? 0) + 1) % (E[k]!.alts.length + 1);
    ex['alt'] = alt;
    final g = suggest(k, alt);
    final n = (ex['sets'] as List).length;
    ex['sets'] = List.generate(n, (_) => _set(g.w));
    persist('c');
    bump();
  }

  void setField(Map<String, dynamic> s, String f, String v) {
    s[f] = v;
    persist('c');
    bump();
  }

  void cardioField(String f, String v) {
    (cur!['cardio'] as Map)[f] = v;
    persist('c');
    bump();
  }

  void notes(String v) {
    cur!['notes'] = v;
    persist('c');
    bump();
  }

  double tmk(double v, double g, double min) {
    final S = v * 1000 / 60;
    final G = g / 100;
    final vo2 = v <= 7 ? 0.1 * S + 1.8 * S * G + 3.5 : 0.2 * S + 0.9 * S * G + 3.5;
    return vo2 * num_(P['w']) / 1000 * 5 * min;
  }

  String saveSession() {
    final c = cur;
    if (c == null) return '';
    final exs = <dynamic>[];
    var vol = 0.0;
    for (final e in (c['ex'] as List).whereType<Map>()) {
      final k = e['k'] as String;
      final alt = (e['alt'] as num?)?.toInt() ?? 0;
      final ss = <dynamic>[];
      for (final s in setsOf(e)) {
        if (num_(s['r']) > 0) {
          ss.add({'w': num_(s['w']), 'r': num_(s['r'])});
          vol += num_(s['w']) * num_(s['r']);
        }
      }
      if (ss.isNotEmpty) exs.add({'en': nameOf(k, alt), 'ar': arOf(k, alt), 't': E[k]!.t, 'sets': ss});
    }
    final cd = (c['cardio'] as Map).cast<String, dynamic>();
    final cm = num_(cd['min']);
    final ck = cm > 0 ? tmk(num_(cd['v']), num_(cd['g']), cm).round() : 0;
    if (exs.isEmpty && ck == 0) return 'سجّل مجموعة واحدة على الأقل أو كارديو.';
    final s = <String, dynamic>{
      'kind': 'session',
      'at': DateTime.now().millisecondsSinceEpoch,
      'name': c['name'],
      'day': c['day'],
      'plan': c['plan'],
      'ex': exs,
      'notes': c['notes'] ?? '',
      'vol': vol.round(),
    };
    if (ck > 0) s['cardio'] = {'min': cm, 'v': num_(cd['v']), 'g': num_(cd['g']), 'kcal': ck};
    ses.insert(0, s);
    final uid = Api.uid;
    if (signedIn && uid != null) {
      unawaited(() async {
        try {
          await Api.insert('sessions', {'user_id': uid, 'at': s['at'], 'data': s});
        } catch (_) {
          say('الجلسة ما اتحفظتش في الحساب، اتأكد من النت.');
        }
      }());
    }
    final dr0 = P['dr'];
    if (dr0 is Map) dr0.remove(_dkey((c['day'] as num?)?.toInt(), c['plan'] as String?));
    P['idx'] = (((c['day'] as num?)?.toInt() ?? 0) + 1) % nSess();
    cur = null;
    persist('p');
    newCur();
    persist('c');
    bump();
    checkAch(s);
    if (achQ.isEmpty && !achOpen) cheer('done');
    final nxt = cur!['name'];
    return 'اتحفظت: ${fmt(vol)} كجم إجمالي${ck > 0 ? ' و${fmt(ck.toDouble())} سعرة كارديو' : ''}. الجلسة الجاية: $nxt.';
  }

  // ---------------- food ----------------
  List<Map<String, dynamic>> foodToday() => (food[todayKey()] ?? []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

  void addFood(String n, double k, double p, {double? g, double? c}) {
    final d = todayKey();
    final a = food.putIfAbsent(d, () => <dynamic>[]);
    final before = foodToday().fold(0.0, (s, x) => s + num_(x['p']));
    a.add({
      'n': n.length > 80 ? n.substring(0, 80) : n,
      'k': k.round(),
      'p': p.round(),
      if (c != null) 'c': c.round(),
      if (g != null && g > 0) 'g': g.round(),
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    persist('f:$d');
    bump();
    final pt = calc(P).p;
    if (before < pt && foodToday().fold(0.0, (s, x) => s + num_(x['p'])) >= pt) cheer('food');
  }

  // ---------------- RIR ----------------
  void setRir(Map<String, dynamic> ex, int v) {
    ex['rir'] = ((ex['rir'] as num?)?.toInt() ?? -1) == v ? null : v;
    persist('c');
    bump();
  }

  // ---------------- weekly quest ----------------
  /// One rotating mission per week (Saturday-based), same five kinds as the site.
  Map<String, dynamic> quest() {
    final now = DateTime.now();
    final back = (now.weekday + 1) % 7; // Saturday starts the week
    final s0 = now.subtract(Duration(days: back));
    final start = DateTime(s0.year, s0.month, s0.day);
    final startMs = start.millisecondsSinceEpoch;
    final wk = (startMs / (7 * 86400000)).floor();
    const ids = ['train', 'food', 'sets', 'protein', 'weigh'];
    final id = ids[wk.abs() % ids.length];
    var need = 3;
    var done = 0;
    var label = '';
    switch (id) {
      case 'train':
        need = math.max(2, nSess());
        done = ses.where((s) => ((s['at'] as num?)?.toInt() ?? 0) >= startMs).length;
        label = 'اتمرّن ${fmt(need.toDouble())} أيام الأسبوع ده';
        break;
      case 'food':
        need = 4;
        for (var i = 0; i < 7; i++) {
          if (((food[todayKey(-i)] as List?) ?? const []).isNotEmpty) done++;
        }
        label = 'سجّل أكل ${fmt(need.toDouble())} أيام الأسبوع ده';
        break;
      case 'sets':
        need = 20;
        for (final s in ses) {
          if (((s['at'] as num?)?.toInt() ?? 0) < startMs) continue;
          for (final e in ((s['ex'] as List?) ?? []).whereType<Map>()) {
            done += ((e['sets'] as List?) ?? const []).whereType<Map>().where((t) => num_(t['r']) > 0).length;
          }
        }
        label = 'اعمل ${fmt(need.toDouble())} مجموعة الأسبوع ده';
        break;
      case 'protein':
        need = 4;
        for (var i = 0; i < 7; i++) {
          final pp = (((food[todayKey(-i)] as List?) ?? const [])).whereType<Map>().fold(0.0, (a, x) => a + num_(x['p']));
          if (pp >= calc(P).p) done++;
        }
        label = 'وصل البروتين ${fmt(need.toDouble())} أيام';
        break;
      default:
        need = 3;
        final since = todayKey(-6);
        done = ((P['weights'] as List?) ?? const []).whereType<Map>().where((x) => (x['d'] ?? '').toString().compareTo(since) >= 0).length;
        label = 'سجّل وزنك ${fmt(need.toDouble())} مرات';
    }
    final v = done > need ? need : done;
    return {'id': id, 'label': label, 'need': need, 'done': v, 'ok': v >= need};
  }

  // ---------------- records & streak ----------------
  double _numOf(Object? v) => num_(v.toString().replaceAll(RegExp(r'[^0-9.]'), ''));

  /// Best estimated 1RM per exercise (Epley) across every saved session.
  List<MapEntry<String, double>> best1rm({int limit = 6}) {
    final best = <String, double>{};
    for (final s in ses) {
      for (final e in ((s['ex'] as List?) ?? []).whereType<Map>()) {
        final n = (e['en'] ?? '').toString();
        if (n.isEmpty) continue;
        for (final t in ((e['sets'] as List?) ?? []).whereType<Map>()) {
          final w = _numOf(t['w']);
          final r = _numOf(t['r']);
          if (w <= 0 || r <= 0) continue;
          final rm = w * (1 + r / 30);
          if (rm > (best[n] ?? 0)) best[n] = rm;
        }
      }
    }
    final l = best.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return l.take(limit).toList();
  }

  /// Consecutive days with a workout, a logged food or a weigh-in.
  /// Today counts only once something is logged, so the number never drops to 0
  /// just because the day started.
  int get streakN {
    bool has(int off) {
      final d = todayKey(off);
      if (((food[d] as List?) ?? const []).isNotEmpty) return true;
      if (((P['weights'] as List?) ?? const []).whereType<Map>().any((e) => e['d'] == d)) return true;
      return ses.any((s) {
        final at = (s['at'] as num?)?.toInt() ?? 0;
        if (at <= 0) return false;
        final dt = DateTime.fromMillisecondsSinceEpoch(at);
        final k = '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        return k == d;
      });
    }

    var n = 0;
    var off = has(0) ? 0 : -1;
    while (n < 400 && has(off)) {
      n++;
      off--;
    }
    return n;
  }

  void delFood(int i) {
    final d = todayKey();
    final a = food[d];
    if (a == null) return;
    final n = <dynamic>[];
    for (var x = 0; x < a.length; x++) {
      if (x != i) n.add(a[x]);
    }
    food[d] = n;
    persist('f:$d');
    bump();
  }

  // ---- per-item swap (same behaviour as the site) ----
  static const List<List<String>> _fclsRaw = [
    [r'زيت|زبدة|سمنة|طحينة|مايونيز|مكسرات|لوز|فندق|فول سوداني|زيتون', 'fat'],
    [r'سكر|عسل|شوكولاتة|بسكويت|كيك|بسبوسة|كنافة|قطايف|بقلاوة|آيس|حلاوة|مربى|مهلبية|رز باللبن|أم علي', 'sweet'],
    [r'لبن|زبادي|رايب|جبنة|قريش', 'dairy'],
    [r'فراخ|لحمة|لحم|سمك|تونة|بيض|بروتين|كبدة|سجق|كفتة|جمبري|بسطرمة|لانشون|حلوم|ديك|بط|حمام|فسيخ|رنجة|شاورما|برجر', 'protein'],
    [r'عيش|رز|مكرونة|شوفان|توست|بطاطس|كورن|فطير|مخبوز|بقسماط|كسكس|فريك|برغل|بيتزا', 'carb'],
    [r'موز|تفاح|برتق|يوسفي|تين|بلح|خوخ|مشمش|عنب|فراولة|مانجا|جوافة|بطيخ|كانتالوب|رمان|كمثرى|أفوكادو', 'fruit'],
    [r'سلطة|خيار|طماطم|جرجير|بامية|كوسة|ملوخية|سبانخ|باذنجان|طرشي|مخلل|خضار|بسلة|فاصوليا|قلقاس|شوربة|بصل|فلفل', 'veg'],
  ];

  String fclass(String n) {
    for (final p in _fclsRaw) {
      if (RegExp(p[0]).hasMatch(n)) return p[1];
    }
    return 'dish';
  }

  Map<String, dynamic>? swapOf(int mi, String name) {
    final m = P['itemSwaps'];
    if (m is Map) {
      final v = m['$mi|$name'];
      if (v is Map) return v.cast<String, dynamic>();
    }
    return null;
  }

  /// Picks a same-class, close-calorie replacement for one item of meal [mi].
  /// Returns the new food name, or null when nothing fits.
  String? swapItem(int mi, String name, double k, double p, List<Map<String, dynamic>> foods) {
    final cls = fclass(name);
    final inPlan = <String>{};
    for (final m in buildPlan(P)) {
      for (final x in m.items) {
        inPlan.add(x.n);
      }
    }
    final swaps = (P['itemSwaps'] is Map) ? (P['itemSwaps'] as Map).cast<String, dynamic>() : <String, dynamic>{};
    final used = <String>{};
    for (final v in swaps.values) {
      if (v is Map) used.add((v['n'] ?? '').toString());
    }
    final tol = k * 0.18 > 25 ? k * 0.18 : 25.0;
    final cands = foods.where((f) {
      final g = num_(f['g']);
      final kk = num_(f['k']);
      if (g <= 0 || kk <= 0) return false;
      final nm = (f['n'] ?? '').toString();
      if (fclass(nm) != cls) return false;
      if ((kk - k).abs() > tol) return false;
      if (inPlan.contains(nm) || used.contains(nm)) return false;
      return true;
    }).toList();
    if (cands.isEmpty) return null;
    double score(Map<String, dynamic> f) => (num_(f['k']) - k).abs() + (num_(f['p']) - p).abs() * 3;
    cands.sort((a, b) => score(a).compareTo(score(b)));
    final key = '$mi|$name';
    var idx = 0;
    final cur = swaps[key];
    if (cur is Map) {
      final at = cands.indexWhere((f) => (f['n'] ?? '').toString() == (cur['n'] ?? '').toString());
      if (at >= 0) idx = (at + 1) % cands.length;
    }
    final f = cands[idx];
    swaps[key] = {
      'n': '${f['n']} (${num_(f['g']).round()} جم)',
      'k': num_(f['k']),
      'p': num_(f['p']),
    };
    P['itemSwaps'] = swaps;
    persist('p');
    bump();
    return (f['n'] ?? '').toString();
  }

  void swapMeal(int i) {
    final m = ((P['meals'] as List?) ?? [0, 0, 0, 0]).toList();
    m[i] = ((m[i] as num).toInt() + 1) % 4;
    P['meals'] = m;
    persist('p');
    bump();
  }

  // ---------------- profile ----------------
  ({String job, int gym}) jobGym() {
    ensureJobGym(P);
    return (job: (P['job'] ?? 'office') as String, gym: (P['gym'] as num?)?.toInt() ?? 0);
  }

  void setJobGym(String job, int gym) {
    final g = gym.clamp(0, 6);
    P['job'] = job;
    P['gym'] = g;
    setP('act', actOf(job, g).toString());
  }

  void setP(String k, Object v) {
    P[k] = v;
    if (k == 'sex') syncSex();
    if (k == 'plan') {
      P['idx'] = 0;
      newCur();
      persist('c');
    }
    persist('p');
    bump();
  }

  void addWeight(double w) {
    if (!(w > 30 && w < 300)) return;
    final d = todayKey();
    final l = ((P['weights'] as List?) ?? []).whereType<Map>().where((e) => e['d'] != d).map((e) => e.cast<String, dynamic>()).toList()
      ..add({'d': d, 'w': w});
    l.sort((a, b) => (a['d'] as String).compareTo(b['d'] as String));
    P['weights'] = l.length > 120 ? l.sublist(l.length - 120) : l;
    P['w'] = w;
    persist('p');
    bump();
    checkAch(null);
  }

  // ---------------- coach ----------------
  String ctxText() {
    final k = calc(P);
    final goal = P['goal'] as String? ?? 'recomp';
    final c = cur!;
    const goalT = {
      'recomp': 'أخس دهون وأبني عضل مع بعض',
      'cut': 'تنشيف',
      'loss': 'خسارة وزن (برنامج تخسيس: دواير بعدّات عالية وراحة قصيرة وكارديو أكتر)',
      'bulk': 'تضخيم',
    };
    final prof = 'بياناتي: ${P['sex'] == 'm' ? 'ذكر' : 'أنثى'}، ${P['age']} سنة، ${P['w']} كجم، ${P['h']} سم. هدفي: ${goalT[goal]}. '
        'باتمرّن ${nDays()} أيام في الأسبوع (جدول: ${plan().map((d) => d.name).join('، ')}). سعراتي المقترحة ${k.t.round()} وبروتين ${k.p.round()} جرام.';
    final today = 'جلسة النهارده (${c['name']}):\n' +
        (c['ex'] as List).whereType<Map>().map((e) {
          final kk = e['k'] as String;
          final ee = E[kk]!;
          final rg = range(goal, ee.t);
          final alt = (e['alt'] as num?)?.toInt() ?? 0;
          final sug = suggest(kk, alt);
          return '- ${nameOf(kk, alt)} [${ee.t == 'c' ? 'مركّب' : 'عزل'}] الهدف ${setsOf(e).length}×${rg[0]}-${rg[1]}، الاقتراح الحالي: ${sug.w.isEmpty ? '?' : sug.w} كجم، المسجّل: ' +
              setsOf(e).map((s) {
                final w = (s['w'] ?? '').toString();
                final r = (s['r'] ?? '').toString();
                return '${w.isEmpty ? '?' : w}×${r.isEmpty ? '-' : r}${(s['d'] as num?)?.toInt() == 1 ? '✓' : ''}';
              }).join(', ') + ((e['rir'] as num?) == null ? '' : ' · المجهود (RIR): ${e['rir']}');
        }).join('\n');
    final cd = c['cardio'] as Map;
    final hist = ses.take(5).map((s) {
      final ex = ((s['ex'] as List?) ?? []).whereType<Map>().map((e) {
        final setsTxt = ((e['sets'] as List?) ?? []).whereType<Map>().map((x) => '${x['w']}x${x['r']}').join(',');
        return '${e['en']} $setsTxt';
      }).join(' | ');
      return '${s['name']}: $ex';
    }).join('\n');
    final fd = foodToday();
    final fk = fd.fold(0.0, (a, b) => a + num_(b['k']));
    final fp = fd.fold(0.0, (a, b) => a + num_(b['p']));
    final wts = ((P['weights'] as List?) ?? []).whereType<Map>().toList();
    final wtx = (wts.length > 6 ? wts.sublist(wts.length - 6) : wts).map((e) => '${e['d']}: ${e['w']}').join('، ');
    final names = fd.map((e) => e['n'].toString()).join('، ');
    final foodTxt = 'أكل النهارده لحد دلوقتي: ${fk.round()} سعرة و${fp.round()} جرام بروتين (${names.isEmpty ? 'لسه ما سجّلش' : names}). آخر أوزان: ${wtx.isEmpty ? 'مفيش' : wtx}.';
    return 'أنت مدرب جيم وتغذية شخصي داخل تطبيق رفيق الحديد على الموبايل. رد بالعامية المصرية، قصير وعملي، من غير ماركداون ولا نجوم، سطور قصيرة. '
        'استخدم أسماء التمارين بالإنجليزي زي ما هي. لو اقترحت أوزان أو عدّات لتمارين جلسة النهارده، استخدم أداة set_today عشان تكتبها في الجدول بنفسك، وقول إنك عدّلتها. '
        'ما تشخّصش إصابات؛ لو في ألم حاد انصحه يوقف ويروح لدكتور.\n\n$prof\n\n$today\nكارديو مخطط: ${cd['min']} د، ${cd['v']} كم/س، ميل ${cd['g']}٪. ملاحظات: ${(c['notes'] ?? '').toString().isEmpty ? '-' : c['notes']}\n\nآخر الجلسات (الأحدث أولًا):\n${hist.isEmpty ? 'لا يوجد سجل بعد.' : hist}\n\n$foodTxt';
  }

  Map<String, dynamic> setToday(Map<String, dynamic> a) {
    final name = (a['exercise'] as String? ?? '').toLowerCase();
    Map<String, dynamic>? e;
    for (final x in (cur!['ex'] as List).whereType<Map>()) {
      if (nameOf(x['k'] as String, (x['alt'] as num?)?.toInt() ?? 0).toLowerCase() == name) {
        e = x.cast<String, dynamic>();
        break;
      }
    }
    if (e == null) throw Exception("exercise not in today's session");
    final n = math.min(6, math.max(1, (a.containsKey('sets') ? num_(a['sets']) : setsOf(e).length.toDouble()).round()));
    final arr = e['sets'] as List;
    while (arr.length < n) {
      arr.add(_set(''));
    }
    e['sets'] = arr.sublist(0, n);
    for (final s in setsOf(e)) {
      if ((s['d'] as num?)?.toInt() == 1) continue;
      if (a.containsKey('weight_kg')) s['w'] = _wtxt(num_(a['weight_kg']));
      if (a.containsKey('reps')) s['r'] = num_(a['reps']).round().toString();
    }
    persist('c');
    return {'ok': true};
  }

  List<dynamic> toolSpec() => [
        {
          'name': 'set_today',
          'description': "Write suggested weight/reps into today's session table for one exercise. exercise must be the English name exactly as listed in today's session.",
          'input_schema': {
            'type': 'object',
            'properties': {
              'exercise': {'type': 'string'},
              'weight_kg': {'type': 'number'},
              'reps': {'type': 'number'},
              'sets': {'type': 'number'},
            },
            'required': ['exercise'],
          },
        }
      ];

  String aiErr(ApiError e) {
    final j = e.json;
    switch (j?['error']) {
      case 'daily_limit':
        return j?['pro'] == true
            ? 'خلّصت رسايل المدرب النهارده (${j?['limit']} رسالة). كمّل بكرة.'
            : 'خلّصت الـ ${j?['limit']} رسايل المجانية بتاعة النهارده. اشترك Pro من الموقع وخد 30 رسالة في اليوم.';
      case 'not_signed_in':
        return 'ادخل بحسابك الأول.';
      case 'pro_only':
        return 'تحليل تقرير InBody متاح في اشتراك Pro بس.';
      default:
        return 'حصلت مشكلة في المدرب، جرّب تاني.';
    }
  }

  Future<String> coachCall(String system, List<dynamic> messages, bool withTools) async {
    final msgs = List<dynamic>.from(messages);
    for (var i = 0; i < 4; i++) {
      final body = {
        'system': system + (Lang.en ? '\nIMPORTANT: Reply in English only, short and practical (ignore the Egyptian Arabic instruction).' : ''),
        'messages': msgs,
        'tools': withTools ? toolSpec() : <dynamic>[],
      };
      final data = await Api.fn('coach', body);
      final blocks = (data['content'] as List?) ?? [];
      final text = blocks.whereType<Map>().where((b) => b['type'] == 'text').map((b) => b['text'].toString()).join('\n').trim();
      final uses = blocks.whereType<Map>().where((b) => b['type'] == 'tool_use').toList();
      if (data['stop_reason'] != 'tool_use' || uses.isEmpty) return text;
      msgs.add({'role': 'assistant', 'content': blocks});
      final res = <dynamic>[];
      for (final u in uses) {
        String r;
        try {
          r = jsonEncode(setToday(((u['input'] as Map?) ?? {}).cast<String, dynamic>()));
        } catch (err) {
          r = 'error: $err';
        }
        res.add({'type': 'tool_result', 'tool_use_id': u['id'], 'content': r});
      }
      msgs.add({'role': 'user', 'content': res});
      bump();
    }
    return '';
  }

  Future<void> ask(String q) async {
    if (coachBusy || q.trim().isEmpty) return;
    if (!signedIn) {
      say('المدرب الذكي محتاج حساب. ادخل بحسابك.');
      return;
    }
    coachBusy = true;
    chat.add(ChatMsg(true, q));
    final out = ChatMsg(false, 'بيفكّر…');
    chat.add(out);
    bump();
    try {
      final hist = <dynamic>[];
      final prior = chat.sublist(0, math.max(0, chat.length - 2));
      for (final m in (prior.length > 12 ? prior.sublist(prior.length - 12) : prior)) {
        hist.add({'role': m.me ? 'user' : 'assistant', 'content': m.text});
      }
      hist.add({'role': 'user', 'content': q});
      if (health.isEmpty && sendHealthToCoach) await loadHealth();
      final t = await coachCall(
          promptWithHealth(ctxText(), health, sendToCoach: sendHealthToCoach), hist, true);
      out.text = t.isEmpty ? 'تمام.' : t;
    } on ApiError catch (e) {
      out.text = aiErr(e);
    } catch (_) {
      out.text = 'حصلت مشكلة في المدرب، جرّب تاني.';
    }
    coachBusy = false;
    bump();
  }

  /// ملخص داتا الساعة (آخر ٧ أيام) — بيتحط في برومبت المدرب وبيتعرض في «حسابي».
  HealthSummary health = const HealthSummary([]);

  /// موافقة إرسال ملخص الساعة للمدرب. مقفولة افتراضيًا، والمزامنة والملخص المحلي شغالين برضه.
  bool sendHealthToCoach = kHealthSendDefault;

  Future<void> setSendHealthToCoach(bool v) async {
    sendHealthToCoach = v;
    bump();
    await sp.setBool(kHealthConsentKey, v);
  }

  Future<void> loadHealth({int days = 7}) async {
    if (!signedIn) return;
    try {
      final rows = await Api.get('health_samples', 'select=day,metric,value&order=day.desc&limit=${days * 8}');
      health = HealthSummary.fromRows(
          rows.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList());
      bump();
    } catch (_) {}
  }

  // ---------------- InBody report ----------------
  Map<String, dynamic>? get ib => (P['ib'] is Map) ? (P['ib'] as Map).cast<String, dynamic>() : null;

  /// The state right before the last InBody report was applied (before/after + revert).
  Map<String, dynamic>? get ibPrev => (P['ibPrev'] is Map) ? (P['ibPrev'] as Map).cast<String, dynamic>() : null;

  void revertIb() {
    final pv = ibPrev;
    if (pv == null) return;
    P['ib'] = pv['ib'];
    P['ibOff'] = pv['ibOff'] == true;
    if (pv['w'] != null) P['w'] = pv['w'];
    final wd = (pv['wd'] ?? '').toString();
    if (wd.isNotEmpty) {
      P['weights'] = ((P['weights'] as List?) ?? <dynamic>[])
          .whereType<Map>()
          .where((e) => e['d'] != wd)
          .map((e) => e.cast<String, dynamic>())
          .toList();
      P['ibs'] = ((P['ibs'] as List?) ?? <dynamic>[])
          .whereType<Map>()
          .where((e) => e['at'] != pv['at'])
          .map((e) => e.cast<String, dynamic>())
          .toList();
    }
    P['ibPrev'] = null;
    persist('p');
    bump();
  }
  bool get ibOn => ibNow(P) != null;

  void setIbOff(bool off) {
    P['ibOff'] = off;
    persist('p');
    bump();
  }

  /// Sends the report (base64 image or PDF) to the coach function and stores
  /// the numbers it reads. Returns the message to show under the upload button.
  Future<String> analyzeInbody(String b64, String mediaType) async {
    if (!signedIn) return 'تحليل التقرير محتاج تدخل بحسابك الأول.';
    if (coachBusy) return 'استنى المدرب يخلّص الأول.';
    coachBusy = true;
    bump();
    try {
      final pdf = mediaType == 'application/pdf';
      final blk = {
        'type': pdf ? 'document' : 'image',
        'source': {'type': 'base64', 'media_type': mediaType, 'data': b64}
      };
      const goalT = {
        'recomp': 'يخس دهون ويبني عضل مع بعض',
        'cut': 'تنشيف',
        'loss': 'خسارة وزن',
        'bulk': 'تضخيم',
      };
      final goal = goalT[P['goal']] ?? goalT['recomp'];
      final prompt = 'اقرا تقرير تحليل مكونات الجسم ده (InBody أو جهاز شبهه) وطلّع الأرقام بالظبط زي ما هي مكتوبة فيه. '
          'بيانات الشخص للمراجعة: ${P['sex'] == 'm' ? 'ذكر' : 'أنثى'}، ${P['age']} سنة، طوله ${P['h']} سم، هدفه: $goal.\n'
          'لو الصورة مش تقرير مكونات جسم أو مش مقرية، رجّع {"ok":false,"reason":"سبب قصير"}.\n'
          'غير كده رجّع JSON بس بالشكل ده:\n'
          '{"ok":true,"date":"YYYY-MM-DD أو null","height_cm":رقم,"age":رقم,"weight_kg":رقم,"body_fat_pct":رقم,"body_fat_kg":رقم,"ffm_kg":رقم,"smm_kg":رقم,"bmr_kcal":رقم,"visceral_fat":رقم,"water_kg":رقم,"minerals_kg":رقم,"inbody_score":رقم,"notes":["..."]}\n'
          'ffm_kg = Fat Free Mass أو Lean Body Mass. smm_kg = Skeletal Muscle Mass. أي رقم مش مكتوب في التقرير اكتبه null وما تخمّنش.\n'
          'notes: من 3 لـ 5 ملاحظات قصيرة بالعامية المصرية: رأيك في نسبة الدهون والعضل لسنه ونوعه، الدهون الحشوية، توازن الجسم لو مكتوب، وإيه أهم حاجة يركز عليها في الأكل والتمرين لهدفه. من غير تشخيص طبي.';
      final t = await coachCall(
        'أنت أخصائي تغذية رياضية بتقرا تقارير InBody وأجهزة تحليل مكونات الجسم بدقة. رد بـ JSON بس من غير أي كلام تاني.',
        [
          {
            'role': 'user',
            'content': [
              blk,
              {'type': 'text', 'text': prompt}
            ]
          }
        ],
        false,
      );
      final mm = RegExp(r'\{[\s\S]*\}').firstMatch(t);
      if (mm == null) return 'مقدرتش أقرا التقرير. صوّره كله وواضح من غير انعكاس نور وجرّب تاني.';
      Map<String, dynamic> r;
      try {
        r = jsonDecode(mm.group(0)!) as Map<String, dynamic>;
      } catch (_) {
        return 'مقدرتش أقرا التقرير. صوّره كله وواضح من غير انعكاس نور وجرّب تاني.';
      }
      if (r['ok'] == false) {
        final why = (r['reason'] ?? '').toString();
        return 'ده مش باين إنه تقرير InBody${why.isEmpty ? '' : ' ($why)'}. صوّر التقرير كله وواضح.';
      }
      double? numOr(Object? v, double lo, double hi) {
        if (v == null || v.toString().isEmpty) return null;
        final d = dbl(v);
        if (d < lo || d > hi) return null;
        return (d * 10).round() / 10;
      }

      final w = numOr(r['weight_kg'], 25, 350);
      final bf = numOr(r['body_fat_pct'], 2, 75);
      var lbm = numOr(r['ffm_kg'], 15, 200);
      if (lbm == null && w != null && bf != null) lbm = ((w * (1 - bf / 100)) * 10).round() / 10;
      if (w == null || (bf == null && lbm == null)) {
        return 'قريت التقرير بس مش لاقي الوزن أو نسبة الدهون فيه. اتأكد إن الجزء ده باين في الصورة.';
      }
      final tk = todayKey();
      final dd = (r['date'] ?? '').toString();
      final d = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dd) && dd.compareTo(tk) <= 0 ? dd : tk;
      final rec = <String, dynamic>{
        'd': d,
        'w': w,
        'bf': bf ?? (lbm == null ? null : ((1 - lbm / w) * 1000).round() / 10),
        'lbm': lbm,
        'smm': numOr(r['smm_kg'], 8, 120),
        'bmr': numOr(r['bmr_kcal'], 700, 4000),
        'vf': numOr(r['visceral_fat'], 1, 30),
        'score': numOr(r['inbody_score'], 10, 120),
        'h': numOr(r['height_cm'], 120, 230),
        'age': numOr(r['age'], 10, 100),
        'water': numOr(r['water_kg'], 5, 80),
        'minerals': numOr(r['minerals_kg'], 0.5, 12),
        'notes': ((r['notes'] as List?) ?? <dynamic>[])
            .map((x) => x.toString().length > 240 ? x.toString().substring(0, 240) : x.toString())
            .take(6)
            .toList(),
        'at': DateTime.now().millisecondsSinceEpoch,
      };
      final k0 = calc(P);
      P['ibPrev'] = {
        'ib': P['ib'],
        'ibOff': P['ibOff'],
        'w': P['w'],
        't': k0.t,
        'p': k0.p,
        'f': k0.f,
        'wd': d,
        'at': rec['at'],
      };
      final prev = ((P['ibs'] as List?) ?? <dynamic>[])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .where((e) => !(e['d'] == rec['d'] && dbl(e['w']) == w))
          .toList();
      P['ibs'] = [rec, ...prev].take(12).toList();
      P['ib'] = rec;
      P['ibOff'] = false;
      P['w'] = w;
      // the report is the source of truth for height and age too (not only when empty)
      if (rec['h'] != null) P['h'] = rec['h'];
      if (rec['age'] != null) P['age'] = rec['age'];
      final wl = ((P['weights'] as List?) ?? <dynamic>[])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .where((e) => e['d'] != d)
          .toList()
        ..add({'d': d, 'w': w})
        ..sort((a, b) => (a['d'] as String).compareTo(b['d'] as String));
      P['weights'] = wl.length > 120 ? wl.sublist(wl.length - 120) : wl;
      persist('p');
      bump();
      final k = calc(P);
      return 'تمام! حسبت من التقرير: ${fmt((k.t / 10).round() * 10)} سعرة، ${fmt(k.p)} جم بروتين، ${fmt(k.f)} جم دهون في اليوم، وخطة الأكل اتظبطت عليهم.';
    } on ApiError catch (e) {
      return aiErr(e);
    } catch (_) {
      return 'حصلت مشكلة وأنا بقرا التقرير، جرّب تاني.';
    } finally {
      coachBusy = false;
      bump();
    }
  }

  Future<String> aiFood(String q) async {
    if (!signedIn) return 'الحساب الذكي محتاج تدخل بحسابك.';
    try {
      final m = [
        {
          'role': 'user',
          'content': 'قدّر السعرات والبروتين للأكلة دي بمقاسات الأكل المصري المعتادة: "$q". رجّع JSON بالشكل {"name":"اسم قصير بالعربي","kcal":رقم,"protein":رقم}.'
        }
      ];
      final t = await coachCall('أنت أخصائي تغذية. رد بـ JSON بس من غير أي كلام تاني.', m, false);
      final mm = RegExp(r'\{[\s\S]*\}').firstMatch(t);
      if (mm == null) throw Exception('no json');
      final r = jsonDecode(mm.group(0)!) as Map<String, dynamic>;
      final name = (r['name'] as String? ?? '').isEmpty ? q : r['name'] as String;
      addFood(name, num_(r['kcal']), num_(r['protein']));
      return 'اتسجّلت: $name ≈ ${fmt(num_(r['kcal']))} سعرة و${fmt(num_(r['protein']))} جم بروتين (تقدير).';
    } on ApiError catch (e) {
      return aiErr(e);
    } catch (_) {
      return 'ما قدرتش أحسبها، جرّب توصفها بشكل تاني.';
    }
  }

  Future<void> loadSub() async {
    if (!signedIn) return;
    try {
      final d = await Api.fn('pay', {'action': 'status'});
      final sub = d['sub'] as Map?;
      final exp = (sub?['expires_at'] ?? '') as String;
      subText = (exp.isNotEmpty && exp.compareTo(DateTime.now().toUtc().toIso8601String()) > 0)
          ? 'انت مشترك Pro لحد ${exp.substring(0, 10)}.'
          : 'انت على الباقة المجانية: 5 رسايل للمدرب الذكي في اليوم.';
    } catch (_) {
      subText = 'مقدرتش أجيب حالة الاشتراك دلوقتي.';
    }
    bump();
  }

  // ---------------- theme + lang ----------------
  String themeMode = 'dark';

  Future<void> setLang(String m) async {
    Lang.en = m == 'en';
    await sp.setString('lang', m);
    bump();
    unawaited(loadSub2());
  }

  Future<void> setTheme(String m) async {
    themeMode = m;
    await sp.setString('theme', m);
    bump();
  }

  // ---------------- motivation ----------------
  String cheerText = '';
  bool cheerBig = false;
  // Which exercise card is open on the Today screen (index into cur['ex']).
  // Transient on purpose: never persisted, the same as OPENEX on the website.
  int? openEx;
  int qi = 0;
  Timer? _cheerTimer;
  Map<String, dynamic> site = {};
  void Function(String kind, String text, bool big, String voice)? onCheer;
  void Function(int ms)? onVibrate;
  void Function()? onRestStart;

  Future<void> loadSite() async {
    await Lang.load();
    try {
      site = jsonDecode(await rootBundle.loadString('assets/site.json')) as Map<String, dynamic>;
    } catch (_) {}
    final n = (site['QUOTES'] as List?)?.length ?? 1;
    qi = ((DateTime.now().millisecondsSinceEpoch / 86400000).floor() % n);
  }

  String quote() {
    final q = (site['QUOTES'] as List?) ?? [];
    return q.isEmpty ? '' : (q[qi % q.length] ?? '').toString();
  }

  void nextQuote() {
    final n = (site['QUOTES'] as List?)?.length ?? 1;
    qi = (qi + 1) % n;
    bump();
  }

  void cheer(String kind) {
    // كل نوع له قايمة جُمل خاصة بيه: CHEER للرجالة وCHEERF للستات،
    // وكده النص اللي بيتعرض هو نفسه اللي بيتشغّل صوته.
    final pools = (site[Lang.fem ? 'CHEERF' : 'CHEER'] ?? site['CHEER']) as Map?;
    final a = pools?[kind] as List?;
    if (a == null || a.isEmpty) return;
    cheerText = a[math.Random().nextInt(a.length)].toString();
    cheerBig = kind != 'set';
    onVibrate?.call(kind == 'set' ? 20 : 50);
    // ملف الصوت بيتختار حسب النوع: الصوت المؤنث في VOICEF، والذكر في VOICE.
    final vmap = (Lang.fem ? site['VOICEF'] : site['VOICE']) as Map?;
    final voice = (vmap?[cheerText] ?? '').toString();
    onCheer?.call(kind, cheerText, cheerBig, voice);
    bump();
    _cheerTimer?.cancel();
    _cheerTimer = Timer(const Duration(milliseconds: 2300), () {
      cheerText = '';
      bump();
    });
  }

  // ---------------- achievements + goals ----------------
  final List<({String t, String d})> achQ = [];
  bool achOpen = false;
  ({String t, String d})? achCur;

  void _grant(String id, String t, String d) {
    final a = (P['ach'] as List?) ?? <dynamic>[];
    if (a.whereType<Map>().any((x) => x['id'] == id)) return;
    final n = <dynamic>[
      {'id': id, 't': t, 'd': d, 'at': DateTime.now().millisecondsSinceEpoch},
      ...a.take(299),
    ];
    P['ach'] = n;
    achQ.add((t: t, d: d));
  }

  void showAch() {
    if (achOpen || achQ.isEmpty) return;
    achOpen = true;
    achCur = achQ.removeAt(0);
    bump();
  }

  void closeAch() {
    achOpen = false;
    achCur = null;
    bump();
    Timer(const Duration(milliseconds: 300), showAch);
  }

  double maxW(String en, List<Map<String, dynamic>> list) {
    var m = 0.0;
    for (final s in list) {
      for (final e in ((s['ex'] as List?) ?? []).whereType<Map>()) {
        if (e['en'] == en) {
          for (final x in ((e['sets'] as List?) ?? []).whereType<Map>()) {
            m = math.max(m, num_(x['w']));
          }
        }
      }
    }
    return m;
  }

  double curW() {
    final w = ((P['weights'] as List?) ?? []).whereType<Map>().toList();
    return w.isEmpty ? num_(P['w']) : num_(w.last['w']);
  }

  String goalText(Map g) {
    switch (g['type']) {
      case 'bw':
        return 'أوصل لوزن ${n1(num_(g['val']))} كجم';
      case 'lift':
        return 'أشيل ${n1(num_(g['val']))} كجم في ${g['ex']}';
      default:
        return 'أكمّل ${fmt(num_(g['val']))} جلسة';
    }
  }

  double goalProg(Map g) {
    final v = num_(g['val']);
    switch (g['type']) {
      case 'bw':
        final st = num_(g['start']);
        var span = (st - v).abs();
        if (span == 0) span = 1;
        final sign = (st - curW()).sign == (st - v).sign ? 1 : 0;
        return math.max(0.0, math.min(1.0, (st - curW()).abs() / span * sign));
      case 'lift':
        return math.min(1.0, maxW(g['ex'] as String, ses) / v);
      default:
        return math.min(1.0, ses.length / v);
    }
  }

  int weekNo() => ((DateTime.now().millisecondsSinceEpoch / 86400000).floor() + 4) ~/ 7;

  void checkAch(Map<String, dynamic>? newS) {
    final n = ses.length;
    if (newS != null) {
      if (n == 1) _grant('first', 'أول جلسة!', 'بدأت الرحلة. أول جلسة اتسجّلت، والجاية أسهل.');
      for (final m in [5, 10, 25, 50, 100, 200]) {
        if (n >= m) _grant('ses$m', '${fmt(m.toDouble())} جلسة!', 'كمّلت ${fmt(m.toDouble())} جلسة تمرين. الاستمرارية هي اللي بتفرق.');
      }
      final prev = ses.where((s) => !identical(s, newS)).toList();
      for (final e in ((newS['ex'] as List?) ?? []).whereType<Map>()) {
        if (e['t'] == 'k') continue;
        final en = e['en'] as String;
        final old = maxW(en, prev);
        final now = ((e['sets'] as List?) ?? []).whereType<Map>().map((x) => num_(x['w'])).fold(0.0, math.max);
        if (old > 0 && now > old) {
          _grant('pr:$en:$now', 'رقم جديد في ${e['ar']}!', 'شِلت ${n1(now)} كجم، أعلى من رقمك القديم ${n1(old)} كجم.');
        }
      }
      final cutoff = DateTime.now().millisecondsSinceEpoch - 6 * 86400000;
      if (ses.where((s) => num_(s['at']) > cutoff).length >= nDays()) {
        _grant('week${weekNo()}', 'أسبوع كامل!', 'عملت ${fmt(nDays().toDouble())} جلسات في أسبوع زي ما خططت. كده الجدول ماشي صح.');
      }
      final tv = ses.fold(0.0, (a, s) => a + num_(s['vol']));
      for (final m in [10000, 50000, 100000, 250000, 500000]) {
        if (tv >= m) _grant('vol$m', '${fmt(m.toDouble())} كجم!', 'إجمالي اللي شِلته في كل جلساتك وصل ${fmt(m.toDouble())} كجم.');
      }
    }
    final ws = ((P['weights'] as List?) ?? []).whereType<Map>().toList();
    if (ws.length > 1) {
      final lost = num_(ws.first['w']) - num_(ws.last['w']);
      for (final m in [2, 4, 6, 8, 10, 15, 20]) {
        if (lost >= m) _grant('lost$m', 'نزلت ${fmt(m.toDouble())} كجم!', 'وزنك نزل ${fmt(m.toDouble())} كجم من أول ما بدأت تسجّل.');
      }
    }
    for (final g in ((P['goals'] as List?) ?? []).whereType<Map>()) {
      if (num_(g['done']) > 0) continue;
      final v = num_(g['val']);
      bool ok;
      switch (g['type']) {
        case 'bw':
          ok = v < num_(g['start']) ? curW() <= v : curW() >= v;
          break;
        case 'lift':
          ok = maxW(g['ex'] as String, ses) >= v;
          break;
        default:
          ok = ses.length >= v;
      }
      if (ok) {
        g['done'] = DateTime.now().millisecondsSinceEpoch;
        _grant('goal:${g['id']}', 'حققت هدفك!', goalText(g) + '. حط هدف جديد وكمّل.');
      }
    }
    persist('p');
    bump();
    showAch();
  }

  void addGoal(String type, double v, String? ex) {
    if (!(v > 0)) return;
    final g = <String, dynamic>{
      'id': DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      'type': type,
      'val': v,
      'start': curW(),
      'set': DateTime.now().millisecondsSinceEpoch,
    };
    if (type == 'lift') g['ex'] = ex;
    final a = ((P['goals'] as List?) ?? <dynamic>[]).toList()..add(g);
    P['goals'] = a;
    checkAch(null);
  }

  void delGoal(int i) {
    final a = (P['goals'] as List?);
    if (a == null) return;
    final n = <dynamic>[];
    for (var x = 0; x < a.length; x++) {
      if (x != i) n.add(a[x]);
    }
    P['goals'] = n;
    persist('p');
    bump();
  }

  // ---------------- onboarding + tour ----------------
  int onb = -1;
  int tour = -1;
  String? tabReq;

  void maybeOnboard() {
    if ((P['onb'] as num?)?.toInt() == 0) onb = 0;
  }

  void finishOnb(bool withTour) {
    onb = -1;
    P['onb'] = 1;
    persist('p');
    bump();
    if (withTour) tour = 0;
  }

  void setPlanDays(int n) {
    const m = {1: 'd1', 2: 'd2', 3: 'ppl', 4: 'd4', 5: 'd5', 6: 'd6', 7: 'd7'};
    P['plan'] = m[n];
    P['idx'] = 0;
    newCur();
    persist('c');
    persist('p');
    bump();
  }

  void setGoalOnb(String g) {
    P['goal'] = g;
    if (g == 'loss' && nDays() == 3) {
      P['plan'] = 'loss';
      P['idx'] = 0;
      newCur();
      persist('c');
    }
    persist('p');
    bump();
  }

  // ---------------- password reset + pay ----------------
  bool subPro = false;
  String subExpires = '';
  String priceM = '99';
  String priceQ = '249';
  String priceY = '699';
  String priceYW = '799';

  /// السعر اللي بيتحوّل للباقة المختارة (المصدر: دالة pay على السيرفر).
  String priceFor(String p) => p == 'yearly' ? priceY : (p == 'quarterly' ? priceQ : priceM);

  /// اللغة المؤنثة للنصوص اللي بتكلّم المستخدمة بتتبع نفس إعداد النوع.
  void syncSex() {
    Lang.fem = (P['sex'] ?? 'm').toString() == 'f';
  }
  String fawryRef = '';
  String fawryAmt = '';
  String subMsg = '';

  /// [checking] = المستخدم دوس «دفعت؟ اتأكد»: لازم ياخد رد واضح مهما حصل.
  Future<void> loadSub2({bool checking = false}) async {
    if (!signedIn) {
      subMsg = Lang.en ? 'Sign in first so we can check the payment.' : 'لازم تدخل بحسابك الأول عشان نتأكد من الدفع.';
      bump();
      return;
    }
    if (checking) {
      subMsg = Lang.en ? 'Checking the payment…' : 'بنتأكد من الدفع…';
      bump();
    }
    try {
      final d = await Api.fn('pay', {'action': 'status'});
      final sub = d['sub'] as Map?;
      final exp = (sub?['expires_at'] ?? '') as String;
      subPro = exp.isNotEmpty && exp.compareTo(DateTime.now().toUtc().toIso8601String()) > 0;
      subExpires = exp.length >= 10 ? exp.substring(0, 10) : exp;
      final plans = d['plans'] as Map?;
      if (plans != null) {
        priceM = (plans['monthly'] ?? priceM).toString();
        if (plans['quarterly'] != null) priceQ = plans['quarterly'].toString();
        priceY = (plans['yearly'] ?? priceY).toString();
        if (plans['yearly_was'] != null) priceYW = plans['yearly_was'].toString();
      }
      final l = d['last'] as Map?;
      if (l != null && l['provider'] == 'fawry' && l['status'] == 'pending') {
        fawryRef = (l['provider_ref'] ?? '').toString();
        fawryAmt = (l['amount_egp'] ?? '').toString();
      } else {
        fawryRef = '';
      }
      subText = subPro
          ? 'انت مشترك Pro لحد $subExpires. تقدر تجدد قبلها والمدة بتتزوّد.'
          : 'انت على الباقة المجانية: 5 رسايل للمدرب الذكي في اليوم.';
      if (checking) {
        subMsg = subPro
            ? (Lang.en ? 'Your Pro is active. Enjoy the coach!' : 'اتفعّل اشتراكك Pro. استمتع بالمدرب!')
            : (Lang.en ? 'No payment confirmation yet. If you paid, wait a minute and try again.' : 'لسه ما وصلش تأكيد الدفع. لو دفعت، استنى دقيقة وجرّب تاني.');
      }
    } catch (_) {
      subText = 'مقدرتش أجيب حالة الاشتراك دلوقتي.';
      if (checking) {
        subMsg = Lang.en ? "Couldn't check the payment. Check the connection and try again." : 'مقدرتش أتأكد من الدفع دلوقتي. اتأكد من النت وجرّب تاني.';
      }
    }
    bump();
  }

  Future<String?> startPay(String method, String plan, String phone, void Function(String url) open) async {
    final ph = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (!RegExp(r'^01[0125]\d{8}$').hasMatch(ph)) {
      subMsg = 'اكتب رقم موبايل مصري صح (11 رقم يبدأ بـ 01).';
      bump();
      return null;
    }
    subMsg = 'لحظة…';
    bump();
    try {
      final d = await Api.fn('pay', {'method': method, 'plan': plan, 'phone': ph});
      final checkout = (d['checkout'] ?? '').toString();
      if (checkout.isNotEmpty) {
        subMsg = 'بنحوّلك لصفحة الدفع…';
        open(checkout);
      } else if ((d['fawryRef'] ?? '').toString().isNotEmpty) {
        fawryRef = d['fawryRef'].toString();
        fawryAmt = (d['amount'] ?? '').toString();
        subMsg = '';
      }
    } on ApiError catch (e) {
      final err = (e.json?['error'] ?? '').toString();
      subMsg = err.endsWith('not_configured') ? 'الدفع لسه مش متظبط في الإعدادات.' : 'حصلت مشكلة في بدء الدفع، جرّب تاني.';
    } catch (_) {
      subMsg = 'حصلت مشكلة في بدء الدفع، جرّب تاني.';
    }
    bump();
    return null;
  }

  Future<String> forgot(String email) async {
    try {
      await Api.recover(email.trim());
      return 'بعتنا لك إيميل تغيّر بيه الباسورد.';
    } catch (_) {
      return 'ما قدرتش أبعت الإيميل، جرّب تاني.';
    }
  }
}
