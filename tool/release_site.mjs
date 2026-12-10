#!/usr/bin/env node
/**
 * نشر نسخة جديدة من الـAPK على الموقع.
 *
 * بيعمل حاجتين بس، وهما اللي بيخلّوا «آخر نسخة» موثوقة:
 *   1) بيحط الـAPK في الموقع باسم ثابت: download/rafiq-elhadid.apk
 *   2) بيكتب version.json (نفس الملف اللي التطبيق والموقع بيقروا منه)
 *
 * وقبل ما يكتب أي حاجة بيفحص صفحة الأدمن (tool/check_site_admin.mjs):
 * لو /admin أو /admin-en/ فقدوا Activate Pro أو Cancel Pro أو خانة المبلغ
 * أو اختيار Cash، النشر بيقف. وبنفس الفحص على الموقع الحقيقي مع --verify.
 *
 * الاستخدام:
 *   node tool/release_site.mjs --version 0.19.0 --build 19 \
 *        --apk build/app/outputs/flutter-apk/app-release.apk \
 *        --notes "تمرين من عندك|إشعار تحديث" [--site ../site-deploy] [--dry-run]
 *
 * --site أو متغير البيئة RAFIQ_SITE_DIR (افتراضي: ../site-deploy)
 * --build لازم يكون أكبر من اللي في version.json الحالي (إلا مع --force).
 */
import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, readFileSync, statSync, writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { runCheck } from './check_site_admin.mjs';

const argv = process.argv.slice(2);
const arg = (n, d = null) => {
  const i = argv.indexOf('--' + n);
  if (i < 0) return d;
  const v = argv[i + 1];
  return v && !v.startsWith('--') ? v : true;
};
const version = String(arg('version') || '').trim();
const build = Number(arg('build'));
const apk = arg('apk') ? resolve(String(arg('apk'))) : null;
const notes = String(arg('notes') || '').split('|').map(s => s.trim()).filter(Boolean);
const site = resolve(String(arg('site') || process.env.RAFIQ_SITE_DIR || '../site-deploy'));
const dry = !!arg('dry-run', false);
const force = !!arg('force', false);

const fail = m => { console.error('✖ ' + m); process.exit(1); };

if (!/^\d+\.\d+\.\d+$/.test(version)) fail('--version لازم يكون x.y.z (مثال 0.19.0)');
if (!Number.isInteger(build) || build <= 0) fail('--build لازم يكون رقم صحيح (versionCode)');
if (!apk || !existsSync(apk)) fail('--apk مش موجود: ' + apk);
if (!existsSync(site)) fail('مجلد الموقع مش موجود: ' + site);

// حارس صفحة الأدمن: مينفعش ننشر نسخة من غير أدوات البرو (حصلت مرتين، آخرها build 48).
if (!(await runCheck({ site }))) fail('صفحة الأدمن في مجلد الموقع ناقصة أدوات برو — وقفنا قبل النشر.');

const vfile = join(site, 'version.json');
let prev = null;
try { prev = JSON.parse(readFileSync(vfile, 'utf8')); } catch {}
const prevApk = prev && Number(prev.apk_build || prev.build);
if (prevApk && prevApk >= build && !force) {
  fail(`الـapk_build الجديد (${build}) مش أكبر من المنشور (${prevApk}). لو متأكد استخدم --force.`);
}

const buf = readFileSync(apk);
const sha256 = createHash('sha256').update(buf).digest('hex');
const size = statSync(apk).size;
const out = {
  app: 'rafiq-elhadid',
  // رقم نشر الموقع (بيزيد مع كل deploy). التطبيق مبيستخدمهوش في فحص التحديث.
  build: Number(arg('site-build') || (prev && prev.build) || build),
  // بيانات آخر APK: دي اللي التطبيق بيقارنها.
  apk_version: version,
  apk_build: build,
  apk_url: '/download/rafiq-elhadid.apk',
  latest: version,
  min: Number(arg('min') || (prev && prev.min) || 0),
  apk: '/download/rafiq-elhadid.apk',
  page: '/apk/',
  size,
  sha256,
  publishedAt: new Date().toISOString(),
  notes,
};

console.log(`نسخة ${version} · build ${build} · ${(size / 1048576).toFixed(1)} ميجا`);
console.log(`sha256 ${sha256}`);
console.log(`الموقع ${site}`);
if (dry) { console.log('(dry-run: مفيش حاجة اتكتبت)'); process.exit(0); }

mkdirSync(join(site, 'download'), { recursive: true });
copyFileSync(apk, join(site, 'download', 'rafiq-elhadid.apk'));
writeFileSync(vfile, JSON.stringify(out, null, 2) + '\n');
console.log('✔ اتكتب version.json واتحدث download/rafiq-elhadid.apk');
if (arg('verify')) {
  const base = String(arg('url') || 'https://rafiq-elhadid.app').replace(/\/+$/, '');
  console.log('… بتحقق من الموقع الحقيقي: ' + base);
  const live = await fetch(base + '/version.json?t=' + Date.now(), { headers: { 'Cache-Control': 'no-cache' } })
    .then(r => r.ok ? r.json() : Promise.reject(new Error('version.json HTTP ' + r.status)))
    .catch(e => fail('المانيفست مش متاح على الموقع: ' + e.message));
  if (Number(live.build) !== build || live.latest !== version)
    fail(`الموقع بيرد build ${live.build} / ${live.latest} — مش ${build} / ${version}. النشر مش مكتمل.`);
  const res = await fetch(base + live.apk + '?t=' + Date.now(), { headers: { 'Cache-Control': 'no-cache' } })
    .catch(e => fail('ملف الـAPK مش متاح: ' + e.message));
  if (!res.ok) fail('ملف الـAPK بيرد HTTP ' + res.status);
  const hash = createHash('sha256').update(Buffer.from(await res.arrayBuffer())).digest('hex');
  if (hash !== sha256) fail('sha256 للملف اللي على الموقع مش زي اللي عندنا. المانيفست بيشاور على ملف تاني.');
  console.log(`✔ اتأكدت: الموقع بيعلن ${version} (build ${build}) والملف اللي عليه هو نفسه (${(size / 1048576).toFixed(1)} ميجا، نفس الـsha256)`);
  if (!(await runCheck({ url: base }))) fail('صفحة الأدمن على الموقع الحقيقي ناقصة أدوات برو.');
}
console.log('الخطوة اللي بعدها: wrangler pages deploy ' + site + ' --project-name rafiq-alhadid --branch main');
