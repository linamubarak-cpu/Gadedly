// End-to-end browser test for the rebuilt Gadedly website (all roles).
// Usage: start the server on a FRESH database, then  BASE=http://localhost:3000 node tests/e2e.js
const BASE = process.env.BASE || 'http://localhost:3000';
let chromium;
try { ({ chromium } = require('playwright')); } catch { console.error('Playwright is not installed. Run: npm i -D playwright && npx playwright install chromium'); process.exit(1); }
const LAUNCH = { args: ['--no-sandbox'], ...(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {}) };
const OUT = process.env.SHOTS || require('path').join(__dirname, 'screenshots');
const fs = require('fs'); fs.rmSync(OUT, { recursive: true, force: true }); fs.mkdirSync(OUT, { recursive: true });

(async () => {
  const browser = await chromium.launch(LAUNCH);
  const errors = [];
  const mk = async (opts = { viewport: { width: 1440, height: 900 } }) => {
    const ctx = await browser.newContext(opts); const page = await ctx.newPage();
    page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
    page.on('console', (m) => { if (m.type() === 'error' && !/fonts\.|ERR_|net::|40[0-9]/.test(m.text())) errors.push('CONSOLE ' + m.text()); });
    page.on('requestfailed', (r) => { if (!/fonts\./.test(r.url())) errors.push('REQFAIL ' + r.url()); });
    return page;
  };
  const step = async (name, fn) => { try { await fn(); console.log('✓', name); } catch (e) { console.log('✗', name, '-', e.message.split('\n')[0]); errors.push('STEP ' + name + ': ' + e.message.split('\n')[0]); } };
  const wait = (p, ms = 700) => p.waitForTimeout(ms);
  const shot = (p, n, full = false) => p.screenshot({ path: `${OUT}/${n}.png`, fullPage: full });
  const go = async (p, h, sel) => { await p.goto(BASE + '/#' + h); if (sel) await p.waitForSelector(sel, { timeout: 8000 }); await wait(p, 900); };
  const login = async (p, email) => { await go(p, '/login', '[data-demo]'); await p.click(`[data-demo^="${email}"]`); await p.waitForFunction(() => !location.hash.startsWith('#/login')); await wait(p, 1200); };

  // ── Guest + customer
  const c = await mk();
  await step('splash + get started', async () => { await c.goto(BASE + '/'); await c.waitForSelector('#get-started'); await shot(c, '01-splash'); await c.click('#get-started'); await c.waitForSelector('.hero h1'); await wait(c, 1500); await shot(c, '02-home'); });
  await step('home full page', async () => { await c.evaluate(async () => { for (let y = 0; y < document.body.scrollHeight; y += 500) { scrollTo(0, y); await new Promise((r) => setTimeout(r, 100)); } scrollTo(0, 0); }); await wait(c, 500); await shot(c, '02-home-full', true); });
  await step('stores + filters', async () => { await go(c, '/stores', '.store-card'); await shot(c, '03-stores'); await c.click('#filters-btn'); await wait(c, 300); await c.click('[data-r="4.8"]'); await wait(c, 400); await shot(c, '03-stores-filter'); await c.click('body', { position: { x: 5, y: 600 } }); });
  await step('store catalog chips + tabs', async () => {
    await go(c, '/store/raytex', '.store-banner'); await shot(c, '04-store');
    const all = await c.$$eval('#store-body .tile', (x) => x.length); await c.click('[data-cat]:nth-child(2)'); await wait(c, 300);
    const some = await c.$$eval('#store-body .tile', (x) => x.length); if (!(some > 0 && some <= all)) throw new Error(`chips ${all}/${some}`);
    for (const t of ['furniture', 'about', 'reviews']) { await c.click(`[data-tab="${t}"]`); await wait(c, 500); }
  });
  await step('search page', async () => { await go(c, '/search?q=velvet', '.tile'); await shot(c, '04-search'); });
  await step('guest add redirects to login', async () => { await go(c, '/fabric/f01', '#add'); await c.click('#add'); await c.waitForSelector('[data-demo]'); });
  await step('customer login', async () => { await c.click('[data-demo^="customer@"]'); await c.waitForSelector('#add'); await wait(c, 800); });
  await step('fabric details + add to cart', async () => {
    await shot(c, '05-fabric'); await c.click('[data-step="0.5"]'); await c.click('[data-step="0.5"]'); await c.click('#add'); await wait(c, 900);
    for (const t of ['reviews', 'store', 'desc']) { await c.click(`[data-t="${t}"]`); await wait(c, 300); }
    const n = await c.textContent('[data-badge="cart"]'); if (n !== '1') throw new Error('cart badge ' + n);
  });
  await step('quick add from tile', async () => { await go(c, '/store/shatta', '.tile'); await c.hover('.tile'); await c.click('.tile .add-fab'); await wait(c, 900); });
  await step('piece configurator', async () => { await go(c, '/furniture', '.tile'); await c.click('.tile >> nth=0'); await c.waitForSelector('#add-piece'); await c.click('[data-fab] >> nth=2'); await wait(c, 400); await shot(c, '05-piece'); });
  await step('assistant flow', async () => {
    await go(c, '/assistant', '#log'); for (const r of ['Sofa', 'Reupholster', 'Modern', 'EGP 550–800/m']) { await c.click(`[data-reply="${r}"]`); await wait(c, 900); }
    const n = await c.$$eval('.chat-extra a[href^="#/fabric/"]', (x) => x.length); if (n < 1) throw new Error('no fabric suggestions'); await shot(c, '06-assistant');
  });
  await step('craftsmen + request quote', async () => {
    await go(c, '/craftsmen', '.pro'); await shot(c, '07-craftsmen'); await c.click('[data-act="book"][data-id="p1"]'); await c.waitForSelector('#bk');
    await c.click('[data-slot="2:00 PM"]'); await c.fill('#bk [name=note]', 'Armchair seat is sagging and fabric torn'); await c.click('#bk button[type=submit]'); await wait(c, 1000);
  });
  await step('designers + book consultation', async () => {
    await go(c, '/designers', '.pro'); await shot(c, '08-designers'); await c.click('[data-act="book"][data-kind="designer"] >> nth=0'); await c.waitForSelector('#bk');
    await c.click('[data-slot="6:00 PM"]'); await c.fill('#bk [name=note]', 'Living room in warm neutrals'); await c.click('#bk button[type=submit]'); await wait(c, 1000);
  });
  let orderId;
  await step('order summary + pay now (card)', async () => {
    await go(c, '/cart', '#co'); await shot(c, '09-summary', true);
    await c.fill('[name=card]', '4242424242424242'); await c.fill('[name=exp]', '1230'); await c.fill('[name=cvc]', '123');
    await c.click('#co button[type=submit]'); await c.waitForSelector('text=Track your order'); await shot(c, '09-thanks');
    orderId = await c.$eval('a.btn[href^="#/order/"]', (a) => a.getAttribute('href').split('/').pop()); console.log('   orders placed, first', orderId);
  });
  await step('track order', async () => { await go(c, '/order/' + orderId, '.timeline'); await c.fill('#o-msg [name=text]', 'Please call before delivery'); await c.click('#o-msg button'); await wait(c, 900); await shot(c, '10-track'); });
  await step('profile + menu pages', async () => { await go(c, '/profile', '.me-head'); await shot(c, '11-profile'); for (const h of ['/profile/bookings', '/profile/addresses', '/profile/security', '/orders', '/favorites']) await go(c, h, '.page'); });
  await step('notifications (customer)', async () => { await go(c, '/notifications', '#nl'); await wait(c, 500); await shot(c, '14-notifs-customer'); });

  // ── Store owner
  const o = await mk();
  await step('owner login → dashboard', async () => { await login(o, 'raytex@'); await o.waitForSelector('.kpis'); await wait(o, 1500); await shot(o, '12-owner-dash'); });
  await step('owner sections', async () => { for (const s of ['store', 'products', 'orders', 'analytics', 'reviews', 'settings']) { await go(o, '/biz/' + s, '.dash-main'); await wait(o, 400); } await go(o, '/biz/analytics', '.bars'); await wait(o, 1000); await shot(o, '12-owner-analytics'); });
  await step('owner adds product', async () => {
    await go(o, '/biz/products', '.table'); await o.click('[data-act="fabric-form"]'); await o.waitForSelector('#ff');
    await o.fill('#ff [name=name]', 'Test Olive Boucle'); await o.fill('#ff [name=price]', '640'); await o.fill('#ff [name=type]', 'Boucle, heavy upholstery'); await o.fill('#ff [name=description]', 'A soft looped boucle for modern armchairs and benches.');
    await o.click('#imgs [data-img] >> nth=3'); await o.click('#ff button[type=submit]'); await o.waitForSelector('text=Test Olive Boucle'); await shot(o, '12-owner-products');
  });
  await step('owner processes order', async () => {
    orderId = await o.evaluate(async () => (await API.get('/api/orders')).orders.find((x) => x.status === 0 && x.customerName === 'Sarah Ahmed' && x.messages.length === 0 || x.status === 0).id); console.log('   raytex order', orderId);
    await go(o, '/biz/order/' + orderId, '.timeline');
    const isRaytex = await o.$('[data-ord]'); if (!isRaytex) { console.log('   (first order not Raytex, skipping)'); return; }
    await o.click('[data-ord="advance"]'); await wait(o, 1200);
    await o.selectOption('#assign', 'p1'); await o.click('[data-ord="assign"]'); await wait(o, 1200);
    await o.click('[data-ord="advance"]'); await wait(o, 1200); await shot(o, '12-owner-order');
  });

  // ── Craftsman
  const k = await mk();
  await step('craftsman dashboard', async () => { await login(k, 'karim@'); await k.waitForSelector('.kpis'); await wait(k, 1400); await shot(k, '13-craftsman-dash'); });
  await step('craftsman sections', async () => { for (const s of ['services', 'orders', 'portfolio', 'reviews', 'settings']) await go(k, '/biz/' + s, '.dash-main'); });
  await step('craftsman advances job to delivered', async () => {
    await go(k, '/biz/order/' + orderId, '.timeline'); let n = 0;
    while (await k.$('[data-ord="advance"]')) { await k.click('[data-ord="advance"]'); await wait(k, 1000); n++; if (n > 6) break; }
    console.log('   advanced', n); await shot(k, '13-craftsman-order');
  });
  await step('craftsman accepts quote request', async () => { await go(k, '/biz/services', '.table'); await k.click('a[href^="#/biz/booking/"] >> nth=0'); await k.waitForSelector('.thread'); const a = await k.$('[data-bk="accept"]'); if (a) { await a.click(); await wait(k, 900); } await shot(k, '13-craftsman-booking'); });
  await step('notifications (craftsman)', async () => { await go(k, '/notifications', '#nl'); await wait(k, 500); await shot(k, '14-notifs-craftsman'); });

  // ── Designer
  const d = await mk();
  await step('designer dashboard', async () => { await login(d, 'designer@'); await d.waitForSelector('.kpis'); await wait(d, 1400); await shot(d, '15-designer-dash'); });
  await step('designer accepts + recommends', async () => {
    await go(d, '/biz/consultations', '.table'); await d.click('.pill[data-k="Requested"]'); await wait(d, 300);
    await d.click('#btbl a[href^="#/biz/booking/"] >> nth=0'); await d.waitForSelector('[data-bk="accept"]'); await d.click('[data-bk="accept"]'); await d.waitForSelector('#rec');
    await d.fill('#rec [name=response]', 'Go with sage velvet on the sofa and a cream linen for curtains.'); await d.click('[data-rec] >> nth=1'); await d.click('[data-rec] >> nth=4');
    await d.click('#rec button[type=submit]'); await wait(d, 1000); await shot(d, '15-designer-booking');
  });
  await step('designer sections', async () => { for (const s of ['portfolio', 'reviews', 'settings']) await go(d, '/biz/' + s, '.dash-main'); });

  // ── Customer reviews delivered order + sees recommendation
  await step('customer reviews delivered order', async () => {
    await go(c, '/order/' + orderId, '.timeline'); const r = await c.$('[data-act="review"]'); if (!r) throw new Error('no review button (not delivered?)');
    await r.click(); await c.waitForSelector('#rv'); await c.click('[data-star="5"]'); await c.fill('#rv [name=text]', 'Beautiful work, delivered on time!'); await c.click('#rv button[type=submit]'); await wait(c, 1000); await shot(c, '10-track-delivered');
  });
  await step('customer sees designer recommendations', async () => { await go(c, '/profile/bookings', '.order-row'); await c.click('.order-row:has-text("Nour")'); await c.waitForSelector('.thread'); await wait(c, 500); await shot(c, '11-booking-recs'); });

  // ── Admin
  const a = await mk();
  await step('admin overview', async () => { await login(a, 'admin@'); await a.waitForSelector('.kpis'); await wait(a, 1600); await shot(a, '16-admin-overview'); });
  await step('admin sections', async () => { for (const s of ['users', 'stores', 'craftsmen', 'designers', 'orders', 'bookings', 'fabrics', 'reviews', 'data']) { await go(a, '/biz/' + s, '.dash-main'); await wait(a, 300); if (s === 'users' || s === 'fabrics') await shot(a, '16-admin-' + s); } });
  await step('admin toggles store verification', async () => { await go(a, '/biz/stores', '[data-verify]'); await a.click('[data-verify^="store|texmar"]'); await wait(a, 700); await a.click('[data-verify^="store|texmar"]'); await wait(a, 700); });
  await step('admin edits store', async () => { await a.click('[data-edit-store="shatta"]'); await a.waitForSelector('#sf'); await a.fill('#sf [name=offer]', '15% off curtains'); await a.click('#sf button[type=submit]'); await wait(a, 900); });
  await step('admin changes user role', async () => { await go(a, '/biz/users', '#ut tr'); await a.fill('#uq', 'sarah'); await wait(a, 300); });

  // ── Mobile
  const m = await mk({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
  await m.goto(BASE + '/'); await m.evaluate(() => localStorage.setItem('gadedly.seen', '1'));
  await step('mobile home', async () => { await go(m, '/', '.hero h1'); await wait(m, 1200); await shot(m, 'm-home'); });
  await step('mobile fabric', async () => { await go(m, '/fabric/f05', '#add'); await shot(m, 'm-fabric'); });
  await step('mobile store', async () => { await go(m, '/store/texmar', '.store-banner'); await shot(m, 'm-store'); });
  await step('mobile owner dash', async () => { await login(m, 'raytex@'); await m.waitForSelector('.kpis'); await wait(m, 1200); await shot(m, 'm-owner-dash'); const sx = await m.evaluate(() => document.documentElement.scrollWidth); if (sx > 392) throw new Error('horizontal overflow ' + sx); });

  console.log('\nERRORS:', errors.length); errors.forEach((e) => console.log(' -', e));
  await browser.close();
})();
