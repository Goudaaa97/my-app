# اللي لسه فاضل من فروق الموقع (بعد v0.12.0+12)

اتعمل خلاص في v0.13.0+13: قاعدة الأكل 196 أكلة + بحث، أرقامك القياسية (1RM/Epley)، الستريك، RIR في كارت التمرين + في برومبت المدرب، ومهمة الأسبوع (5 أنواع بتلف أسبوعيًا).

## الباقي
1. **تحليل InBody (Pro)** — رفع صورة/PDF لتقرير InBody → قراءة → نسبة دهون/عضل → Katch-McArdle. محتاج دالة المدرب تستقبل صورة (Supabase `coach`) — لازم تتأكد الأول إنها بتدعم vision قبل التنفيذ.
2. **"بيوجعني"** — تعليم تمرين إنه بيوجع → يتبدل ببديل مريح في كل الجداول.
3. **واجهة الموقع** — قائمة جانبية (drawer) بدل الشريط السفلي + هيدر مصغّر.

## ملاحظات
- مرجع الموقع: index.html محفوظ في /tmp/site/index.html (ممكن يتنزّل تاني بـ curl).
- بيانات الموقع: /data/foods.json, /data/en.json, /data/alts.json.
- بعد ما تخلص: bump لـ 0.13.0+13، flutter analyze + test، push على main، استنى الـworkflow، نزّل الـartifact، اتأكد من aapt/apksigner (package app.rafiq.elhadid / versionCode / شهادة e2aacf40…5d0838)، وارفع APK + `git archive` zip على فولدر الدرايف 1KgM3WmH7NtpuqcWnbhlsRX8rxHu7Kr5b.

## 0.14.0+14
- InBody: report upload (image or PDF) goes to the coach function as a base64
  image/document block, numbers are stored in `P.ib`/`P.ibs`, and calories switch
  to Katch-McArdle (protein and fat off lean mass). `P.ibOff` toggles back.
- "بيوجعني" / pause per exercise (`P.exs`): hurt swaps the lift for a comfortable
  alternative in every plan and in today's unstarted exercises; pause drops it.
- Add-to-today from the how-to sheet.
- Still not ported: drawer nav + mini header (app keeps bottom tabs).

## 0.15.0+15
- Library tab (التمارين) like the site: every lift and its alternatives, group
  chips, search over Arabic/English/muscles, badges for بيوجعني / موقوف / ملاحظة,
  a "removed" strip that restores them, and tap-to-open the how-to sheet.
- Nav is now the site's drawer (hamburger in the header) instead of bottom tabs.

## 0.16.0+16 — اللي جاهز في الكود ومستني البيلد
اتعمل في الريبو خلاص (مش مبني، قرار جودا: مفيش APK دلوقتي):
1. **الجرامات** — `assets/foods.json` بقى فيه `g` (الحصة الستاندرد بالجرام) و`pp` (لكل ١٠٠ جم) لكل الـ١٩٦ أكلة. لما تدوس على أكلة في البحث بتفتح خانة جرام متعبّية بالحصة الستاندرد؛ لو مسحتها بيسجّل الحصة الستاندرد زي ما هي. السعرات/البروتين/الكارب بتتحسب نسبيًا من الجرام.
2. **الكارب والجرام في دفتر الأكل** — كل سطر بيعرض «سعرة · بروتين · كارب · جم».
3. **InBody** — الشاشة موجودة من 0.14، محتاجة تتأكد على جهاز حقيقي بعد البيلد.

## لسه مش في التطبيق (فروق بينه وبين الموقع)
1. ~~«بدّل» لكل صنف~~ **اتعمل في 0.16.0**: كل سطر في خطة الوجبات جنبه «بدّل»، بيختار بديل من نفس الفئة (نشويات/فاكهة/بروتين/خضار/ألبان/دهون/حلويات) بسعرات قريبة ±١٨٪، وبيمنع التكرار، وبيحفظ في `P.itemSwaps` فبيفضل بعد إعادة التشغيل. المنطق نفسه اللي على الموقع (`fclass` + `swapItem` + `swapOf`).
2. ~~شاشة InBody قبل/بعد + «رجّع القديم»~~ **اتعمل في 0.16.0**: بعد رفع التقرير بيحفظ الحالة اللي قبله (`P.ibPrev`: السعرات والبروتين والوزن والتقرير القديم)، وبيوري «قبل / بعد» جوه كارت InBody مع زر «رجّع القديم» بيرجّع كل حاجة زي ما كانت (السعرات، الوزن، وقايمة التقارير).
3. **المدرب v2** — التطبيق بينادي نفس الدالة، فمش محتاج كود؛ بس لازم نتأكد إن الإصدار القديم المبني مش مثبّت على نسخة قديمة.

## 0.16.1+17 — باج الطول من تقرير InBody
- المشكلة: التقرير بيرجع الطول (height_cm)، والتطبيق كان بيستخدمه **بس لو خانة الطول فاضية**. فلو المستخدم عنده طول قديم في البروفايل، الطول مبيتغيّرش أبدًا.
- الإصلاح: التقرير بقى هو المصدر — `P.h` و`P.age` بيتحدّثوا من التقرير دايمًا، والـsnapshot (`P.ibPrev`) بيتحفظ قبلها فـ«رجّع القديم» بيرجّع الطول والسن كمان.
- زوّدنا استخراج السن والماء والمعادن في البرومبت، وكارت النتيجة بقى بيعرض الطول والسن وماء الجسم والمعادن، ولو التقرير مفيهوش طول بيظهر سطر بيقول كده.

## المرحلة ٠ — جاهزية Play (build config)
- `compileSdk = 37` صريح (باكدج health محتاجه في المرحلة ٢؛ Flutter 3.50 الافتراضي 36).
- `targetSdk = 36` — شرط جوجل بلاي للتطبيقات والتحديثات الجديدة من 31 أغسطس 2026.
- AGP 9.3.1 / Gradle 9.5.0 / Kotlin 2.4.20 — كله فوق الحد الأدنى اللي باكدج health بيطلبه (AGP 9.1 / Gradle 9.3.1).
- صفحة الخصوصية بقت لايف على https://rafiq-elhadid.app/privacy (عربي + إنجليزي، فيها Health Connect وحذف الحساب).
- ناقص للـPlay: حذف الحساب من داخل التطبيق نفسه (مطلوب من جوجل)، ونصوص المتجر وبيانات Data safety.
