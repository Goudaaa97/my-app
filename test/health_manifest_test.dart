import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// فحص تصريحات Health Connect في المانيفست وإعدادات البناء.
/// الملفات بتتقرا من جذر المشروع (flutter test بيشتغل من هناك).
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();
  final pubspec = File('pubspec.yaml').readAsStringSync();

  group('صلاحيات Health Connect', () {
    test('READ_STEPS موجودة', () {
      expect(manifest.contains('android.permission.health.READ_STEPS'), isTrue);
    });
    test('READ_HEART_RATE موجودة', () {
      expect(manifest.contains('android.permission.health.READ_HEART_RATE'), isTrue);
    });
    test('READ_SLEEP موجودة', () {
      expect(manifest.contains('android.permission.health.READ_SLEEP'), isTrue);
    });
    test('READ_WEIGHT موجودة', () {
      expect(manifest.contains('android.permission.health.READ_WEIGHT'), isTrue);
    });
    test('READ_ACTIVE_CALORIES_BURNED موجودة', () {
      expect(manifest.contains('android.permission.health.READ_ACTIVE_CALORIES_BURNED'), isTrue);
    });
    test('مفيش أي صلاحية ضغط دم', () {
      expect(manifest.contains('BLOOD_PRESSURE'), isFalse);
    });
    test('مفيش صلاحية كتابة في Health Connect', () {
      expect(manifest.contains('android.permission.health.WRITE_'), isFalse);
    });
    test('عدد صلاحيات health بالظبط ٥', () {
      final n = RegExp(r'android\.permission\.health\.READ_[A-Z_]+').allMatches(manifest).length;
      expect(n, 5);
    });
  });

  group('شاشة التبرير وربط Health Connect', () {
    test('activity-alias بتاع الصلاحيات موجود', () {
      expect(manifest.contains('ViewPermissionUsageActivity'), isTrue);
    });
    test('أكشن VIEW_PERMISSION_USAGE موجود', () {
      expect(manifest.contains('android.intent.action.VIEW_PERMISSION_USAGE'), isTrue);
    });
    test('كاتيجوري HEALTH_PERMISSIONS موجود', () {
      expect(manifest.contains('android.intent.category.HEALTH_PERMISSIONS'), isTrue);
    });
    test('صلاحية START_VIEW_PERMISSION_USAGE متحددة', () {
      expect(manifest.contains('android.permission.START_VIEW_PERMISSION_USAGE'), isTrue);
    });
    test('query على باكدج Health Connect', () {
      expect(manifest.contains('com.google.android.apps.healthdata'), isTrue);
    });
    test('applicationId ما اتغيّرش', () {
      expect(gradle.contains('applicationId = "app.rafiq.elhadid"'), isTrue);
    });
  });

  group('إعدادات البناء', () {
    test('compileSdk = 37', () {
      expect(gradle.contains('compileSdk = 37'), isTrue);
    });
    test('targetSdk = 36', () {
      expect(gradle.contains('targetSdk = 36'), isTrue);
    });
    test('minSdk = 26 (شرط باكدج health)', () {
      expect(gradle.contains('minSdk = 26'), isTrue);
    });
    test('مفيش minSdk 24 قديم', () {
      expect(gradle.contains('minSdk = 24'), isFalse);
    });
    test('باكدج health موجود في pubspec', () {
      expect(RegExp(r'^\s+health:\s+\^14\.', multiLine: true).hasMatch(pubspec), isTrue);
    });
    test('النسخة في pubspec وفي lib/version.dart واحدة', () {
      final v = File('lib/version.dart').readAsStringSync();
      final name = RegExp(r"kAppVersion = '([^']+)'").firstMatch(v)?.group(1);
      final build = RegExp(r'kAppBuild = (\d+)').firstMatch(v)?.group(1);
      expect(name, isNotNull);
      expect(build, isNotNull);
      expect(pubspec.contains('version: $name+$build'), isTrue,
          reason: 'pubspec.yaml و lib/version.dart لازم يكونوا نفس النسخة');
    });
  });
}
