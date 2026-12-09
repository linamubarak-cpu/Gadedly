// Browser test for the GitHub Pages build (web/pages/): builds it, serves it under /Gadedly/ like GitHub Pages does,
// and walks one visitor through the site: loader → website, shopping, the store's side, QR codes, Excel, uploads, reload.
// Usage: node tests/e2e-pages.js          (needs Playwright: npm i -D playwright && npx playwright install chromium)
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');
const { execFileSync } = require('child_process');
let chromium;
try { ({ chromium } = require('playwright')); } catch { console.error('Playwright is not installed. Run: npm i -D playwright && npx playwright install chromium'); process.exit(1); }
const LAUNCH = { args: ['--no-sandbox'], ...(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {}) };
const OUT = process.env.SHOTS || path.join(__dirname, 'screenshots');
const PORT = Number(process.env.PORT) || 4173;
const ROOT = '/Gadedly/';
const BASE = `http://localhost:${PORT}${ROOT.replace(/\/$/, '')}`;

const SITE = fs.mkdtempSync(path.join(os.tmpdir(), 'gadedly-pages-'));
execFileSync(process.execPath, [path.join(__dirname, '..', 'pages', 'build.js'), SITE], { stdio: 'inherit' });
fs.mkdirSync(OUT, { recursive: true });

// Static server that behaves like GitHub Pages: files only, under /Gadedly/, 404 for anything else
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.jpg': 'image/jpeg', '.json': 'application/json' };
const server = http.createServer((req, res) => {
  const p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  let file = p.startsWith(ROOT) ? path.join(SITE, path.normalize(p.slice(ROOT.length))) : null;
  if (file && fs.existsSync(file) && fs.statSync(file).isDirectory()) file = path.join(file, 'index.html');
  if (!file || !file.startsWith(SITE) || !fs.existsSync(file)) { res.writeHead(404, { 'Content-Type': 'text/html' }); return res.end('<h1>404</h1>'); }
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' });
  fs.createReadStream(file).pipe(res);
});

(async () => {
  await new Promise((r) => server.listen(PORT, r));
  const browser = await chromium.launch(LAUNCH);
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 860 }, acceptDownloads: true });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
  p.on('console', (m) => { if (m.type() === 'error' && !/fonts\./.test(m.text())) errors.push('CONSOLE ' + m.text()); });
  p.on('response', (r) => { if (r.status() >= 400 && !/fonts\./.test(r.url())) errors.push(`HTTP ${r.status()} ${r.url()}`); });
  const step = async (name, fn) => { try { await fn(); console.log('✓', name); } catch (e) { console.log('✗', name, '-', e.message.split('\n')[0]); errors.push('STEP ' + name); } };
  const go = async (h, sel) => { await p.goto(BASE + '/#' + h); if (sel) await p.waitForSelector(sel, { timeout: 10000 }); await p.waitForTimeout(600); };
  const signIn = async (email) => {
    await p.waitForLoadState('networkidle'); await p.evaluate(() => localStorage.removeItem('gadedly.token')); await p.goto(BASE + '/#/login'); await p.reload();
    await p.waitForSelector('[data-demo]'); await p.click(`[data-demo^="${email}"]`); await p.waitForFunction(() => !location.hash.startsWith('#/login')); await p.waitForTimeout(900);
  };
  const download = async (selector) => { const [dl] = await Promise.all([p.waitForEvent('download'), p.click(selector)]); const f = path.join(SITE, '..', dl.suggestedFilename()); await dl.saveAs(f); return [f, dl.suggestedFilename()]; };
  let orderId;

  await step('first visit: loader installs the service worker and opens the website', async () => {
    await p.goto(BASE + '/'); await p.waitForSelector('#get-started', { timeout: 15000 });
    if (!(await p.evaluate(() => !!navigator.serviceWorker.controller))) throw new Error('page is not controlled by the service worker');
    await p.screenshot({ path: OUT + '/pages-01-splash.png' }); await p.click('#get-started'); await p.waitForSelector('.hero h1'); await p.waitForTimeout(800);
    await p.screenshot({ path: OUT + '/pages-02-home.png' });
  });
  await step('stores and a store page load', async () => { await go('/stores', '.store-card'); await go('/store/raytex', '.store-banner'); });
  await step('customer signs in, adds fabric, pays', async () => {
    await signIn('customer@'); await go('/fabric/f01', '#add'); await p.click('#add'); await p.waitForTimeout(700);
    await go('/cart', '#co'); await p.fill('[name=card]', '4242424242424242'); await p.fill('[name=exp]', '1230'); await p.fill('[name=cvc]', '123');
    await p.click('#co button[type=submit]'); await p.waitForSelector('text=Track your order');
    orderId = await p.$eval('a.btn[href^="#/order/"]', (a) => a.getAttribute('href').split('/').pop()); console.log('   order', orderId);
  });
  await step('data survives a reload', async () => {
    await p.reload(); await go('/order/' + orderId, '.timeline');
    const ids = await p.evaluate(async () => (await API.get('api/orders')).orders.map((o) => o.id)); if (!ids.includes(orderId)) throw new Error('order missing after reload');
  });
  await step('QR code points at the live site and downloads as PNG and SVG', async () => {
    await go('/store/raytex', '.store-info [data-act="qr"]'); await p.click('.store-info [data-act="qr"]');
    await p.waitForFunction(() => document.querySelector('#qr-img')?.naturalWidth > 0);
    const link = await p.inputValue('#qr-link'); if (link !== BASE + '/#/store/raytex') throw new Error('link ' + link);
    const encoded = await p.evaluate(async () => decodeURI((await fetch('api/qr?path=' + encodeURIComponent('/#/store/raytex'))).headers.get('X-QR-Link')));
    if (encoded !== BASE + '/#/store/raytex') throw new Error('QR encodes ' + encoded);
    await p.screenshot({ path: OUT + '/pages-03-qr.png' });
    const [png, pngName] = await download('#qr-png'); if (!fs.readFileSync(png).subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) throw new Error('not a PNG');
    const [svg] = await download('#qr-svg'); if (!fs.readFileSync(svg, 'utf8').includes('<svg')) throw new Error('not an SVG');
    console.log('   downloaded', pngName, fs.statSync(png).size, 'bytes'); await p.keyboard.press('Escape');
  });
  await step('store owner confirms the order and assigns a craftsman', async () => {
    await signIn('raytex@'); await p.waitForSelector('.kpis');
    const id = await p.evaluate(async () => (await API.get('api/orders')).orders.find((o) => o.status === 0 && o.storeId === 'raytex')?.id);
    await go('/biz/order/' + (id || orderId), '.timeline');
    await p.click('[data-ord="advance"]'); await p.waitForTimeout(900); await p.selectOption('#assign', 'p1'); await p.click('[data-ord="assign"]'); await p.waitForTimeout(900);
    const status = await p.evaluate(async (oid) => (await API.get('api/orders/' + oid)).order.status, id || orderId); if (status !== 1) throw new Error('status ' + status);
  });
  await step('owner uploads a fabric photo and it is served back', async () => {
    const dataUrl = 'data:image/png;base64,' + fs.readFileSync(path.join(__dirname, '..', 'public', 'assets', 'brand', 'mark.png')).toString('base64');
    const img = await p.evaluate(async (d) => (await API.post('api/fabrics', { name: 'Test Upload Linen', price: 300, type: 'Linen blend', description: 'A test fabric uploaded in the browser build.', category: 'Linen', color: 'Beige', stock: 40, imageData: d })).fabric.image, dataUrl);
    const r = await p.evaluate(async (src) => { const x = await fetch(src); return [x.status, x.headers.get('content-type'), (await x.arrayBuffer()).byteLength]; }, img);
    if (r[0] !== 200 || r[1] !== 'image/png' || r[2] < 100) throw new Error('upload served as ' + r.join(' '));
  });
  await step('owner downloads the Excel export', async () => {
    await go('/biz/settings', '.dash-main'); const [f] = await download('a[href^="api/export.xlsx"]');
    if (fs.readFileSync(f).subarray(0, 2).toString() !== 'PK') throw new Error('not an xlsx (zip) file');
  });
  await step('admin overview and full export', async () => {
    await signIn('admin@'); await p.waitForSelector('.kpis'); await go('/biz/data', '.dash-main');
    const [f] = await download('a[href^="api/export.xlsx"] >> nth=0'); if (fs.readFileSync(f).subarray(0, 2).toString() !== 'PK') throw new Error('not an xlsx');
    await p.screenshot({ path: OUT + '/pages-04-admin.png' });
  });
  await step('a phone-sized screen has no sideways scrolling', async () => {
    const m = await ctx.newPage(); await m.setViewportSize({ width: 390, height: 844 }); await m.goto(BASE + '/#/store/texmar'); await m.waitForSelector('.store-banner'); await m.waitForTimeout(600);
    await m.screenshot({ path: OUT + '/pages-05-phone.png' }); const sx = await m.evaluate(() => document.documentElement.scrollWidth); if (sx > 392) throw new Error('overflow ' + sx); await m.close();
  });

  console.log('\nERRORS:', errors.length); errors.forEach((e) => console.log(' -', e));
  await browser.close(); server.close(); fs.rmSync(SITE, { recursive: true, force: true });
  process.exit(errors.length ? 1 : 0);
})();
