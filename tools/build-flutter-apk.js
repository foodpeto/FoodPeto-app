#!/usr/bin/env node
// Builds the Flutter FoodPeto app (mobile/) as a signed release APK and publishes it to downloads/,
// using the same releases.json format as tools/build-apk.js — so installed FoodPeto apps offer the update.
//
//   node tools/build-flutter-apk.js                         → next version, notes "Bug fixes and improvements"
//   node tools/build-flutter-apk.js --version 2.0.0 --notes "All-new app|One login for pet parents and partners"
//   node tools/build-flutter-apk.js --server https://app.foodpeto.com   → server baked into the app (default: android/build.json)
//   node tools/build-flutter-apk.js --min 3                  → everyone below build 3 must update
//   node tools/build-flutter-apk.js --migrate-partners       → also offer this APK to the old "FoodPeto Partner" app
//
// Signing: mobile/android/app/build.gradle.kts reads android/foodpeto-release.jks + android/keystore.json (same key as
// the old APKs), and the app id is com.foodpeto.customer — so the existing customer app upgrades in place.
// --migrate-partners points the old partner app (com.foodpeto.partner) at this APK: it downloads and installs the new
// FoodPeto app next to it; partners then log in with the "Delivery partner" toggle and can uninstall the old app.
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const ROOT = path.join(__dirname, '..');
const MOBILE = path.join(ROOT, 'mobile');
const OUT = path.join(ROOT, 'downloads');
const argv = process.argv.slice(2);
const arg = (k, d) => { const i = argv.indexOf('--' + k); return i >= 0 ? argv[i + 1] : d; };
const flag = (k) => argv.includes('--' + k);
const fail = (m) => { console.error('\n✖ ' + m + '\n'); process.exit(1); };

if (!fs.existsSync(path.join(ROOT, 'android', 'foodpeto-release.jks'))) fail('android/foodpeto-release.jks not found — the APK must be signed with the existing FoodPeto key.');
const cfgFile = path.join(ROOT, 'android', 'build.json');
const cfg = fs.existsSync(cfgFile) ? JSON.parse(fs.readFileSync(cfgFile, 'utf8')) : {};
const server = (arg('server') || cfg.server || '').replace(/\/$/, '');
if (!server) fail('No server address. Pass --server http://<pc-ip>:5173 (or run tools/build-apk.js once to create android/build.json).');

const relFile = path.join(OUT, 'releases.json');
const releases = fs.existsSync(relFile) ? JSON.parse(fs.readFileSync(relFile, 'utf8')) : {};
const prev = releases.customer;
const bump = (v) => { const p = v.split('.').map(Number); p[2] = (p[2] || 0) + 1; return p.join('.'); };
// Must be higher than every build installed today (customer and, with --migrate-partners, partner).
const floor = Math.max(prev ? prev.versionCode : 0, flag('migrate-partners') && releases.partner ? releases.partner.versionCode : 0, 2);
const versionCode = arg('code') ? +arg('code') : floor + 1;
const versionName = arg('version') || (prev && prev.versionName.startsWith('2.') ? bump(prev.versionName) : '2.0.0');
const notes = (arg('notes', '') || '').split('|').map((s) => s.trim()).filter(Boolean);

console.log(`\n📦 FoodPeto (Flutter) v${versionName} (build ${versionCode}) · server ${server}\n`);
const flutter = process.platform === 'win32' ? 'flutter.bat' : 'flutter';
try {
  execSync(`${flutter} build apk --release --build-name ${versionName} --build-number ${versionCode} --dart-define=API_BASE=${server} --dart-define=APP_FLAVOR=customer`, { cwd: MOBILE, stdio: 'inherit' });
} catch (e) { fail('flutter build apk failed (see the output above).'); }

const built = path.join(MOBILE, 'build', 'app', 'outputs', 'flutter-apk', 'app-release.apk');
if (!fs.existsSync(built)) fail('Built APK not found at ' + path.relative(ROOT, built));
fs.mkdirSync(OUT, { recursive: true });
const file = `foodpeto-${versionName}.apk`;
fs.copyFileSync(built, path.join(OUT, file));
const sizeMB = +(fs.statSync(path.join(OUT, file)).size / 1048576).toFixed(2);
const entry = { versionCode, versionName, url: `/downloads/${file}`, sizeMB, notes: notes.length ? notes : ['Bug fixes and improvements'],
  minVersionCode: arg('min') ? +arg('min') : (prev ? prev.minVersionCode || 0 : 0), package: 'com.foodpeto.customer', server, builtAt: new Date().toISOString() };
releases.customer = entry;
if (flag('migrate-partners')) {
  releases.partner = { ...entry, notes: ['FoodPeto Partner is now part of the FoodPeto app — log in as "Delivery partner"', ...entry.notes],
    minVersionCode: arg('min') ? +arg('min') : (releases.partner ? releases.partner.minVersionCode || 0 : 0) };
}
fs.writeFileSync(relFile, JSON.stringify(releases, null, 2));

// download page at /downloads/ — one app now
const r = releases.customer;
fs.writeFileSync(path.join(OUT, 'index.html'), `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Get the FoodPeto app</title><link rel="icon" href="../shared/favicon.svg">
<style>body{font-family:system-ui,sans-serif;background:#F5F2E4;color:#26231D;margin:0;padding:32px 16px}main{max-width:460px;margin:0 auto}h1{font-family:Georgia,serif;font-size:30px;margin:0 0 6px}p{color:#5B5A52}
.card{display:flex;align-items:center;gap:14px;background:#fff;border:1px solid #E1DEC7;border-radius:18px;padding:14px;margin-top:12px;text-decoration:none;color:inherit}.ic{width:48px;height:48px;border-radius:14px;display:grid;place-items:center;font-size:24px}
.grow{flex:1;display:flex;flex-direction:column}small{color:#8C8A7E;margin-top:2px}.btn{background:#3D5C3A;color:#fff;border-radius:99px;padding:9px 14px;font-weight:800;font-size:14px}ol{color:#5B5A52;line-height:1.7;padding-left:20px}</style></head>
<body><main><h1>Get the FoodPeto app</h1><p>One app for pet parents and delivery partners. 🐾</p><a class="card" href="${r.url}"><span class="ic" style="background:#3D5C3A">🐾</span><span class="grow"><b>FoodPeto</b><small>Version ${r.versionName} · ${r.sizeMB} MB · Android 8+</small></span><span class="btn">Download</span></a>
<h3 style="margin-top:28px">How to install</h3><ol><li>Tap <b>Download</b> and open the file.</li><li>If Android asks, allow your browser to <b>install unknown apps</b>.</li><li>Tap <b>Install</b>, then log in as <b>Pet parent</b> or <b>Delivery partner</b>. Future updates are offered inside the app.</li></ol></main></body></html>`);

console.log(`\n✅ downloads/${file} (${sizeMB} MB) — releases.json updated${flag('migrate-partners') ? ' (customer + partner)' : ' (customer)'}.`);
console.log(`   Installed apps will offer the update. Download on a phone: ${server}/downloads/\n`);
