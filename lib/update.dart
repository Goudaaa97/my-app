/// فحص نسخة جديدة من الموقع، وتنزيلها وتثبيتها من جوه التطبيق.
///
/// المصدر الوحيد للحقيقة هو `https://rafiq-elhadid.app/version.json`
/// (بيتكتب مع كل نشرة، وفيه رقم build اللي بنقارن بيه).
/// المقارنة بالـbuild number (versionCode) مش بالاسم، عشان أي بناء
/// من أي مكان يبقى ترتيبه صح.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'installer.dart';
import 'version.dart';

/// هل النسخة الريموت أحدث من المثبتة؟
bool isNewer(int remoteBuild, int installedBuild) => remoteBuild > installedBuild;

class AppUpdate {
  final String latest;
  final int build;
  final int min;
  final Uri apk;
  final Uri page;
  final List<String> notes;
  final int? size;
  final String? sha256;
  final DateTime? publishedAt;

  const AppUpdate({
    required this.latest,
    required this.build,
    required this.min,
    required this.apk,
    required this.page,
    required this.notes,
    this.size,
    this.sha256,
    this.publishedAt,
  });

  /// تحديث إجباري لو النسخة المثبتة أقدم من الحد الأدنى المسموح.
  bool forcedFor(int installedBuild) => installedBuild < min;

  static AppUpdate? fromJson(Map<String, dynamic> j, Uri base) {
    // version.json فيه رقمين مختلفين:
    //   build     = رقم نشر الموقع (بيزيد مع كل deploy، للكاش والـsw)
    //   apk_build = رقم آخر APK اتنشر (versionCode)
    // التنبيه بيتقرر بـapk_build بس، عشان نشر الموقع ما يولّدش تنبيه وهمي.
    final latest = (j['apk_version'] ?? j['latest'] ?? '').toString();
    final build =
        int.tryParse('${j['apk_build']}') ?? int.tryParse('${j['build']}');
    if (latest.isEmpty || build == null) return null;
    Uri u(String? s, Uri fallback) =>
        (s == null || s.isEmpty) ? fallback : base.resolve(s);
    final notes = <String>[
      for (final n in (j['notes'] as List? ?? const [])) n.toString(),
    ];
    return AppUpdate(
      latest: latest,
      build: build,
      min: int.tryParse('${j['min']}') ?? 0,
      apk: u(j['apk_url']?.toString() ?? j['apk']?.toString(),
          base.resolve('/download/rafiq-elhadid.apk')),
      page: u(j['page']?.toString(), base.resolve('/apk/')),
      notes: notes,
      size: int.tryParse('${j['size']}'),
      sha256: j['sha256']?.toString(),
      publishedAt: DateTime.tryParse('${j['publishedAt']}'),
    );
  }
}

class UpdateChecker {
  /// رابط المانيفست. غيّره لو الدومين اتغيّر.
  static const String manifestUrl = 'https://rafiq-elhadid.app/version.json';

  /// ما نزعجش المستخدم أكتر من مرة كل مدة.
  static const Duration minGap = Duration(hours: 6);

  static const String _kCheckedAt = 'update_checked_at';
  static const String _kSkipped = 'update_skipped_build';

  /// قراءة المانيفست والمقارنة. مفيش أي واجهة هنا (سهل اختبارها).
  /// بترجع null لو مفيش تحديث أو لو الشبكة فشلت.
  static Future<AppUpdate?> fetchUpdate({
    int installedBuild = kAppBuild,
    String manifest = manifestUrl,
    http.Client? client,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final c = client ?? http.Client();
    try {
      final sep = manifest.contains('?') ? '&' : '?';
      final uri = Uri.parse('$manifest${sep}t=${DateTime.now().millisecondsSinceEpoch}');
      final res = await c.get(uri, headers: const {'Cache-Control': 'no-cache'}).timeout(timeout);
      if (res.statusCode != 200) return null;
      dynamic map;
      try {
        map = jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        map = jsonDecode(res.body); // سيرفر مبيرسلش UTF-8 صريح
      }
      if (map is! Map<String, dynamic>) return null;
      final info = AppUpdate.fromJson(map, uri);
      if (info == null) return null;
      return isNewer(info.build, installedBuild) ? info : null;
    } catch (_) {
      return null; // الشبكة وقعت أو الرد مش مفهوم: نسكت ونحاول بعدين
    } finally {
      if (client == null) c.close();
    }
  }

  /// رقم البناء المثبت: من نظام أندرويد لو عرفناه، وإلا الثابت في الكود.
  static Future<int> currentBuild({int fallback = kAppBuild}) async =>
      await ApkInstaller.installedBuild() ?? fallback;

  /// فحص هادي عند فتح التطبيق: بيحترم آخر فحص وآخر «بعدين».
  static Future<void> checkOnLaunch(BuildContext context,
      {int installedBuild = kAppBuild}) async {
    final ib = await currentBuild(fallback: installedBuild);
    final sp = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = sp.getInt(_kCheckedAt) ?? 0;
    if (now - last < minGap.inMilliseconds) return;
    final update = await fetchUpdate(installedBuild: ib);
    if (update == null) {
      await sp.setInt(_kCheckedAt, now);
      return;
    }
    if (!update.forcedFor(ib) && sp.getInt(_kSkipped) == update.build) {
      await sp.setInt(_kCheckedAt, now);
      return;
    }
    await sp.setInt(_kCheckedAt, now);
    if (!context.mounted) return;
    await showUpdateSheet(context, update, installedBuild: ib);
  }

  /// فحص يدوي من زرار «تحقق من التحديث»: بيتخطى مهلة الست ساعات
  /// وبيقول للمستخدم لو مفيش جديد.
  static Future<void> checkNow(BuildContext context,
      {int installedBuild = kAppBuild}) async {
    final ib = await currentBuild(fallback: installedBuild);
    final update = await fetchUpdate(installedBuild: ib);
    if (!context.mounted) return;
    if (update == null) {
      await _showUpToDate(context, ib);
      return;
    }
    await showUpdateSheet(context, update, installedBuild: ib);
  }

  static Future<void> _showUpToDate(BuildContext context, int installedBuild) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.of(ctx).padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('عندك آخر نسخة'),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('build $installedBuild',
                style: TextStyle(fontSize: 13, color: Theme.of(ctx).hintColor)),
            const SizedBox(height: 16),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('تمام'))),
          ],
        ),
      ),
    );
  }

  static Future<void> showUpdateSheet(BuildContext context, AppUpdate u,
      {int installedBuild = kAppBuild}) async {
    final forced = u.forcedFor(installedBuild);
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: !forced,
      enableDrag: !forced,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => UpdateSheet(u, installedBuild: installedBuild),
    );
  }
}

/// تنزيل الـAPK من الموقع مع نسبة التقدم، والتأكد من الـsha256.
class UpdateDownloader {
  static Future<File> download(
    AppUpdate u, {
    required void Function(int got, int total) onProgress,
    http.Client? client,
    Duration timeout = const Duration(minutes: 10),
  }) async {
    final c = client ?? http.Client();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/rafiq-update-${u.build}.apk');
    try {
      if (await f.exists()) await f.delete();
      final req = http.Request('GET', u.apk);
      req.headers['Cache-Control'] = 'no-cache';
      final res = await c.send(req).timeout(timeout);
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength ?? u.size ?? 0;
      final sink = f.openWrite();
      var got = 0;
      try {
        await for (final chunk in res.stream.timeout(timeout)) {
          sink.add(chunk);
          got += chunk.length;
          onProgress(got, total);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      if (total > 0 && got != total) {
        throw Exception('نزل $got من $total بايت');
      }
      return f;
    } catch (e) {
      try {
        if (await f.exists()) await f.delete();
      } catch (_) {}
      rethrow;
    } finally {
      if (client == null) c.close();
    }
  }

  /// مقارنة الملف اللي نزل بالـsha256 اللي في version.json.
  /// لو المانيفست مفيهوش sha256، بنعدّي (التوقيع نفسه بيتحقق منه أندرويد).
  static Future<bool> verifySha256(File f, String? want) async {
    final w = (want ?? '').trim().toLowerCase();
    if (w.isEmpty) return true;
    try {
      final got = (await sha256.bind(f.openRead()).first).toString().toLowerCase();
      return got == w;
    } catch (_) {
      return false;
    }
  }
}

enum _Stage { idle, downloading, verifying, installing, permission, done, failed }

/// شيت التحديث: بيحمّل الـAPK جوه التطبيق ويقفل على شاشة التثبيت.
class UpdateSheet extends StatefulWidget {
  final AppUpdate u;
  final int installedBuild;
  const UpdateSheet(this.u, {super.key, required this.installedBuild});

  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> {
  _Stage _s = _Stage.idle;
  int _got = 0;
  int _total = 0;
  String _err = '';
  File? _file;
  bool _busy = false;
  bool _cancelled = false;
  http.Client? _client;

  AppUpdate get u => widget.u;
  bool get _forced => u.forcedFor(widget.installedBuild);

  static String _mb(int b) => (b / 1048576).toStringAsFixed(1);

  @override
  void dispose() {
    try {
      _client?.close();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _start() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _cancelled = false;
      _s = _Stage.downloading;
      _got = 0;
      _total = u.size ?? 0;
      _err = '';
    });
    final c = http.Client();
    _client = c;
    try {
      final f = await UpdateDownloader.download(
        u,
        client: c,
        onProgress: (g, t) {
          if (!mounted) return;
          setState(() {
            _got = g;
            if (t > 0) _total = t;
          });
        },
      );
      _file = f;
      if (!mounted) return;
      setState(() => _s = _Stage.verifying);
      final ok = await UpdateDownloader.verifySha256(f, u.sha256);
      if (!ok) {
        try {
          await f.delete();
        } catch (_) {}
        _file = null;
        if (!mounted) return;
        setState(() {
          _s = _Stage.failed;
          _err = 'الملف اللي نزل مش سليم. جرّب تاني.';
        });
        return;
      }
      await _installNow();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (_cancelled) {
          _s = _Stage.idle;
        } else {
          _s = _Stage.failed;
          _err = 'التحميل وقف. اتأكد من النت وجرّب تاني.';
        }
      });
    } finally {
      try {
        c.close();
      } catch (_) {}
      if (identical(_client, c)) _client = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  void _cancel() {
    _cancelled = true;
    try {
      _client?.close();
    } catch (_) {}
  }

  Future<void> _installNow() async {
    final f = _file;
    if (f == null) return;
    if (!mounted) return;
    setState(() => _s = _Stage.installing);
    final r = await ApkInstaller.install(f.path);
    if (!mounted) return;
    setState(() {
      if (r == 'installed') {
        _s = _Stage.done;
      } else if (r == 'permission') {
        _s = _Stage.permission;
      } else {
        _s = _Stage.failed;
        _err = 'مقدرتش أفتح شاشة التثبيت. تقدر تنزّل النسخة من الموقع.';
      }
    });
  }

  Future<void> _openSite() async {
    try {
      await launchUrl(u.page, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _progress() {
    final v = _total > 0 ? (_got / _total).clamp(0.0, 1.0) : null;
    final pct = v == null ? '' : ' · ${(v * 100).round()}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: v, minHeight: 10),
        ),
        const SizedBox(height: 8),
        Text(
          tr(_total > 0 ? '${_mb(_got)} من ${_mb(_total)} ميجا$pct' : '${_mb(_got)} ميجا'),
          style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hint = TextStyle(fontSize: 13, color: Theme.of(context).hintColor);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.of(context).padding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('فيه نسخة جديدة ${u.latest}'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(tr('عندك build ${widget.installedBuild} · الجديدة build ${u.build}'),
              style: hint),
          if (u.notes.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final n in u.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(tr('• $n')),
              ),
          ],
          const SizedBox(height: 16),
          if (_s == _Stage.idle) ...[
            FilledButton(
              onPressed: _busy ? null : _start,
              child: Text(tr('حدّث دلوقتي')),
            ),
            const SizedBox(height: 6),
            Text(tr('التطبيق هينزّل النسخة الجديدة لوحده، وفي الآخر شاشة التثبيت '
                'بتطلعلك تدوس «تثبيت» مرة واحدة.'), style: hint),
            const SizedBox(height: 6),
            TextButton(onPressed: _openSite, child: Text(tr('أو حمّل من الموقع'))),
            if (!_forced)
              TextButton(
                onPressed: () async {
                  final sp = await SharedPreferences.getInstance();
                  await sp.setInt(UpdateChecker._kSkipped, u.build);
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(tr('بعدين')),
              ),
          ],
          if (_s == _Stage.downloading) ...[
            _progress(),
            const SizedBox(height: 10),
            TextButton(onPressed: _cancel, child: Text(tr('إلغاء التحميل'))),
          ],
          if (_s == _Stage.verifying)
            Row(children: [
              const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('بنتأكد من الملف…'), style: hint)),
            ]),
          if (_s == _Stage.installing)
            Row(children: [
              const SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('بنجهّز شاشة التثبيت…'), style: hint)),
            ]),
          if (_s == _Stage.permission) ...[
            Text(tr('محتاجين إذن مرة واحدة بس: التطبيق لازم يكون مسموح له '
                'يثبّت تطبيقات. دوس «افتح الإعدادات» وفعّل السماح، وبعدها ارجع '
                'دوس «كمّل التثبيت».')),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ApkInstaller.openInstallSettings(),
              child: Text(tr('افتح الإعدادات')),
            ),
            const SizedBox(height: 6),
            FilledButton.tonal(
              onPressed: _busy ? null : _installNow,
              child: Text(tr('كمّل التثبيت')),
            ),
          ],
          if (_s == _Stage.done) ...[
            Text(tr('شاشة التثبيت اتفتحت. دوس «تثبيت» وخلاص. '
                'بياناتك وحسابك هيفضلوا زي ما هما.')),
            const SizedBox(height: 12),
            TextButton(
                onPressed: () => Navigator.pop(context), child: Text(tr('تمام'))),
          ],
          if (_s == _Stage.failed) ...[
            Text(tr(_err)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _start, child: Text(tr('جرّب تاني'))),
            const SizedBox(height: 6),
            TextButton(onPressed: _openSite, child: Text(tr('حمّل من الموقع'))),
          ],
        ],
      ),
    );
  }
}
