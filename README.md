
## versionCode rule (read this first)
The published APK on the site is **0.19.3, versionCode 30** (site build 31). Android refuses to
install a build whose versionCode is lower than the installed one, so **every future build must keep
versionCode above 30**. This tree is pinned to **0.24.0+40** (versionCode 40) for that reason.
If you bump the version, only go up: `pubspec.yaml` (`version:`), `lib/version.dart`
(`kAppVersion`, `kAppBuild`) and `test/health_manifest_test.dart` must all match.
# رفيق الحديد — تطبيق Flutter (v0.11)

نسخة Flutter مطابقة لتطبيق أندرويد الأصلي (Kotlin v0.11) لموقع https://rafiq-elhadid.app

- `lib/` كود التطبيق (نفس شاشات ووظايف نسخة Kotlin)
- `assets/` بيانات الموقع، الترجمة، الأصوات، الخطوط
- `android/` إعدادات أندرويد والأيقونة
- `test/` 32 اختبار

## البناء

البناء بيحصل أوتوماتيك على GitHub Actions عند كل push على `main`، والـAPK بيطلع كـartifact اسمه `rafiq-elhadid-release-apk`.

محليًا:

```bash
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
# build/app/outputs/flutter-apk/app-release.apk
```

مهم: `--split-per-abi` ممنوع هنا لأنه بيغيّر versionCode، والتطبيق لازم يفضل بنفس versionCode 11 عشان يتثبت فوق النسخة القديمة.

## التوقيع

الـAPK لازم يتوقّع بنفس شهادة نسخ Kotlin v0.6–v0.11 عشان يتثبت كتحديث.
الـkeystore مش موجود في الريبو أبدًا: بيتحط كـsecret اسمه `KEYSTORE_B64` (base64 للـkeystore) والـworkflow بيرجّعه مكانه قبل البناء.

تفاصيل المطابقة مع النسخة الأصلية في `parity.md`، وقائمة الميزات في `FEATURES.md`.
