import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:elhadid/update.dart';

const _manifest = 'https://rafiq-elhadid.app/version.json';

const _h = {'content-type': 'application/json; charset=utf-8'};

String _body({int build = 19, String latest = '0.19.0', int min = 0}) => jsonEncode({
      // رقم نشر الموقع: بيتغيّر مع كل deploy، ومش المفروض يحرّك تنبيه التحديث.
      'latest': '0.18.0',
      'build': 26,
      'apk_version': latest,
      'apk_build': build,
      'min': min,
      'apk': '/download/rafiq-elhadid.apk',
      'page': '/apk/',
      'notes': ['تمرين من عندك'],
      'size': 24286393,
      'sha256': 'abc',
      'publishedAt': '2026-12-07T09:26:00+02:00',
    });

class SocketLikeError implements Exception {
  const SocketLikeError();
}

void main() {
  group('isNewer', () {
    test('أحدث', () => expect(isNewer(18, 15), isTrue));
    test('نفس النسخة', () => expect(isNewer(15, 15), isFalse));
    test('أقدم', () => expect(isNewer(15, 18), isFalse));
  });

  group('AppUpdate.fromJson', () {
    final base = Uri.parse(_manifest);
    test('بيقرا كل الحقول ويحوّل الروابط', () {
      final u = AppUpdate.fromJson(jsonDecode(_body()), base)!;
      expect(u.latest, '0.19.0');
      expect(u.build, 19);
      expect(u.apk.toString(), 'https://rafiq-elhadid.app/download/rafiq-elhadid.apk');
      expect(u.page.toString(), 'https://rafiq-elhadid.app/apk/');
      expect(u.notes.length, 1);
      expect(u.size, 24286393);
      expect(u.forcedFor(15), isFalse);
    });
    test('min بيخلي التحديث إجباري', () {
      final u = AppUpdate.fromJson(jsonDecode(_body(min: 20)), base)!;
      expect(u.forcedFor(15), isTrue);
      expect(u.forcedFor(20), isFalse);
    });
    test('رد ناقص بيرجع null', () {
      expect(AppUpdate.fromJson({'latest': '0.19.0'}, base), isNull);
      expect(AppUpdate.fromJson({'build': 19}, base), isNull);
    });
  });

  group('fetchUpdate', () {
    test('نشر الموقع لوحده مش تنبيه تحديث', () async {
      // build=26 (نشر الموقع) وapk_build=18 (آخر APK) والمثبت 18 => مفيش تنبيه.
      final c = MockClient((_) async => http.Response(_body(build: 18, latest: '0.18.0'), 200, headers: _h));
      expect(await UpdateChecker.fetchUpdate(installedBuild: 18, client: c), isNull);
    });

    test('نفس النسخة: مفيش تنبيه', () async {
      final c = MockClient((_) async => http.Response(_body(build: 18, latest: '0.18.0'), 200, headers: _h));
      expect(await UpdateChecker.fetchUpdate(installedBuild: 18, client: c), isNull);
    });

    test('نسخة أحدث: تنبيه', () async {
      final c = MockClient((_) async => http.Response(_body(), 200, headers: _h));
      final u = await UpdateChecker.fetchUpdate(installedBuild: 18, client: c);
      expect(u, isNotNull);
      expect(u!.build, 19);
      expect(u.latest, '0.19.0');
    });

    test('أوفلاين: مفيش تنبيه غلط', () async {
      final c = MockClient((_) async => throw const SocketLikeError());
      expect(await UpdateChecker.fetchUpdate(installedBuild: 18, client: c), isNull);
    });

    test('سيرفر بيرد خطأ: مفيش تنبيه', () async {
      final c = MockClient((_) async => http.Response('nope', 503));
      expect(await UpdateChecker.fetchUpdate(installedBuild: 18, client: c), isNull);
    });

    test('رد مش JSON: مفيش تنبيه', () async {
      final c = MockClient((_) async => http.Response('<html>oops</html>', 200, headers: _h));
      expect(await UpdateChecker.fetchUpdate(installedBuild: 18, client: c), isNull);
    });

    test('بيطلب المانيفست بكاش متعطّل', () async {
      late Uri seen;
      final c = MockClient((req) async {
        seen = req.url;
        return http.Response(_body(), 200, headers: _h);
      });
      await UpdateChecker.fetchUpdate(installedBuild: 18, client: c);
      expect(seen.host, 'rafiq-elhadid.app');
      expect(seen.queryParameters.containsKey('t'), isTrue);
    });
  });
}
