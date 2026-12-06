# مراجعة الكود — إيه اللي كان غلط واتصلح

المراجعة اتعملت على `checkpoint6` وبعدها الإصلاحات اترمت على `checkpoint9` (أحدث نسخة
من الأجينت القديم، فيها 32 اختبار وإصلاحات إضافية للـnotifications). كل حاجة تحت اتأكدت
بأدوات حقيقية: Flutter 3.50.2 + Dart 3.14.2 في بيئة مراجعة منفصلة، و`flutter pub get`
و`flutter analyze` و`flutter test` اشتغلوا فعلاً على النسخة النهائية دي.
## نتيجة الفحص

```
flutter pub get     ✓
flutter analyze     ✓ 0 errors (67 info/warning، كلها تسمية/تنسيق)
flutter test        ✓ 32/32 نجحت
```

## عيوب كانت هتوقف البيلد على CI

1. **`android/app/build.gradle.kts`: بلوك `plugins {}` كان بعد أوامر تانية.**
   Gradle Kotlin DSL بيرفض أي statement قبل `plugins {}`، فالسكربت كله مش هيتجمّع
   (الخطأ: `only buildscript {}, pluginManagement {} and other plugins {} script blocks
   are allowed before plugins {} blocks`). اتصلح: قراءة `key.properties` بقت بعد البلوك.

2. **`android/gradle.properties` فيه `org.gradle.java.home=/home/sandbox/jdk-17...`.**
   مسار جهاز التطوير. على CI أو على موبايل جودا الملف ده بيكسر البيلد فورًا.
   اتشال، و`-Xmx` اتظبط لـ4 جيجا بدل 384 ميجا (كانت مضبوطة على بوكس 2 جيجا).

3. **`flutter_local_notifications` من غير core library desugaring.**
   البلجن محتاج `isCoreLibraryDesugaringEnabled = true` و
   `desugar_jdk_libs`، وإلا البيلد بيفشل بـ"Dependency requires core library desugaring".
   اتضافوا.

4. **`android/.gitignore` كان بيمنع `gradlew` و`gradle-wrapper.jar`.**
   يعني الريبو على GitHub هيطلع من غير الـwrapper. اتشالوا من الـignore عشان المشروع
   يبقى مكتفي بذاته.

5. **`minSdk`/`targetSdk` كانوا متغيرات Flutter.** اتثبّتوا على 24 و34 زي v0.11 بالظبط.

## عيوب كانت هتبان للمستخدم في التطبيق

6. **مفيش طلب صلاحية الإشعارات على أندرويد 13+.**
   التنبيه اليومي كان هيتسجّل ومش هيظهر أبدًا. اتضاف
   `requestNotificationsPermission()` قبل ما التنبيه يتفعّل، ورسالة لو الصلاحية مقفولة.

7. **`exactAllowWhileIdle` مع `SCHEDULE_EXACT_ALARM` من غير ما الصلاحية تتطلب.**
   على أندرويد 12+ `zonedSchedule` بيرمي استثناء والكود بيمسكه في صمت → مفيش تنبيه.
   اتحوّل لـ`inexactAllowWhileIdle` (نفس سلوك `setAndAllowWhileIdle` في الكوتلن)
   والصلاحية اتشالت من المانيفست.

8. **صوت نهاية الراحة كان بيشغّل `cheer_1.wav` (جملة تشجيع).**
   اتولد `assets/sfx/beep.wav` (نغمة إنذار) والراحة بقت تستخدمه.

9. **قفل البصمة مكانش بيشتغل عند فتح التطبيق.**
   `main()` كان بيقرأ فلاج البصمة قبل ما الـprefs تتحمّل، فالقفل بيفضل مقفول.
   اتضاف `await X.sp` قبل قراءة الحالة.

10. **اختيار «زي الجهاز» في المظهر كان بيرمي استثناء.**
    `MediaQuery.platformBrightnessOf(context)` كان بيتنادى فوق `MaterialApp` (مفيش
    MediaQuery هناك). اتغيّر لـ`platformBrightness` من `platformDispatcher`.

11. **أخطاء الدخول/التسجيل مكانتش بتظهر.**
    `Store.signIn` بيكتب الخطأ في `toast`، و`AuthScreen` مكانش بيقراه، فالزرار يفضل
    على «لحظة…» من غير سبب. اتضاف listener بيعرض الرسالة.

12. **التشجيع الصوتي كان بيشتغل مع كل ✓** بدل 35% زي الكوتلن. اتظبط.

13. **`dbl` معرّفة مرتين** (`data.dart` و`screens_me.dart`) — اتشالت المكررة.

## حاجة كانت ⛔ وبقت ✅ من غير جهاز

14. **أيقونة تكيفية**: `mipmap-anydpi-v26/ic_launcher.xml` + `ic_launcher_foreground.png`
    لكل الكثافات، خلفية `#F2B705`، ونفس البار بالأحمر والأزرق. الأيقونة القديمة لسه
    موجودة للأجهزة قبل أندرويد 8. اتشاف شكلها بالعين (قص دايرة + مربع) قبل التسليم.

15. **مسار البيلد على CI**: `ci/github-actions-android.yml` جاهز (workflow_dispatch بس،
    مش متفعّل) + `BUILD.md` فيه الأسرار والخطوات. الـYAML اتفحص إنه صالح.

## اللي لسه محتاج جهاز أو حساب

- **بناء الـAPK نفسه**: البوكس 2 جيجا رام، Gradle بيتقتل. لازم CI أو جهاز جودا.
- **التوقيع على CI**: محتاج `KEYSTORE_B64` (الملف اللي في فولدر الدرايف، اتأكدت إن
  شهادته `E2:AA:CF:40…` = نفس شهادة v0.6–v0.11) كـsecret.
- **التجربة على موبايل**: الإشعار، البصمة، الاهتزاز، والصوت — دول مش بيتأكدوا غير على جهاز.
