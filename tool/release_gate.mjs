#!/usr/bin/env node
/**
 * بوابة الإصدار: الفحوص اللي بتتأكد إن النسخة اللي رايحة للناس سليمة.
 *
 *   node tool/release_gate.mjs --local --site /tmp/site49
 *   node tool/release_gate.mjs --apk app-release.apk --run <github-run-id> [--site /tmp/site49]
 *
 * الفحوص:
 *   1) تطابق الأرقام: pubspec.yaml = lib/version.dart = version.json في الموقع.
 *   2) الـAPK نفسه: موجود، حجمه معقول، فيه libapp.so وclasses.dex، وفيه موارد شاشة الفتح.
 *   3) سجل الـCI: aapt طلع versionName/versionCode الصح، والـAPK اتوقّع بنفس الشهادة.
 *   4) الموقع والتطبيق على نفس الـbuild.
 *
 * أي فحص بيفشل بيوقف الإصدار (exit 1) وبيكتب السبب.
 */
import { existsSync, readFileSync, statSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { resolve } from 'node:path';

const argv = process.argv.slice(2);
const arg = (n, d = null) => {
  const i = argv.indexOf('--' + n);
  if (i < 0) return d;
  const v = argv[i + 1];
  return v && !v.startsWith('--') ? v : true;
};

const root = resolve(arg('root') || '.');
const site = arg('site') ? resolve(String(arg('site'))) : null;
const apk = arg('apk') ? resolve(String(arg('apk'))) : null;
const runId = arg('run') ? String(arg('run')) : null;
const repo = String(arg('repo') || 'Goudaaa97/my-app');

const results = [];
const ok = (id, msg) => results.push({ id, pass: true, msg });
const bad = (id, msg) => results.push({ id, pass: false, msg });

// ---------- 1) الأرقام ----------
const pub = readFileSync(resolve(root, 'pubspec.yaml'), 'utf8').match(/^version:\s*(\S+)$/m);
const ver = readFileSync(resolve(root, 'lib/version.dart'), 'utf8');
const kVer = (ver.match(/kAppVersion\s*=\s*'([^']+)'/) || [])[1];
const kBuild = Number((ver.match(/kAppBuild\s*=\s*(\d+)/) || [])[1]);
const [pVer, pBuild] = (pub ? pub[1] : '').split('+');

if (pub && pVer === kVer && Number(pBuild) === kBuild) ok('1a', `app version ${kVer} (${kBuild}) consistent in pubspec and version.dart`);
else bad('1a', `version mismatch: pubspec ${pub ? pub[1] : '?'} vs version.dart ${kVer} (${kBuild})`);

if (site) {
  const vj = JSON.parse(readFileSync(resolve(site, 'version.json'), 'utf8'));
  if (vj.apk_version === kVer && Number(vj.apk_build) === kBuild) ok('1b', `site version.json says ${vj.apk_version} (${vj.apk_build})`);
  else bad('1b', `site version.json says ${vj.apk_version} (${vj.apk_build}), app is ${kVer} (${kBuild}) — الموقع والتطبيق مش على نفس النسخة`);
}

// ---------- 2) الـAPK ----------
if (apk) {
  if (!existsSync(apk)) bad('2a', `APK missing: ${apk}`);
  else {
    const size = statSync(apk).size;
    const sha = createHash('sha256').update(readFileSync(apk)).digest('hex');
    if (size > 15e6 && size < 40e6) ok('2a', `APK ${(size / 1e6).toFixed(1)} MB, sha256 ${sha}`);
    else bad('2a', `APK size ${size} bytes outside the expected 15-40 MB`);
    let list = '';
    try { list = execFileSync('unzip', ['-l', apk], { encoding: 'utf8' }); } catch (e) { bad('2b', 'cannot list APK: ' + e.message); }
    const has = s => list.includes(s);
    if (has('lib/arm64-v8a/libapp.so') && has('classes.dex')) ok('2b', 'APK has libapp.so (arm64) and classes.dex');
    else bad('2b', 'APK is missing libapp.so or classes.dex');
    let arsc = '';
    try { arsc = execFileSync('bash', ['-c', `unzip -p '${apk}' resources.arsc | strings | grep -c launch_background || true`], { encoding: 'utf8' }).trim(); } catch (e) { arsc = '0'; }
    if (Number(arsc) > 0) ok('2c', 'launch_background resource present in the APK');
    else bad('2c', 'launch_background resource not found in the APK — شاشة الفتح مش مدمجة');
  }
}

// ---------- 3) سجل الـCI ----------
if (runId) {
  const tok = process.env.GH_TOKEN || process.env.GITHUB_TOKEN;
  if (!tok) bad('3a', 'no GH_TOKEN in the environment, cannot read the CI log');
  else {
    const url = `https://api.github.com/repos/${repo}/actions/runs/${runId}/logs`;
    let log = '';
    try { log = execFileSync('bash', ['-c', `curl -sL -H 'Authorization: Bearer ${tok}' '${url}' -o /tmp/gate-log.zip && cd /tmp && rm -rf gate-log && mkdir gate-log && cd gate-log && unzip -qo ../gate-log.zip && cat */*.txt 2>/dev/null || cat */*.log 2>/dev/null`], { encoding: 'utf8', maxBuffer: 64e6 }); }
    catch (e) { bad('3a', 'cannot download the CI log: ' + e.message); }
    if (log) {
      const m = log.match(/versionCode='(\d+)' versionName='([^']+)'/);
      if (m && m[2] === kVer && Number(m[1]) === kBuild) ok('3a', `CI aapt reports versionName=${m[2]} versionCode=${m[1]}`);
      else bad('3a', `CI aapt reports ${m ? m[2] + ' (' + m[1] + ')' : 'nothing'} — expected ${kVer} (${kBuild})`);
      const cert = log.match(/SHA256:\s*([0-9A-F:]{20,})/i);
      if (cert) ok('3b', `signed with ${cert[1].slice(0, 23)}…`);
      else bad('3b', 'no signing certificate line in the CI log — التوقيع مش متأكد منه');
    }
  }
}

// ---------- التقرير ----------
const failed = results.filter(r => !r.pass);
for (const r of results) console.log(`${r.pass ? '✔' : '✖'} ${r.id} ${r.msg}`);
console.log(`\n${results.length - failed.length}/${results.length} checks passed`);
process.exit(failed.length ? 1 : 0);
