#!/usr/bin/env node
/**
 * حارس صفحة الأدمن: بيفشل لو أي صفحة أدمن فقدت أدوات التحكم في البرو.
 *
 * ليه؟ مرتين حصل نفس الحاجة: الـdeploy اتبنى من نسخة قديمة من admin.html،
 * فالصفحة الحية فقدت زرار Activate Pro وCancel Pro وخانة المبلغ واختيار Cash
 * من غير ما حد ياخد باله. السكربت ده بيقف في الطريق قبل النشر وبعده.
 *
 * الاستخدام:
 *   node tool/check_site_admin.mjs --site ../site-deploy
 *   node tool/check_site_admin.mjs --url https://rafiq-elhadid.app
 *   node tool/check_site_admin.mjs --site ../site-deploy --url https://rafiq-elhadid.app
 *
 * بيخرج بـ1 لو أي حاجة ناقصة، وبيقول بالظبط الناقص في أنهي صفحة.
 */
import { existsSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

/** الأدوات اللي لازم تفضل موجودة في صفحة الأدمن الإنجليزي. */
export const REQUIRED = [
  ['Cancel Pro', 'زرار إلغاء البرو للمستخدم'],
  ['Activate Pro', 'زرار تفعيل البرو'],
  ['Amount paid', 'خانة المبلغ المدفوع'],
  ['value="cash"', 'اختيار Cash في طرق الدفع'],
  ['Duration', 'اختيار المدة'],
];

/** نفس الحاجة بالعربي، لصفحة الأدمن العربي. */
export const REQUIRED_AR = [
  ['تفعيل', 'زرار التفعيل'],
  ['إلغاء', 'زرار الإلغاء'],
  ['كاش', 'اختيار الكاش'],
];

/** الصفحتين اللي بيخدموا /admin و/admin-en/. */
export const PAGES = [
  ['admin.html', '/admin'],
  ['admin-en/index.html', '/admin-en/'],
];

const AR_PAGE = 'admin-ar.html';

function missingIn(text, required) {
  return required.filter(([needle]) => !text.includes(needle));
}

/** بيرجع { errors: string[], warnings: string[] }. */
export function checkAdminHtml(html, pageLabel, required = REQUIRED) {
  const errors = [];
  const warnings = [];
  for (const [needle, label] of missingIn(html, required)) {
    errors.push(`${pageLabel}: ناقص ${label} («${needle}»)`);
  }
  return { errors, warnings };
}

/** بيفحص الملفات في مجلد الموقع قبل النشر. */
export function checkSiteDir(site) {
  const errors = [];
  const warnings = [];
  for (const [file, label] of PAGES) {
    const p = join(site, file);
    if (!existsSync(p)) {
      errors.push(`${label}: الملف ${file} مش موجود في ${site}`);
      continue;
    }
    const r = checkAdminHtml(readFileSync(p, 'utf8'), label);
    errors.push(...r.errors);
  }
  const ar = join(site, AR_PAGE);
  if (existsSync(ar)) {
    const r = checkAdminHtml(readFileSync(ar, 'utf8'), '/admin-ar', REQUIRED_AR);
    warnings.push(...r.errors.map(e => e + ' (صفحة عربي: تحذير بس)'));
  }
  return { errors, warnings };
}

/** بيفحص الصفحات الحية بعد النشر. */
export async function checkLive(base) {
  const errors = [];
  const warnings = [];
  const root = String(base).replace(/\/+$/, '');
  for (const [, label] of PAGES) {
    const url = root + label + '?admincheck=' + Date.now();
    let html;
    try {
      const res = await fetch(url, { headers: { 'Cache-Control': 'no-cache' }, redirect: 'follow' });
      if (!res.ok) { errors.push(`${label}: بيرد HTTP ${res.status}`); continue; }
      html = await res.text();
    } catch (e) {
      errors.push(`${label}: مش وصلت للصفحة (${e.message})`);
      continue;
    }
    const r = checkAdminHtml(html, label);
    errors.push(...r.errors);
  }
  const arUrl = root + '/admin-ar?admincheck=' + Date.now();
  try {
    const res = await fetch(arUrl, { redirect: 'follow' });
    if (res.ok) {
      const r = checkAdminHtml(await res.text(), '/admin-ar', REQUIRED_AR);
      warnings.push(...r.errors.map(e => e + ' (صفحة عربي: تحذير بس)'));
    }
  } catch {}
  return { errors, warnings };
}

function report({ errors, warnings }, where) {
  for (const w of warnings) console.warn('⚠ ' + w);
  if (errors.length) {
    console.error('✖ صفحة الأدمن ناقصة أدوات برو (' + where + '):');
    for (const e of errors) console.error('   - ' + e);
    return false;
  }
  console.log('✔ صفحة الأدمن فيها كل أدوات البرو (' + where + ')');
  return true;
}

/** نقطة الدخول للسكربت، بتتنادى كمان من tool/release_site.mjs. */
export async function runCheck({ site = null, url = null } = {}) {
  let ok = true;
  if (site) ok = report(checkSiteDir(resolve(site)), 'الملفات: ' + resolve(site)) && ok;
  if (url) ok = report(await checkLive(url), 'الموقع: ' + url) && ok;
  if (!site && !url) {
    console.error('✖ حدد --site أو --url');
    return false;
  }
  return ok;
}

const isMain = process.argv[1] && resolve(process.argv[1]) === resolve(fileURLToPath(import.meta.url));
if (isMain) {
  const argv = process.argv.slice(2);
  const arg = n => {
    const i = argv.indexOf('--' + n);
    return i < 0 ? null : argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : true;
  };
  const site = arg('site') || process.env.RAFIQ_SITE_DIR || null;
  const url = arg('url') || null;
  const ok = await runCheck({ site, url });
  process.exit(ok ? 0 : 1);
}
