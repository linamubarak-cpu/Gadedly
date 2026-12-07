// Browser test for the Share & QR feature.
// Usage: BASE=http://localhost:3000 [EXPECT=<PUBLIC_URL the server was started with>] node tests/e2e-qr.js
const BASE = process.env.BASE || 'http://localhost:3000';
let chromium;
try { ({ chromium } = require('playwright')); } catch { console.error('Playwright is not installed. Run: npm i -D playwright && npx playwright install chromium'); process.exit(1); }
const LAUNCH = { args: ['--no-sandbox'], ...(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {}) };
const OUT = process.env.SHOTS || require('path').join(__dirname, 'screenshots');
const EXPECT = (process.env.EXPECT || BASE).replace(/\/+$/, '');
const TMP = require('os').tmpdir(); require('fs').mkdirSync(OUT, { recursive: true });
(async () => {
  const b = await chromium.launch(LAUNCH);
  const errors = []; const results = {};
  const ctx = await b.newContext({ viewport: { width: 1280, height: 860 }, acceptDownloads: true });
  const p = await ctx.newPage(); p.on('pageerror', (e) => errors.push(e.message));
  await p.goto(BASE + '/'); await p.evaluate(() => localStorage.setItem('gadedly.seen', '1'));
  const step = async (n, fn) => { try { await fn(); console.log('✓', n); } catch (e) { console.log('✗', n, e.message.split('\n')[0]); errors.push(n); } };
  await step('store page Share opens modal with store link', async () => {
    await p.goto(BASE + '/#/store/raytex'); await p.waitForSelector('[data-act="qr"]'); await p.click('.store-info [data-act="qr"]');
    await p.waitForFunction(() => document.querySelector('#qr-img')?.naturalWidth > 0);
    const link = await p.inputValue('#qr-link'); if (link !== EXPECT + '/#/store/raytex') throw new Error('link ' + link);
    await p.waitForTimeout(400); await p.screenshot({ path: OUT + '/qr-modal.png' });
  });
  await step('download PNG', async () => {
    const [dl] = await Promise.all([p.waitForEvent('download'), p.click('#qr-png')]);
    const f = require('path').join(TMP, 'gadedly-qr-store.png'); await dl.saveAs(f); results.png = [f, EXPECT + '/#/store/raytex', dl.suggestedFilename()];
  });
  await step('download SVG', async () => { const [dl] = await Promise.all([p.waitForEvent('download'), p.click('#qr-svg')]); results.svgName = dl.suggestedFilename(); });
  await step('switch page to home + copy', async () => {
    await p.selectOption('[name=qrpage]', '/'); await p.waitForTimeout(300);
    const link = await p.inputValue('#qr-link'); if (link !== EXPECT + '/') throw new Error(link);
    await ctx.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: BASE }); await p.click('#qr-copy');
    const clip = await p.evaluate(() => navigator.clipboard.readText()); if (clip !== EXPECT + '/') throw new Error('clipboard ' + clip);
    const [dl] = await Promise.all([p.waitForEvent('download'), p.click('#qr-png')]); const h = require('path').join(TMP, 'gadedly-qr-home.png'); await dl.saveAs(h); results.home = [h, EXPECT + '/'];
  });
  await step('fabric page QR button', async () => {
    await p.keyboard.press('Escape'); await p.goto(BASE + '/#/fabric/f03'); await p.waitForSelector('.fav-btn[data-act="qr"]'); await p.click('.fav-btn[data-act="qr"]');
    await p.waitForFunction(() => document.querySelector('#qr-link')?.value.endsWith('/#/fabric/f03'));
  });
  await step('footer link on a private page falls back to home', async () => {
    await p.evaluate(() => document.querySelectorAll('.overlay').forEach((o) => o.remove())); await p.goto(BASE + '/#/favorites'); await p.waitForTimeout(800); await p.click('#footer [data-act="qr"]');
    await p.waitForFunction(() => document.querySelector('#qr-link')?.value); const v = await p.inputValue('#qr-link'); if (v !== EXPECT + '/') throw new Error(v);
  });
  await step('admin data panel shows public URL', async () => {
    await p.keyboard.press('Escape'); await p.goto(BASE + '/#/login'); await p.click('[data-demo^="admin@"]'); await p.waitForSelector('.kpis');
    await p.goto(BASE + '/#/biz/data'); await p.waitForFunction(() => document.querySelector('#app-url')?.textContent.startsWith('http'));
    results.adminUrl = await p.textContent('#app-url'); results.adminSrc = await p.textContent('#app-url-src'); await p.screenshot({ path: OUT + '/qr-admin.png' });
  });
  await step('owner settings has QR for own store', async () => {
    const o = await (await b.newContext({ acceptDownloads: true })).newPage(); await o.goto(BASE + '/'); await o.evaluate(() => localStorage.setItem('gadedly.seen', '1'));
    await o.goto(BASE + '/#/login'); await o.click('[data-demo^="raytex@"]'); await o.waitForSelector('.kpis'); await o.goto(BASE + '/#/biz/settings');
    await o.click('.dash-main [data-act="qr"]'); await o.waitForFunction(() => document.querySelector('#qr-link')?.value.endsWith('/#/store/raytex'));
  });
  const m = await (await b.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 2 })).newPage();
  m.on('pageerror', (e) => errors.push(e.message));
  await step('mobile modal layout', async () => { await m.goto(BASE + '/'); await m.evaluate(() => localStorage.setItem('gadedly.seen', '1')); await m.goto(BASE + '/#/store/shatta'); await m.waitForSelector('.store-info [data-act="qr"]'); await m.click('.store-info [data-act="qr"]'); await m.waitForFunction(() => document.querySelector('#qr-img')?.naturalWidth > 0); await m.waitForTimeout(400); await m.screenshot({ path: OUT + '/qr-mobile.png' }); const sx = await m.evaluate(() => document.documentElement.scrollWidth); if (sx > 392) throw new Error('overflow ' + sx); });
  console.log(JSON.stringify(results)); console.log('ERRORS', errors.length, errors); await b.close(); process.exit(errors.length ? 1 : 0);
})();
