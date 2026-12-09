import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// فحص ربط التحديث اللي جوه التطبيق: المانيفست، الـFileProvider، وقناة الطرفين.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final kt = File('android/app/src/main/kotlin/app/rafiq/elhadid/MainActivity.kt').readAsStringSync();
  final paths = File('android/app/src/main/res/xml/file_paths.xml').readAsStringSync();
  final dart = File('lib/installer.dart').readAsStringSync();

  group('تحديث من جوه التطبيق', () {
    test('صلاحية تثبيت التطبيقات موجودة', () {
      expect(manifest.contains('android.permission.REQUEST_INSTALL_PACKAGES'), isTrue);
    });
    test('الـFileProvider متسجل بنفس الاسم اللي الكود بيستخدمه', () {
      expect(manifest.contains('androidx.core.content.FileProvider'), isTrue);
      expect(manifest.contains(r'${applicationId}.fileprovider'), isTrue);
      expect(kt.contains(r'"$packageName.fileprovider"'), isTrue);
    });
    test('مسارات الملفات فيها الكاش', () {
      expect(paths.contains('<cache-path'), isTrue);
      expect(manifest.contains('@xml/file_paths'), isTrue);
    });
    test('قناة التحديث بنفس الاسم في الطرفين', () {
      expect(kt.contains('app.rafiq.elhadid/update'), isTrue);
      expect(dart.contains("MethodChannel('app.rafiq.elhadid/update')"), isTrue);
    });
    test('شاشة إعدادات التثبيت مفتوحة من الكوتلن', () {
      expect(kt.contains('ACTION_MANAGE_UNKNOWN_APP_SOURCES'), isTrue);
      expect(kt.contains('canRequestPackageInstalls'), isTrue);
    });
  });
}
