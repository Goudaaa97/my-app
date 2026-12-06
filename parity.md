# رفيق الحديد — Flutter port: parity checkpoint #7

آخر تحديث: 6 ديسمبر 2026، 8:25 ص (القاهرة).

**الاختبارات: `flutter test` = 32/32 ناجحة** (معادلة السعرات، معامل النشاط، ترحيل act القديم، buildPlan، نطاقات العدّات، حساب كالوري الكارديو، عدد أيام كل جدول، وكل تمارين الجداول موجودة في E).

## الهدف
إعادة بناء تطبيق أندرويد (Kotlin v0.11) بالكامل في Flutter، بنفس `applicationId` (`app.rafiq.elhadid`) ونفس رقم الإصدار (`0.11.0+11`)، ونفس الشكل والوظائف.

## اللي خلص (Dart، مفيها ولا error في dart analyze)

### lib/data.dart
- التمارين الـ19 (`E`) بالعربي والإنجليزي والكيو والبدائل.
- الجداول: d1, d2, ppl, full, loss, d4, d5, d6, d7 + PLAN_LABELS, PLAN_LABELS_FULL, DAYS_N.
- GOALS, JOBS, ACTS + actBase/actOf/gymDaysLabel/jobWithGym/actLabel.
- ensureJobGym (توافق مع `act` القديم: 1.375/1.55/1.725 → job+gym).
- range, calc (BMR/TDEE/سعرات/ماكروز), fmt, n1.
- الدايت: FQ (22 أكلة), BF, LU, SN, DN, buildPlan بنفس المعادلات.
- todayKey.
- Lang + tr من assets/en.json (exact + patterns + أرقام عربية).

### lib/api.dart
- Supabase: signin/signup/recover/user/get/upsert/insert/delete + functions coach & pay + refresh token + ApiError.

### lib/store.dart
- الحالة كلها: P, cur, ses, food, chat.
- loadAccount + دمج المحلي + unsavedP retry + maybeOnboard.
- signIn/signUp/signOut (flushSaves قبل الخروج).
- الحفظ المؤجل (p / c / f:day) + saveState + retrySave + flushNow.
- التمرين: newCur, chooseDay, toggleSet (بالتحقق), addSet, swapEx, setField, cardioField, notes, tmk, saveSession, suggest بكل قواعده.
- الأكل: foodToday, addFood, delFood, swapMeal.
- البروفايل: jobGym, setJobGym, setP, addWeight.
- المدرب: ctxText, setToday (tool), coachCall, ask, aiFood, aiErr.
- الاشتراك: loadSub, loadSub2, startPay, forgot.
- الثيم واللغة: themeMode, setTheme, setLang.
- التشجيع: loadSite, quote, nextQuote, cheer (+voice mapping).
- الإنجازات والأهداف: checkAch, _grant, showAch, closeAch, maxW, curW, goalText, goalProg, addGoal, delGoal.
- الأونبوردنج: onb, tour, tabReq, finishOnb, setPlanDays, setGoalOnb.
- Rest (مؤقت الراحة).

### lib/theme.dart
- ألوان الموقع: Red/Blue/Yel/Grn/Rack/DimTxt/PCol، DarkPal/LightPal، PalScope.
- خطوط Cairo + Plex (من نفس ملفات الموقع، متسجلة في pubspec تحت assets/fonts).
- مكوّنات: T/TC، Btn، GhostBtn، ChipBtn، Field، Lbl، SelectBox، Panel، BorderCard، Meter، Logo (Canvas)، BulletList، SectionTitle.

### lib/figure.dart
- HowFigure: رسمة التمرين المتحركة من نفس بيانات site.json (a/b/x/tool/front/lp) بنفس ألوان وأشكال الكوتلن.
- BarbellView: البار بالطارات وعدّاد "x من y".
- LineChart: نفس شارت الموقع (النقطة الأحدث على اليمين، متوسط متحرك اختياري، ليبل القيمة).

### lib/screens_today.dart
- TopBand (اسم اليوم، اللوجو، دوائر آخر 7 أيام).
- TodayTab كامل: كلمة النهارده + تبديل، البار، شريط التقدم، شرائح الأيام، كارت كل تمرين (الاسم العربي/الإنجليزي، البديل، العدّات، زر "إزاي يتلعب؟"، اقتراح المدرب بالخط العريض، آخر مرة، صفوف المجموعات بالوزن/العدّات/✓، + مجموعة، بدّل التمرين)، الكارديو، الملاحظات، حفظ الجلسة.
- _SetCheck: أنيميشن علامة ✓ (pop + رسم تدريجي) — دي واحدة من السبعة.
- HowSheet: شيت الرسم + العضلات + الجهاز + الخطوات + الأخطاء الشائعة + رابط يوتيوب (بيقرا assets/alts.json للبدائل).

### lib/screens_food.dart
- FoodTab: سعرات/بروتين النهارده بالمتر، اللي أكلته، القايمة السريعة (22 أكلة)، حساب أكلة بالكلام، خطة الأكل بالأربع وجبات + تسجيل/تبديل.
- LogTab: شارت تطور الوزن في تمرين، شارت وزن الجسم بالمتوسط، قائمة الجلسات القابلة للفتح، الإنجازات.

### lib/screens_coach.dart
- CoachTab: الأسئلة السريعة، المحادثة، مربع الكتابة.

## اللي لسه (بالترتيب)
1. تجربة فعلية على موبايل (أنا مش قادر أشغل إيمولاتور: مفيش KVM والرام 2 جيجا) — محتاج جودا يجرّب ويقول أي شاشة فيها مشكلة.
2. مراجعة الليبلز/النصوص: أي نص عربي لسه مش موجود في en.json هيفضل عربي لما اللغة إنجليزي (زي الكوتلن بالظبط).
3. أيقونة تكيفية (adaptive icon) لو جودا عايز شكل أنضف على أندرويد 8+؛ دلوقتي بنفس أيقونة النسخة القديمة.
4. توقيع الـrelease: الكود جاهز (يقرا `android/key.properties`، ولو مش موجود بيرجع للdebug key)، بس الملف نفسه والkeystore مش في الzip. الخطوات كلها في `BUILD.md`.
5. اختبار على موبايل حقيقي (الwidget tests بتشتغل هنا وبتغطي الرسم، بس مش بتغطي الصوت/البصمة/الإشعارات الفعلية).

## اختبارات الواجهات (جديد)
`test/screens_test.dart` بيبني كل شاشة لوحدها ويتأكد إن مفيش استثناء:
- FoodTab، LogTab (حالة فاضية)، CoachTab، MeTab، AuthScreen، الأونبوردنج (3 صفحات + الضغط على التالي)،
  HowSheet لكل الـ19 تمرين (بيتأكد إن بيانات site.json/alts.json بتتقرا والرسم بيتعمل)، RestOverlay،
  شل التطبيق والتنقل بين التابات الخمسة، الوضع الفاتح، وضع الإنجليزي، والجولة ودايلوج الإنجاز.

### 3 باجات حقيقية اتلقطت بالاختبارات دي واتصلحت
1. `_SetCheck` و`_AchDialog` و`_HowFigure` كانوا `SingleTickerProviderStateMixin` مع أكتر من AnimationController → كان هيرمي استثناء أول ما الشاشة تفتح. اتحولوا لـ`TickerProviderStateMixin`.
2. `Row(crossAxisAlignment: stretch)` جوه أعمدة داخل ListView كان بيدي ارتفاع لانهائي (شريط الكارد البنفسجي/الأصفر، بانل الدفع، كارت الميزة في الأونبوردنج). اتلفّوا في `IntrinsicHeight`.
3. الشل (`Root`) كان من غير `Material` أب، فأي TextField كان هيرمي "No Material widget found". اتصلحت في `main.dart`.
4. `RestTimer` كان بيعمل `AudioPlayer` وهو بيتولد، وده بيفشل لو الplugin مش جاهز. بقى lazy (بيتعمل أول مرة تحتاج تصوّت بس).

### اختبارات التفاعل (`test/interaction_test.dart`)
- علامة ✓ من غير وزن/عدّات بتطلع تحذير ومش بتعلّم.
- علامة ✓ بالوزن والعدّات بتعلّم المجموعة وبتشغّل تايمر الراحة.
- تسجيل/حذف أكلة، تسجيل وزن الجسم (وبيرفض القيم برة النطاق)، إضافة/حذف هدف.
- تبديل الثيم واللغة، والضغط على أكلة من القايمة السريعة.
- إضافة مجموعة بتاخد وزن آخر مجموعة.

## اللي خلص في التشغيلة دي (بعد checkpoint #2)
- test/parity_test.dart: 10 اختبارات للمعادلات والجداول، كلها ناجحة.
- BUILD.md: خطوات البناء على الجهاز وعلى GitHub Actions (بما فيها الworkflow كامل) والتوقيع.
- android/app/build.gradle.kts: signingConfigs بيقرا key.properties، وfallback للdebug key.
- android/key.properties.example: نموذج (بدون أي قيم حقيقية).
- AndroidManifest: صلاحيات الإشعارات والاهتزاز والبصمة + receivers بتاعة الإشعارات + اسم التطبيق "رفيق الحديد".
- أيقونة التطبيق من النسخة القديمة + خلفية بداية داكنة.
- Rest timer مربوط بواجهة الراحة (onRestStart)، والتشجيع مربوط بالصوت والاهتزاز (wireEffects).
- lib/extras.dart: إشعار التمرين اليومي (flutter_local_notifications + timezone، بيتعاد جدولته بعد الريستارت)، تايمر الراحة بالواجهة (RestOverlay) بصوت واهتزاز، صوت التشجيع (audioplayers) من نفس ملفات assets/cheer، شاشة القفل بالبصمة (local_auth)، وبانلات الإعدادات (التنبيه/الراحة/الصوت/الاهتزاز/التشجيع/البصمة).
- lib/screens_me.dart: شاشة بياناتي كاملة (النوع/السن/الوزن/الطول، نوع الشغل + أيام الجيم، الهدف، الجدول، حالة الحفظ، الأرقام الأربعة بأنيميشن عدّ، وزن الجسم بالشارت، الأهداف، المظهر، اللغة، الاشتراك + الدفع بفودافون كاش وإنستا باي، خروج).
- lib/screens_auth.dart: تسجيل دخول/حساب جديد + تاريخ الميلاد + نسيت الباسورد، الأونبوردنج 3 صفحات، الجولة التعريفية، ودايلوج الإنجاز بالكونفيتي.
- lib/main.dart: الشل كامل (MaterialApp + PalScope + RTL/LTR + Auth/Lock/Root + 5 تابات بأنيميشن انتقال + أوفرلاي التحذير/التشجيع/الراحة + أونبوردنج/جولة/إنجاز + قفل تلقائي بعد 30 ثانية في الخلفية).
- الأيقونة: نفس ic_launcher من النسخة القديمة لكل الكثافات، واسم التطبيق "رفيق الحديد"، وخلفية البداية داكنة (#111214).
- الأنيميشن السبعة: علامة ✓ (pop + رسم تدريجي)، انتقال التابات (سلايد + فيد)، فقاعة التشجيع (سكيل + فيد)، شريط تقدم الجلسة، متر السعرات/البروتين، دايلوج الإنجاز (كونفيتي + سكيل)، وأرقام بتعدّ لفوق.

## البيلد
فشل على البوكس ده (2 جيجا رام، مفيش swap): 6 محاولات بإعدادات مختلفة (Xmx من 8G لحد 384m، workers.max=1، parallel=false، daemon=false، kotlin.incremental=false، debug و release، arm64 بس) وكلها انتهت بـ`Out of memory: Killed process (java)` أو `Gradle build daemon disappeared unexpectedly`. لازم يتبني على GitHub Actions أو على جهاز جودا.
`dart analyze` بيشتغل عادي (مفيش error في الملفات دي)، و`flutter pub get` بيشتغل.

## طريقة البناء على CI
- repo فيه المشروع، keystore كـbase64 secret،
- `flutter build apk --release --target-platform android-arm64 --split-per-abi`،
- رفع الـAPK كـartifact/release.
- التوقيع: نفس debug keystore بتاع النسخ السابقة (SHA-256 يبدأ بـe2aacf40) عشان التحديث يتركب فوق القديم.
