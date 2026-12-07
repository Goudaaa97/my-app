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
