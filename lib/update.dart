/// فحص نسخة جديدة من الموقع + شيت التحديث.
///
/// المصدر الوحيد للحقيقة هو `https://rafiq-elhadid.app/version.json`
/// (بيتكتب مع كل نشرة، وفيه رقم build اللي بنقارن بيه).
/// المقارنة بالـbuild number (versionCode) مش بالاسم، عشان أي بناء
/// من أي مكان يبقى ترتيبه صح.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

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

  /// فحص هادي عند فتح التطبيق: بيحترم آخر فحص وآخر «بعدين».
  /// نادِها من initState في الشاشة الرئيسية.
  static Future<void> checkOnLaunch(BuildContext context,
      {int installedBuild = kAppBuild}) async {
    final sp = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = sp.getInt(_kCheckedAt) ?? 0;
    if (now - last < minGap.inMilliseconds) return;
    final update = await fetchUpdate(installedBuild: installedBuild);
    if (update == null) {
      await sp.setInt(_kCheckedAt, now);
      return;
    }
    if (!update.forcedFor(installedBuild) && sp.getInt(_kSkipped) == update.build) {
      await sp.setInt(_kCheckedAt, now);
      return;
    }
    await sp.setInt(_kCheckedAt, now);
    if (!context.mounted) return;
    await showUpdateSheet(context, update, installedBuild: installedBuild);
  }

  static Future<void> showUpdateSheet(BuildContext context, AppUpdate u,
      {int installedBuild = kAppBuild}) async {
    final forced = u.forcedFor(installedBuild);
    await showModalBottomSheet<void>(
      context: context,
      isDismissible: !forced,
      enableDrag: !forced,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + MediaQuery.of(ctx).padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('فيه نسخة جديدة ${u.latest}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('عندك build $installedBuild · الجديدة build ${u.build}',
                style: TextStyle(fontSize: 13, color: Theme.of(ctx).hintColor)),
            if (u.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final n in u.notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• $n'),
                ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => launchUrl(u.page, mode: LaunchMode.externalApplication),
              child: const Text('حدّث دلوقتي'),
            ),
            if (!forced)
              TextButton(
                onPressed: () async {
                  final sp = await SharedPreferences.getInstance();
                  await sp.setInt(_kSkipped, u.build);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('بعدين'),
              ),
          ],
        ),
      ),
    );
  }
}
