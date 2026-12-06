# بناء APK لرفيق الحديد (Flutter)

المشروع ده نسخة Flutter من تطبيق v0.11 (Kotlin). نفس `applicationId`
(`app.rafiq.elhadid`)، نفس `versionCode` (11) و`versionName` (0.11.0)، ونفس التوقيع،
عشان الـAPK يتركب فوق النسخة القديمة على الموبايل من غير ما يمسحها.

> البيلد مش بينفع على بوكس التطوير (2 جيجا رام، من غير swap — Gradle بيتقتل بـOOM).
> البيلد الرسمي بيحصل على GitHub Actions.

## GitHub Actions (الطريق الأساسي)

الـworkflow في `.github/workflows/android.yml`، بيشتغل عند كل push على `main` أو يدويًا
من تبويب Actions. بيعمل: `pub get` → `analyze` → `test` → `flutter build apk --release`
→ يرفع الـAPK كـartifact اسمه `rafiq-elhadid-release-apk`.

### السر المطلوب

| Secret | القيمة |
| --- | --- |
| `KEYSTORE_B64` | `base64 -w0 debug.keystore` (نفس الملف اللي في فولدر الدرايف) |

الـkeystore مش موجود في الريبو بأي شكل (`.gitignore` بيمنع `*.keystore` و`*.jks`
و`key.properties`). الـworkflow بيرجّع الملف من السر إلى `~/.android/debug.keystore`،
واللي هو المكان اللي الـrelease build بيستخدمه، فالتوقيع بيطلع بنفس شهادة
v0.6–v0.11: `SHA-256 = E2:AA:CF:40:9C:66:D1:A4:39:00:D6:36:9A:66:28:69:20:7B:48:A9:CB:F1:63:14:EC:EF:D2:FE:C3:5D:08:38`.

لو السر مش متظبط الـworkflow بيفشل بقصد بدل ما يطلع APK متوقّع بمفتاح عشوائي مش هيتثبت.

## بناء محلي (لو الجهاز فيه 8 جيجا رام على الأقل)

```bash
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
# build/app/outputs/flutter-apk/app-release.apk
```

- Flutter 3.50.x + JDK 17.
- ممنوع `--split-per-abi`: بيغيّر versionCode لـ1000×abi والتحديث مش هيتركب فوق v0.11.
- للتوقيع محليًا: `android/key.properties` (مش في الريبو):
  ```
  storeFile=/absolute/path/debug.keystore
  storePassword=android
  keyAlias=androiddebugkey
  keyPassword=android
  ```

قائمة الميزات: `FEATURES.md` · تفاصيل المطابقة: `parity.md` · المراجعة والإصلاحات: `REVIEW.md`
