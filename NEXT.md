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
