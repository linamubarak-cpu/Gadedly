// Gadedly web server — Node.js, zero external dependencies.
// Run: node server.js   →  http://localhost:3000
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const DB = require('./lib/db');
const { buildXlsx } = require('./lib/xlsx');
const { encodeQR, qrToSvg, qrToPng } = require('./lib/qr');

const PORT = Number(process.env.PORT) || 3000;
const PUBLIC = path.join(__dirname, 'public');
const UPLOADS = path.join(DB.DATA_DIR, 'uploads');
const SESSION_DAYS = 30;
// Public address of the site, used in QR codes and share links. Set PUBLIC_URL in production
// (e.g. https://gadedly.onrender.com). Render also provides RENDER_EXTERNAL_URL automatically.
const PUBLIC_URL = (process.env.PUBLIC_URL || process.env.RENDER_EXTERNAL_URL || '').trim().replace(/\/+$/, '');
if (PUBLIC_URL && !/^https?:\/\/[^\s/]+(\/[^\s]*)?$/i.test(PUBLIC_URL)) { console.error(`PUBLIC_URL must start with http:// or https:// (got "${PUBLIC_URL}")`); process.exit(1); }
const { STEPS } = DB;
fs.mkdirSync(UPLOADS, { recursive: true });
DB.load();

// ───────────────────────── helpers
class HttpError extends Error { constructor(status, message) { super(message); this.status = status; } }
const fail = (status, msg) => { throw new HttpError(status, msg); };
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.webp': 'image/webp',
  '.svg': 'image/svg+xml', '.ico': 'image/x-icon' };

function send(res, status, body, headers = {}) {
  const isBuf = Buffer.isBuffer(body);
  const payload = isBuf ? body : JSON.stringify(body);
  res.writeHead(status, { 'Content-Type': isBuf ? 'application/octet-stream' : 'application/json', 'Cache-Control': 'no-store', ...headers });
  res.end(payload);
}
function readBody(req, limit = 8 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    let size = 0; const chunks = [];
    req.on('data', (c) => { size += c.length; if (size > limit) { reject(new HttpError(413, 'Request is too large (max 8 MB).')); req.destroy(); } else chunks.push(c); });
    req.on('end', () => {
      if (!chunks.length) return resolve({});
      try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8'))); } catch { reject(new HttpError(400, 'Request body is not valid JSON.')); }
    });
    req.on('error', reject);
  });
}
const str = (v, field, { min = 1, max = 500, optional = false } = {}) => {
  if (v === undefined || v === null || v === '') { if (optional) return ''; fail(400, `${field} is required.`); }
  if (typeof v !== 'string') fail(400, `${field} must be text.`);
  const s = v.trim();
  if (s.length < min) fail(400, `${field} must be at least ${min} characters.`);
  if (s.length > max) fail(400, `${field} must be at most ${max} characters.`);
  return s;
};
const num = (v, field, { min = 0, max = 1e9 } = {}) => {
  const n = Number(v);
  if (!Number.isFinite(n)) fail(400, `${field} must be a number.`);
  if (n < min || n > max) fail(400, `${field} must be between ${min} and ${max}.`);
  return n;
};
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const publicUser = (u) => u && ({ id: u.id, name: u.name, email: u.email, phone: u.phone || '', location: u.location || '', addresses: u.addresses || [], role: u.role,
  storeId: u.storeId || null, personId: u.personId || null, designerId: u.designerId || null, createdAt: u.createdAt });
const round2 = (n) => Math.round(n * 100) / 100;

function saveImage(dataUrl) {
  const m = /^data:image\/(png|jpe?g|webp);base64,([A-Za-z0-9+/=]+)$/.exec(dataUrl || '');
  if (!m) fail(400, 'Image must be a PNG, JPG or WEBP file.');
  const buf = Buffer.from(m[2], 'base64');
  if (buf.length > 4 * 1024 * 1024) fail(400, 'Image must be smaller than 4 MB.');
  const name = `${DB.uid('img_')}.${m[1] === 'jpeg' ? 'jpg' : m[1]}`;
  fs.writeFileSync(path.join(UPLOADS, name), buf);
  return `uploads/${name}`;
}

function notify(userId, title, body, link) {
  const db = DB.get();
  db.notifications.unshift({ id: DB.uid('n_'), userId, title, body, link, read: false, at: DB.now() });
  if (db.notifications.length > 2000) db.notifications.length = 2000;
}
const ownersOf = (storeId) => DB.get().users.filter((u) => u.role === 'owner' && u.storeId === storeId);

const craftsmenUsers = (personId) => DB.get().users.filter((u) => u.role === 'craftsman' && u.personId === personId);
const designerUsers = (designerId) => DB.get().users.filter((u) => u.role === 'designer' && u.designerId === designerId);
const notifyStore = (storeId, title, body, link) => ownersOf(storeId).forEach((u) => notify(u.id, title, body, link));
const notifyCraftsman = (personId, title, body, link) => craftsmenUsers(personId).forEach((u) => notify(u.id, title, body, link));
const notifyDesigner = (designerId, title, body, link) => designerUsers(designerId).forEach((u) => notify(u.id, title, body, link));
const notifyProvider = (b, title, body, link) => (b.kind === 'designer' ? notifyDesigner : notifyCraftsman)(b.providerId, title, body, link);

// ───────────────────────── auth
function authUser(req) {
  const h = req.headers.authorization || '';
  const token = h.startsWith('Bearer ') ? h.slice(7) : null;
  if (!token) return null;
  const db = DB.get();
  const s = db.sessions[token];
  if (!s || new Date(s.exp) < new Date()) { if (s) { delete db.sessions[token]; DB.save(); } return null; }
  return db.users.find((u) => u.id === s.userId) || null;
}
function requireUser(ctx, ...roles) {
  if (!ctx.user) fail(401, 'Please sign in to continue.');
  if (roles.length && !roles.includes(ctx.user.role)) fail(403, 'You do not have permission to do that.');
  return ctx.user;
}
function createSession(user) {
  const token = crypto.randomBytes(32).toString('hex');
  DB.get().sessions[token] = { userId: user.id, exp: new Date(Date.now() + SESSION_DAYS * 864e5).toISOString() };
  return token;
}

// ───────────────────────── pricing (server is the source of truth)
function priceItem(item) {
  const db = DB.get();
  if (item.kind === 'fabric') {
    const f = db.fabrics.find((x) => x.id === item.fabricId && x.active);
    if (!f) fail(400, 'A fabric in your cart is no longer available.');
    const meters = num(item.meters, 'Meters', { min: 0.5, max: 200 });
    if (meters > f.stock) fail(400, `Only ${f.stock} m of ${f.name} left in stock.`);
    return { kind: 'fabric', fabricId: f.id, storeId: f.store, name: f.name, image: f.image, meters, unitPrice: f.price, total: round2(f.price * meters) };
  }
  if (item.kind === 'piece') {
    const p = db.furniture.find((x) => x.id === item.pieceId);
    if (!p) fail(400, 'A furniture piece in your cart is no longer available.');
    const f = db.fabrics.find((x) => x.id === item.fabricId && x.active && x.store === p.store);
    if (!f) fail(400, `The fabric chosen for ${p.name} is no longer available.`);
    const qty = num(item.qty || 1, 'Quantity', { min: 1, max: 20 });
    const fabricCost = round2(f.price * p.meters);
    return { kind: 'piece', pieceId: p.id, fabricId: f.id, storeId: p.store, name: p.name, fabricName: f.name, image: f.image, shape: p.shape,
      qty, meters: p.meters, labor: p.labor, fabricCost, total: round2((p.labor + fabricCost) * qty) };
  }
  fail(400, 'Unknown cart item.');
}

/** Ratings blend the original listing rating with verified Gadedly reviews. */
function recalcRating(targetType, targetId) {
  const db = DB.get();
  const coll = { store: db.stores, craftsman: db.people, designer: db.designers }[targetType];
  const t = coll && coll.find((x) => x.id === targetId);
  if (!t) return;
  const countKey = targetType === 'craftsman' ? 'jobs' : 'reviews';
  if (t.baseRating === undefined) { t.baseRating = t.rating; t.baseCount = t[countKey] || 0; }
  const rs = db.reviews.filter((r) => r.targetType === targetType && r.targetId === targetId);
  const total = t.baseRating * t.baseCount + rs.reduce((s, r) => s + r.rating, 0);
  const count = t.baseCount + rs.length;
  t.rating = count ? Math.round((total / count) * 10) / 10 : t.rating;
  if (targetType !== 'craftsman') t.reviews = count;
}

// ───────────────────────── routes
const routes = [];
const route = (method, pattern, handler) => {
  const keys = [];
  const re = new RegExp('^' + pattern.replace(/:(\w+)/g, (_, k) => { keys.push(k); return '([^/]+)'; }) + '$');
  routes.push({ method, re, keys, handler });
};

route('GET', '/api/health', () => ({ ok: true }));

route('GET', '/api/bootstrap', () => {
  const db = DB.get();
  return { stores: db.stores, people: db.people, designers: db.designers, fabrics: db.fabrics.filter((f) => f.active), furniture: db.furniture,
    testimonials: db.testimonials, settings: db.settings, steps: STEPS };
});

// ── public URL + QR codes
/** Base URL of the app: PUBLIC_URL / RENDER_EXTERNAL_URL if set, otherwise the address the request came in on. */
function appBaseUrl(req) {
  if (PUBLIC_URL) return PUBLIC_URL;
  const first = (v) => String(v || '').split(',')[0].trim();
  const proto = first(req.headers['x-forwarded-proto']) === 'https' || req.socket.encrypted ? 'https' : 'http';
  const host = first(req.headers['x-forwarded-host']) || first(req.headers.host);
  return `${proto}://${/^[a-z0-9.-]+(:\d{1,5})?$/i.test(host) ? host : `localhost:${PORT}`}`;
}
/** Full link to a page of this site. `page` is a path such as "/", "#/store/raytex" or "/#/fabric/f01". */
function appLink(req, page = '/') {
  let p = String(page || '/').trim();
  if (p.startsWith('#')) p = '/' + p;
  if (!p.startsWith('/') || p.startsWith('//') || p.length > 300 || /[\s<>"]/.test(p)) fail(400, 'The link must be a page of this site, for example /#/store/raytex.');
  return appBaseUrl(req) + (p === '/' ? '/' : p);
}
route('GET', '/api/app-url', (ctx) => ({ url: appBaseUrl(ctx.req) + '/', configured: !!PUBLIC_URL }));
route('GET', '/api/qr', (ctx) => {
  const q = ctx.query; const link = appLink(ctx.req, q.get('path') || '/');
  const format = q.get('format') === 'svg' ? 'svg' : 'png';
  const scale = Math.round(num(q.get('scale') || 10, 'Scale', { min: 4, max: 24 }));
  const code = encodeQR(link, 'M');
  const slug = (link.split('#/')[1] || 'home').replace(/[^a-z0-9]+/gi, '-').replace(/^-|-$/g, '').slice(0, 40) || 'home';
  const headers = { 'Content-Type': format === 'svg' ? 'image/svg+xml; charset=utf-8' : 'image/png', 'X-QR-Link': encodeURI(link),
    'Content-Disposition': `${q.get('download') === '1' ? 'attachment' : 'inline'}; filename="gadedly-qr-${slug}.${format}"` };
  return { __raw: format === 'svg' ? Buffer.from(qrToSvg(code, { title: link })) : qrToPng(code, { scale }), headers };
});

route('POST', '/api/stores/:id/view', (ctx) => {
  const s = DB.get().stores.find((x) => x.id === ctx.params.id);
  if (s) { s.views = (s.views || 0) + 1; DB.save(); }
  return { ok: true };
});

route('GET', '/api/reviews', (ctx) => {
  const type = ctx.query.get('type'), id = ctx.query.get('id');
  return { reviews: DB.get().reviews.filter((r) => (!type || r.targetType === type) && (!id || r.targetId === id)).slice(0, 50) };
});

// ── auth
route('POST', '/api/auth/register', async (ctx) => {
  const b = await ctx.body();
  const name = str(b.name, 'Full name', { min: 2, max: 60 });
  const email = str(b.email, 'Email', { max: 120 }).toLowerCase();
  if (!EMAIL_RE.test(email)) fail(400, 'Please enter a valid email address.');
  const password = typeof b.password === 'string' ? b.password : '';
  if (password.length < 8) fail(400, 'Password must be at least 8 characters.');
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) fail(400, 'Password must contain letters and numbers.');
  const db = DB.get();
  if (db.users.some((u) => u.email === email)) fail(409, 'An account with this email already exists. Try signing in.');
  const user = { id: DB.uid('u_'), name, email, phone: '', location: '', addresses: [], role: 'customer', createdAt: DB.now(), ...DB.hashPassword(password) };
  db.users.push(user);
  notify(user.id, 'Welcome to Gadedly', 'Browse our fabric stores and give your furniture a new life.', '#/stores');
  const token = createSession(user); DB.save();
  return { token, user: publicUser(user) };
});
route('POST', '/api/auth/login', async (ctx) => {
  const b = await ctx.body();
  const email = str(b.email, 'Email').toLowerCase();
  const password = str(b.password, 'Password');
  const user = DB.get().users.find((u) => u.email === email);
  if (!user || !DB.verifyPassword(password, user)) fail(401, 'Email or password is incorrect.');
  const token = createSession(user); DB.save();
  return { token, user: publicUser(user) };
});
route('POST', '/api/auth/logout', (ctx) => {
  delete DB.get().sessions[(ctx.req.headers.authorization || '').slice(7)]; DB.save();
  return { ok: true };
});
route('GET', '/api/me', (ctx) => {
  const u = requireUser(ctx); const db = DB.get();
  return { user: publicUser(u), favorites: db.favorites[u.id] || [], cart: db.carts[u.id] || [], unread: db.notifications.filter((n) => n.userId === u.id && !n.read).length };
});
route('PUT', '/api/me', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body();
  u.name = str(b.name, 'Full name', { min: 2, max: 60 });
  u.phone = str(b.phone, 'Phone', { optional: true, max: 30 });
  if (u.phone && !/^[+\d][\d\s-]{6,}$/.test(u.phone)) fail(400, 'Please enter a valid phone number.');
  u.location = str(b.location, 'Location', { optional: true, max: 80 });
  DB.save(); return { user: publicUser(u) };
});
route('POST', '/api/me/password', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body();
  if (!DB.verifyPassword(String(b.current || ''), u)) fail(400, 'Your current password is incorrect.');
  const next = String(b.next || '');
  if (next.length < 8 || !/[A-Za-z]/.test(next) || !/\d/.test(next)) fail(400, 'New password must be 8+ characters with letters and numbers.');
  Object.assign(u, DB.hashPassword(next)); DB.save();
  return { ok: true };
});
route('POST', '/api/me/addresses', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body();
  const a = str(b.address, 'Address', { min: 8, max: 200 });
  u.addresses = [...new Set([a, ...(u.addresses || [])])].slice(0, 8); DB.save();
  return { user: publicUser(u) };
});
route('DELETE', '/api/me/addresses/:i', (ctx) => {
  const u = requireUser(ctx);
  u.addresses = (u.addresses || []).filter((_, i) => i !== Number(ctx.params.i)); DB.save();
  return { user: publicUser(u) };
});

route('POST', '/api/favorites/:id', (ctx) => {
  const u = requireUser(ctx); const db = DB.get();
  if (!db.fabrics.some((f) => f.id === ctx.params.id)) fail(404, 'Fabric not found.');
  const list = db.favorites[u.id] || (db.favorites[u.id] = []);
  const i = list.indexOf(ctx.params.id);
  if (i >= 0) list.splice(i, 1); else list.unshift(ctx.params.id);
  DB.save(); return { favorites: list, saved: i < 0 };
});
route('PUT', '/api/cart', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body();
  if (!Array.isArray(b.items) || b.items.length > 50) fail(400, 'Cart must be a list of up to 50 items.');
  const items = b.items.map((it) => {
    const p = priceItem(it);
    return p.kind === 'fabric' ? { kind: 'fabric', fabricId: p.fabricId, meters: p.meters } : { kind: 'piece', pieceId: p.pieceId, fabricId: p.fabricId, qty: p.qty };
  });
  DB.get().carts[u.id] = items; DB.save();
  return { cart: items };
});

// ── orders: customer places → store confirms, assigns craftsman, hands over fabric → craftsman → delivered
route('POST', '/api/orders', async (ctx) => {
  const u = requireUser(ctx, 'customer', 'admin'); const b = await ctx.body(); const db = DB.get();
  const cart = db.carts[u.id] || [];
  if (!cart.length) fail(400, 'Your cart is empty.');
  const address = str(b.address, 'Delivery address', { min: 8, max: 300 });
  const phone = str(b.phone, 'Phone number', { min: 7, max: 30 });
  if (!/^[+\d][\d\s-]{6,}$/.test(phone)) fail(400, 'Please enter a valid phone number.');
  const method = b.method === 'cod' ? 'cod' : 'card';
  if (method === 'card' && !/^\d{16}$/.test(String(b.card || '').replace(/\s/g, ''))) fail(400, 'Card number must be 16 digits (demo – no real charge is made).');
  const priced = cart.map(priceItem);
  const need = {};
  priced.filter((p) => p.kind === 'fabric').forEach((p) => { need[p.fabricId] = (need[p.fabricId] || 0) + p.meters; });
  for (const [fid, m] of Object.entries(need)) { const f = db.fabrics.find((x) => x.id === fid); if (m > f.stock) fail(400, `Only ${f.stock} m of ${f.name} left in stock.`); }
  const byStore = {};
  priced.forEach((p) => (byStore[p.storeId] = byStore[p.storeId] || []).push(p));
  const created = [];
  for (const [storeId, items] of Object.entries(byStore)) {
    const kind = items.some((i) => i.kind === 'piece') ? 'piece' : 'fabric';
    const subtotal = round2(items.reduce((s, i) => s + i.total, 0));
    const delivery = kind === 'piece' ? db.settings.pieceDeliveryFee : db.settings.deliveryFee;
    const at = DB.now();
    const order = {
      id: `GD-${++db.orderSeq}`, userId: u.id, customerName: u.name, storeId, kind, items, subtotal, delivery, platformFee: 0,
      total: round2(subtotal + delivery), commission: round2(subtotal * db.settings.platformFee),
      address, phone, notes: str(b.notes, 'Notes', { optional: true, max: 400 }),
      payment: { method, simulated: true, last4: method === 'card' ? String(b.card).replace(/\s/g, '').slice(-4) : null },
      status: 0, history: [{ status: 0, at }], craftsmanId: '', craftsmanName: '', messages: [], createdAt: at, reviewed: false,
    };
    items.filter((i) => i.kind === 'fabric').forEach((i) => { const f = db.fabrics.find((x) => x.id === i.fabricId); f.stock = round2(f.stock - i.meters); });
    if (b.saveAddress) u.addresses = [...new Set([address, ...(u.addresses || [])])].slice(0, 8);
    if (!u.phone) u.phone = phone;
    db.orders.unshift(order); created.push(order);
    notifyStore(storeId, `New order ${order.id}`, `${u.name} placed an order of EGP ${order.total.toLocaleString()}. Confirm it to get started.`, `#/biz/order/${order.id}`);
    notify(u.id, `Order ${order.id} placed`, `${db.stores.find((s) => s.id === storeId).name} will confirm your order shortly.`, `#/order/${order.id}`);
  }
  db.carts[u.id] = []; DB.save();
  return { orders: created };
});

function canSeeOrder(u, o) {
  return u.role === 'admin' || (u.role === 'owner' && o.storeId === u.storeId) || (u.role === 'craftsman' && o.craftsmanId === u.personId) || o.userId === u.id;
}
route('GET', '/api/orders', (ctx) => { const u = requireUser(ctx); return { orders: DB.get().orders.filter((o) => canSeeOrder(u, o)) }; });
route('GET', '/api/orders/:id', (ctx) => {
  const u = requireUser(ctx); const o = DB.get().orders.find((x) => x.id === ctx.params.id && canSeeOrder(u, x));
  if (!o) fail(404, 'Order not found.');
  return { order: o, reviews: DB.get().reviews.filter((r) => r.orderId === o.id) };
});

route('PATCH', '/api/orders/:id', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body(); const db = DB.get();
  const o = db.orders.find((x) => x.id === ctx.params.id && canSeeOrder(u, x));
  if (!o) fail(404, 'Order not found.');
  if (o.status === 'cancelled') fail(400, 'This order was cancelled.');
  const last = STEPS.length - 1;
  const isOwner = u.role === 'owner' || u.role === 'admin';
  if (b.action === 'assign') {
    if (!isOwner) fail(403, 'Only the store can assign a craftsman.');
    if (o.status > 1) fail(400, 'The craftsman already has the fabric.');
    const p = db.people.find((x) => x.id === b.personId);
    if (!p) fail(400, 'Choose a craftsman.');
    o.craftsmanId = p.id; o.craftsmanName = p.name;
    notifyCraftsman(p.id, `New job ${o.id}`, `${o.customerName} · ${o.address}`, `#/biz/order/${o.id}`);
    notify(o.userId, `Craftsman assigned`, `${p.name} will handle order ${o.id}.`, `#/order/${o.id}`);
  } else if (b.action === 'advance') {
    if (o.status >= last) fail(400, 'This order is already delivered.');
    const storeTurn = o.status <= 1;
    if (storeTurn && !isOwner) fail(403, 'The store moves this step.');
    if (!storeTurn && !(u.role === 'admin' || (u.role === 'craftsman' && o.craftsmanId === u.personId))) fail(403, 'The assigned craftsman moves this step.');
    if (o.status === 1 && !o.craftsmanId) fail(400, 'Assign a craftsman before handing over the fabric.');
    o.status += 1;
    o.history.push({ status: o.status, at: DB.now(), by: u.role });
    notify(o.userId, `${o.id}: ${STEPS[o.status]}`, o.status === last ? 'Delivered! Tell others how it went — leave a review.' : `Your order moved to “${STEPS[o.status]}”.`, `#/order/${o.id}`);
    if (o.status === 2) notifyCraftsman(o.craftsmanId, `Fabric ready for ${o.id}`, `Collect the fabric and start work for ${o.customerName}.`, `#/biz/order/${o.id}`);
    if (o.status === last) notifyStore(o.storeId, `${o.id} delivered`, `${o.craftsmanName || 'The craftsman'} delivered the order to ${o.customerName}.`, `#/biz/order/${o.id}`);
  } else if (b.action === 'cancel') {
    if (o.status >= last) fail(400, 'Delivered orders cannot be cancelled.');
    if (u.role === 'customer' && o.status > 1) fail(400, 'Orders can only be cancelled before work starts. Message the store for help.');
    if (u.role === 'craftsman') fail(403, 'Ask the store to cancel this order.');
    if (u.role === 'owner' && o.status > 1) fail(400, 'The craftsman already has this order.');
    o.history.push({ status: 'cancelled', at: DB.now(), by: u.role, note: str(b.note, 'Reason', { optional: true, max: 200 }) || null });
    o.status = 'cancelled';
    o.items.filter((i) => i.kind === 'fabric').forEach((i) => { const f = db.fabrics.find((x) => x.id === i.fabricId); if (f) f.stock = round2(f.stock + i.meters); });
    if (u.role === 'customer') {
      notifyStore(o.storeId, `${o.id} cancelled`, `${o.customerName} cancelled the order. Fabric returned to stock.`, `#/biz/order/${o.id}`);
      if (o.craftsmanId) notifyCraftsman(o.craftsmanId, `${o.id} cancelled`, 'The customer cancelled this job.', `#/biz/order/${o.id}`);
    } else notify(o.userId, `${o.id} cancelled`, 'The store could not take this order. Any payment is void and fabric returned to stock.', `#/order/${o.id}`);
  } else fail(400, 'Unknown action.');
  DB.save(); return { order: o };
});

route('POST', '/api/orders/:id/messages', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body(); const db = DB.get();
  const o = db.orders.find((x) => x.id === ctx.params.id && canSeeOrder(u, x));
  if (!o) fail(404, 'Order not found.');
  const from = u.id === o.userId ? 'customer' : 'provider';
  const name = from === 'customer' ? u.name : u.role === 'owner' ? (db.stores.find((s) => s.id === o.storeId)?.name || u.name) : u.name;
  const m = { from, name, role: u.role, text: str(b.text, 'Message', { max: 600 }), at: DB.now() };
  o.messages.push(m);
  if (from === 'customer') {
    if (o.craftsmanId && o.status >= 2) notifyCraftsman(o.craftsmanId, `Message from ${u.name}`, m.text, `#/biz/order/${o.id}`);
    else notifyStore(o.storeId, `Message from ${u.name}`, m.text, `#/biz/order/${o.id}`);
  } else notify(o.userId, `Message from ${name}`, m.text, `#/order/${o.id}`);
  DB.save(); return { order: o };
});

route('POST', '/api/orders/:id/review', async (ctx) => {
  const u = requireUser(ctx, 'customer'); const b = await ctx.body(); const db = DB.get();
  const o = db.orders.find((x) => x.id === ctx.params.id && x.userId === u.id);
  if (!o) fail(404, 'Order not found.');
  if (o.status !== STEPS.length - 1) fail(400, 'You can review an order once it has been delivered.');
  if (o.reviewed) fail(409, 'You already reviewed this order.');
  const rating = num(b.rating, 'Rating', { min: 1, max: 5 }); const text = str(b.text, 'Review', { min: 4, max: 600 });
  const base = { userId: u.id, name: u.name, rating, text, orderId: o.id, at: DB.now(), verified: true };
  db.reviews.unshift({ id: DB.uid('r_'), targetType: 'store', targetId: o.storeId, ...base }); recalcRating('store', o.storeId);
  if (o.craftsmanId) { db.reviews.unshift({ id: DB.uid('r_'), targetType: 'craftsman', targetId: o.craftsmanId, ...base }); recalcRating('craftsman', o.craftsmanId); }
  o.reviewed = true;
  notifyStore(o.storeId, `New ${rating}★ review`, `${u.name}: “${text.slice(0, 80)}”`, '#/biz/reviews');
  if (o.craftsmanId) notifyCraftsman(o.craftsmanId, `New ${rating}★ review`, `${u.name}: “${text.slice(0, 80)}”`, '#/biz/reviews');
  DB.save(); return { ok: true };
});

// ── bookings: craftsman quote visits and designer consultations
function canSeeBooking(u, b) {
  return u.role === 'admin' || b.customerId === u.id || (u.role === 'craftsman' && b.kind === 'craftsman' && b.providerId === u.personId) || (u.role === 'designer' && b.kind === 'designer' && b.providerId === u.designerId);
}
route('POST', '/api/bookings', async (ctx) => {
  const u = requireUser(ctx, 'customer'); const b = await ctx.body(); const db = DB.get();
  const kind = b.kind === 'designer' ? 'designer' : 'craftsman';
  const provider = (kind === 'designer' ? db.designers : db.people).find((x) => x.id === b.providerId);
  if (!provider) fail(404, 'That professional is no longer available.');
  const bk = { id: DB.uid('b_'), kind, providerId: provider.id, providerName: provider.name, customerId: u.id, customerName: u.name,
    date: str(b.date, 'Date', { max: 30 }), slot: str(b.slot, 'Time', { max: 20 }), note: str(b.note, 'Details', { optional: true, max: 500 }),
    price: kind === 'designer' ? provider.price : provider.priceFrom, status: 'Requested', response: '', recommendations: [], messages: [], createdAt: DB.now() };
  db.bookings.unshift(bk);
  notifyProvider(bk, kind === 'designer' ? 'New consultation request' : 'New quote request', `${u.name} · ${bk.date}, ${bk.slot}${bk.note ? ` — “${bk.note.slice(0, 60)}”` : ''}`, `#/biz/booking/${bk.id}`);
  notify(u.id, kind === 'designer' ? 'Consultation requested' : 'Quote requested', `${provider.name} · ${bk.date}, ${bk.slot}. You'll be notified when they reply.`, `#/booking/${bk.id}`);
  DB.save(); return { booking: bk };
});
route('GET', '/api/bookings', (ctx) => { const u = requireUser(ctx); return { bookings: DB.get().bookings.filter((b) => canSeeBooking(u, b)) }; });
route('GET', '/api/bookings/:id', (ctx) => {
  const u = requireUser(ctx); const b = DB.get().bookings.find((x) => x.id === ctx.params.id && canSeeBooking(u, x));
  if (!b) fail(404, 'Booking not found.');
  return { booking: b };
});
route('PATCH', '/api/bookings/:id', async (ctx) => {
  const u = requireUser(ctx); const body = await ctx.body(); const db = DB.get();
  const b = db.bookings.find((x) => x.id === ctx.params.id && canSeeBooking(u, x));
  if (!b) fail(404, 'Booking not found.');
  const provider = u.role !== 'customer';
  const a = body.action;
  if (a === 'cancel') {
    if (!['Requested', 'Accepted'].includes(b.status)) fail(400, 'This booking can no longer be cancelled.');
    b.status = 'Cancelled';
    if (u.role === 'customer') notifyProvider(b, 'Booking cancelled', `${b.customerName} cancelled ${b.date}, ${b.slot}.`, `#/biz/booking/${b.id}`);
    else notify(b.customerId, 'Booking cancelled', `${b.providerName} cancelled ${b.date}, ${b.slot}.`, `#/booking/${b.id}`);
  } else if (['accept', 'decline', 'complete'].includes(a)) {
    if (!provider) fail(403, 'Only the professional can do that.');
    if (a !== 'complete' && b.status !== 'Requested') fail(400, 'This request was already answered.');
    if (a === 'complete' && b.status !== 'Accepted') fail(400, 'Accept the booking first.');
    b.status = { accept: 'Accepted', decline: 'Declined', complete: 'Completed' }[a];
    if (body.price && a === 'accept') b.price = num(body.price, 'Quote', { min: 1, max: 1e6 });
    notify(b.customerId, `${b.providerName} ${b.status.toLowerCase()} your ${b.kind === 'designer' ? 'consultation' : 'request'}`, a === 'accept' ? `${b.date}, ${b.slot} · ${b.kind === 'designer' ? 'Session' : 'Quote'}: EGP ${b.price}` : `${b.date}, ${b.slot}`, `#/booking/${b.id}`);
  } else if (a === 'recommend') {
    if (u.role !== 'designer' && u.role !== 'admin') fail(403, 'Only designers can send recommendations.');
    b.response = str(body.response, 'Recommendation', { min: 5, max: 1500 });
    b.recommendations = (Array.isArray(body.recommendations) ? body.recommendations : []).filter((id) => db.fabrics.some((f) => f.id === id)).slice(0, 8);
    notify(b.customerId, `Recommendations from ${b.providerName}`, b.response.slice(0, 120), `#/booking/${b.id}`);
  } else fail(400, 'Unknown action.');
  DB.save(); return { booking: b };
});
route('POST', '/api/bookings/:id/messages', async (ctx) => {
  const u = requireUser(ctx); const body = await ctx.body(); const db = DB.get();
  const b = db.bookings.find((x) => x.id === ctx.params.id && canSeeBooking(u, x));
  if (!b) fail(404, 'Booking not found.');
  const from = u.id === b.customerId ? 'customer' : 'provider';
  const m = { from, name: from === 'customer' ? u.name : b.providerName, role: u.role, text: str(body.text, 'Message', { max: 600 }), at: DB.now() };
  b.messages.push(m);
  if (from === 'customer') notifyProvider(b, `Message from ${u.name}`, m.text, `#/biz/booking/${b.id}`); else notify(b.customerId, `Message from ${b.providerName}`, m.text, `#/booking/${b.id}`);
  DB.save(); return { booking: b };
});
route('POST', '/api/bookings/:id/review', async (ctx) => {
  const u = requireUser(ctx, 'customer'); const body = await ctx.body(); const db = DB.get();
  const b = db.bookings.find((x) => x.id === ctx.params.id && x.customerId === u.id);
  if (!b) fail(404, 'Booking not found.');
  if (b.status !== 'Completed') fail(400, 'You can review once the appointment is completed.');
  if (b.reviewed) fail(409, 'You already reviewed this booking.');
  const rating = num(body.rating, 'Rating', { min: 1, max: 5 }); const text = str(body.text, 'Review', { min: 4, max: 600 });
  db.reviews.unshift({ id: DB.uid('r_'), targetType: b.kind, targetId: b.providerId, userId: u.id, name: u.name, rating, text, bookingId: b.id, at: DB.now(), verified: true });
  recalcRating(b.kind, b.providerId); b.reviewed = true;
  notifyProvider(b, `New ${rating}★ review`, `${u.name}: “${text.slice(0, 80)}”`, '#/biz/reviews');
  DB.save(); return { ok: true };
});

// ── notifications
route('GET', '/api/notifications', (ctx) => { const u = requireUser(ctx); return { notifications: DB.get().notifications.filter((n) => n.userId === u.id).slice(0, 80) }; });
route('POST', '/api/notifications/read', async (ctx) => {
  const u = requireUser(ctx); const b = await ctx.body();
  DB.get().notifications.forEach((n) => { if (n.userId === u.id && (!b.id || n.id === b.id)) n.read = true; }); DB.save();
  return { ok: true };
});

// ── catalogue management
function fabricInput(b, existing) {
  const out = {
    name: str(b.name, 'Fabric name', { min: 3, max: 80 }),
    price: num(b.price, 'Price per meter', { min: 1, max: 100000 }),
    type: str(b.type, 'Fabric type', { min: 3, max: 80 }),
    palette: str(b.palette, 'Colour palette', { optional: true, max: 160 }),
    description: str(b.description, 'Description', { min: 15, max: 1200 }),
    category: str(b.category, 'Category', { max: 30 }),
    color: str(b.color, 'Colour family', { max: 30 }),
    composition: str(b.composition, 'Composition', { optional: true, max: 120 }),
    use: str(b.use, 'Recommended use', { optional: true, max: 60 }) || 'Upholstery',
    stock: num(b.stock, 'Stock (meters)', { min: 0, max: 100000 }),
    weight: existing?.weight || 0, rubs: existing?.rubs || 0, width: existing?.width || 140,
  };
  if (b.imageData) out.image = saveImage(b.imageData);
  else if (typeof b.image === 'string' && /^fabrics\/f\d{2}\.jpg$/.test(b.image)) out.image = b.image;
  return out;
}
route('POST', '/api/fabrics', async (ctx) => {
  const u = requireUser(ctx, 'owner', 'admin'); const b = await ctx.body(); const db = DB.get();
  const store = u.role === 'owner' ? u.storeId : str(b.store, 'Store');
  if (!db.stores.some((s) => s.id === store)) fail(400, 'Unknown store.');
  const input = fabricInput(b);
  if (!input.image) fail(400, 'Please choose or upload a fabric photo.');
  const f = { id: DB.uid('f_'), store, sample: true, active: true, rating: 4.7, reviews: 0, createdAt: DB.now(), ...input };
  db.fabrics.unshift(f); DB.save();
  return { fabric: f };
});
route('PUT', '/api/fabrics/:id', async (ctx) => {
  const u = requireUser(ctx, 'owner', 'admin'); const b = await ctx.body(); const db = DB.get();
  const f = db.fabrics.find((x) => x.id === ctx.params.id && x.active);
  if (!f) fail(404, 'Fabric not found.');
  if (u.role === 'owner' && f.store !== u.storeId) fail(403, 'You can only edit your own store’s fabrics.');
  Object.assign(f, fabricInput(b, f), { updatedAt: DB.now() }); DB.save();
  return { fabric: f };
});
route('DELETE', '/api/fabrics/:id', (ctx) => {
  const u = requireUser(ctx, 'owner', 'admin'); const db = DB.get();
  const f = db.fabrics.find((x) => x.id === ctx.params.id && x.active);
  if (!f) fail(404, 'Fabric not found.');
  if (u.role === 'owner' && f.store !== u.storeId) fail(403, 'You can only remove your own store’s fabrics.');
  if (db.furniture.some((p) => p.fabric === f.id)) fail(409, 'This fabric is the default for one of your furniture pieces. Change that piece first.');
  f.active = false; f.removedAt = DB.now();
  Object.keys(db.carts).forEach((k) => { db.carts[k] = db.carts[k].filter((i) => i.fabricId !== f.id); });
  DB.save(); return { ok: true };
});
route('PUT', '/api/stores/:id', async (ctx) => {
  const u = requireUser(ctx, 'owner', 'admin'); const b = await ctx.body(); const db = DB.get();
  const s = db.stores.find((x) => x.id === ctx.params.id);
  if (!s) fail(404, 'Store not found.');
  if (u.role === 'owner' && u.storeId !== s.id) fail(403, 'You can only edit your own store.');
  s.tagline = str(b.tagline, 'Tagline', { min: 3, max: 90 });
  s.subtitle = str(b.subtitle, 'Short description', { optional: true, max: 80 }) || s.subtitle;
  s.about = str(b.about, 'About', { min: 20, max: 1000 });
  s.phone = str(b.phone, 'Phone', { min: 7, max: 30 });
  s.hours = str(b.hours, 'Opening hours', { min: 3, max: 60 });
  s.address = str(b.address, 'Address', { min: 8, max: 200 });
  s.offer = str(b.offer, 'Offer', { optional: true, max: 60 });
  s.freeDelivery = !!b.freeDelivery;
  if (u.role === 'admin' && typeof b.verified === 'boolean') s.verified = b.verified;
  DB.save(); return { store: s };
});
route('PUT', '/api/people/:id', async (ctx) => {
  const u = requireUser(ctx, 'craftsman', 'admin'); const b = await ctx.body(); const db = DB.get();
  const p = db.people.find((x) => x.id === ctx.params.id);
  if (!p) fail(404, 'Craftsman not found.');
  if (u.role === 'craftsman' && u.personId !== p.id) fail(403, 'You can only edit your own profile.');
  p.quote = str(b.quote, 'Motto', { optional: true, max: 200 });
  p.role = str(b.role, 'Title', { min: 3, max: 60 });
  p.skills = String(b.skills || '').split(',').map((x) => x.trim()).filter(Boolean).slice(0, 8);
  p.priceFrom = num(b.priceFrom, 'Price from', { min: 0, max: 100000 });
  p.priceTo = num(b.priceTo, 'Price to', { min: p.priceFrom, max: 100000 });
  p.duration = str(b.duration, 'Duration', { min: 1, max: 20 });
  if (u.role === 'admin' && typeof b.verified === 'boolean') p.verified = b.verified;
  DB.save(); return { person: p };
});
route('PUT', '/api/designers/:id', async (ctx) => {
  const u = requireUser(ctx, 'designer', 'admin'); const b = await ctx.body(); const db = DB.get();
  const d = db.designers.find((x) => x.id === ctx.params.id);
  if (!d) fail(404, 'Designer not found.');
  if (u.role === 'designer' && u.designerId !== d.id) fail(403, 'You can only edit your own profile.');
  d.bio = str(b.bio, 'Bio', { min: 20, max: 800 });
  d.title = str(b.title, 'Title', { min: 3, max: 60 });
  d.styles = String(b.styles || '').split(',').map((x) => x.trim()).filter(Boolean).slice(0, 6);
  d.price = num(b.price, 'Session price', { min: 1, max: 100000 });
  DB.save(); return { designer: d };
});

// ── admin
route('GET', '/api/admin/users', (ctx) => { requireUser(ctx, 'admin'); return { users: DB.get().users.map(publicUser) }; });
route('PATCH', '/api/admin/users/:id', async (ctx) => {
  const me = requireUser(ctx, 'admin'); const b = await ctx.body(); const db = DB.get();
  const u = db.users.find((x) => x.id === ctx.params.id);
  if (!u) fail(404, 'User not found.');
  if (u.id === me.id) fail(400, 'You cannot change your own role.');
  const role = b.role;
  if (!['customer', 'owner', 'craftsman', 'designer', 'admin'].includes(role)) fail(400, 'Unknown role.');
  delete u.storeId; delete u.personId; delete u.designerId;
  if (role === 'owner') { if (!db.stores.some((s) => s.id === b.link)) fail(400, 'Choose which store this owner manages.'); u.storeId = b.link; }
  if (role === 'craftsman') { if (!db.people.some((p) => p.id === b.link)) fail(400, 'Choose which craftsman profile this account runs.'); u.personId = b.link; }
  if (role === 'designer') { if (!db.designers.some((d) => d.id === b.link)) fail(400, 'Choose which designer profile this account runs.'); u.designerId = b.link; }
  u.role = role; DB.save();
  return { user: publicUser(u) };
});
route('DELETE', '/api/admin/users/:id', (ctx) => {
  const me = requireUser(ctx, 'admin'); const db = DB.get();
  if (ctx.params.id === me.id) fail(400, 'You cannot delete your own account.');
  const i = db.users.findIndex((x) => x.id === ctx.params.id);
  if (i < 0) fail(404, 'User not found.');
  db.users.splice(i, 1);
  Object.entries(db.sessions).forEach(([t, s]) => { if (s.userId === ctx.params.id) delete db.sessions[t]; });
  DB.save(); return { ok: true };
});
route('DELETE', '/api/admin/reviews/:id', (ctx) => {
  requireUser(ctx, 'admin'); const db = DB.get();
  const r = db.reviews.find((x) => x.id === ctx.params.id);
  if (!r) fail(404, 'Review not found.');
  db.reviews = db.reviews.filter((x) => x.id !== r.id); recalcRating(r.targetType, r.targetId);
  DB.save(); return { ok: true };
});
route('PATCH', '/api/admin/verify', async (ctx) => {
  requireUser(ctx, 'admin'); const b = await ctx.body(); const db = DB.get();
  const coll = { store: db.stores, craftsman: db.people, designer: db.designers }[b.type];
  const t = coll && coll.find((x) => x.id === b.id);
  if (!t) fail(404, 'Not found.');
  t.verified = !!b.verified; DB.save();
  return { ok: true };
});
route('GET', '/api/admin/stats', (ctx) => {
  requireUser(ctx, 'admin'); const db = DB.get();
  const live = db.orders.filter((o) => o.status !== 'cancelled');
  return {
    gmv: round2(live.reduce((s, o) => s + o.total, 0)), commission: round2(live.reduce((s, o) => s + (o.commission || 0), 0)),
    orders: db.orders.length, active: live.filter((o) => o.status < STEPS.length - 1).length, cancelled: db.orders.length - live.length,
    users: db.users.length, customers: db.users.filter((u) => u.role === 'customer').length, bookings: db.bookings.length,
    fabrics: db.fabrics.filter((f) => f.active).length, reviews: db.reviews.length,
    byStore: db.stores.map((s) => ({ id: s.id, name: s.name, revenue: round2(live.filter((o) => o.storeId === s.id).reduce((a, o) => a + o.subtotal, 0)), orders: live.filter((o) => o.storeId === s.id).length })),
  };
});
route('GET', '/api/admin/reviews', (ctx) => { requireUser(ctx, 'admin'); return { reviews: DB.get().reviews }; });
route('POST', '/api/admin/reset', (ctx) => { requireUser(ctx, 'admin'); DB.reset(); return { ok: true }; });

route('GET', '/api/export.xlsx', (ctx) => {
  const u = requireUser(ctx, 'admin', 'owner'); const db = DB.get();
  const mine = (storeId) => u.role === 'admin' || storeId === u.storeId;
  const storeName = (id) => db.stores.find((s) => s.id === id)?.name || id;
  const statusOf = (o) => (o.status === 'cancelled' ? 'Cancelled' : STEPS[o.status]);
  const sheets = [
    { name: 'Stores', rows: [['ID', 'Name', 'Tagline', 'Area', 'Address', 'Phone', 'Hours', 'Since', 'Rating', 'Reviews', 'Views', 'Verified'],
      ...db.stores.filter((s) => mine(s.id)).map((s) => [s.id, s.name, s.tagline, s.area, s.address, s.phone, s.hours, s.since, s.rating, s.reviews, s.views || 0, s.verified ? 'Yes' : 'No'])] },
    { name: 'Fabrics', rows: [['ID', 'Store', 'Name', 'Price / m (EGP)', 'Type', 'Category', 'Colour', 'Palette', 'Composition', 'Stock m', 'Status', 'Description'],
      ...db.fabrics.filter((f) => mine(f.store)).map((f) => [f.id, storeName(f.store), f.name, f.price, f.type, f.category, f.color, f.palette, f.composition, f.stock, f.active ? 'Active' : 'Removed', f.description])] },
    { name: 'Orders', rows: [['Order', 'Date', 'Customer', 'Store', 'Craftsman', 'Items', 'Subtotal', 'Delivery', 'Total', 'Payment', 'Status'],
      ...db.orders.filter((o) => mine(o.storeId)).map((o) => [o.id, o.createdAt.slice(0, 10), o.customerName, storeName(o.storeId), o.craftsmanName || '', o.items.map((i) => (i.kind === 'fabric' ? `${i.name} × ${i.meters}m` : `${i.name} × ${i.qty}`)).join('; '), o.subtotal, o.delivery, o.total, o.payment.method === 'card' ? 'Card (simulated)' : 'Cash on delivery', statusOf(o)])] },
  ];
  if (u.role === 'admin') {
    sheets.push(
      { name: 'Craftsmen', rows: [['ID', 'Store', 'Name', 'Title', 'Years', 'Rating', 'Jobs', 'Price from', 'Price to', 'Duration', 'Skills'], ...db.people.map((p) => [p.id, storeName(p.store), p.name, p.role, p.years, p.rating, p.jobs, p.priceFrom, p.priceTo, p.duration, (p.skills || []).join(', ')])] },
      { name: 'Designers', rows: [['ID', 'Name', 'Title', 'Styles', 'Rating', 'Reviews', 'Price / session'], ...db.designers.map((d) => [d.id, d.name, d.title, (d.styles || []).join(', '), d.rating, d.reviews, d.price])] },
      { name: 'Bookings', rows: [['ID', 'Created', 'Type', 'Customer', 'Professional', 'Date', 'Time', 'Fee', 'Status', 'Note'], ...db.bookings.map((b) => [b.id, b.createdAt.slice(0, 10), b.kind, b.customerName, b.providerName, b.date, b.slot, b.price, b.status, b.note])] },
      { name: 'Reviews', rows: [['Date', 'About', 'Target', 'Customer', 'Rating', 'Review'], ...db.reviews.map((r) => [r.at.slice(0, 10), r.targetType, r.targetId, r.name, r.rating, r.text])] },
      { name: 'Users', rows: [['ID', 'Name', 'Email', 'Phone', 'Role', 'Linked to', 'Joined'], ...db.users.map((x) => [x.id, x.name, x.email, x.phone, x.role, x.storeId || x.personId || x.designerId || '', x.createdAt.slice(0, 10)])] },
    );
  }
  return { __raw: buildXlsx(sheets), headers: { 'Content-Type': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Content-Disposition': `attachment; filename="gadedly-database-${new Date().toISOString().slice(0, 10)}.xlsx"` } };
});

// ───────────────────────── static files
function serveStatic(req, res, pathname) {
  let file;
  if (pathname.startsWith('/uploads/')) file = path.join(UPLOADS, path.basename(pathname));
  else file = path.join(PUBLIC, path.normalize(pathname).replace(/^(\.\.[/\\])+/, ''));
  if (!file.startsWith(PUBLIC) && !file.startsWith(UPLOADS)) return send(res, 403, { error: 'Forbidden' });
  fs.stat(file, (err, st) => {
    if (err || !st.isFile()) {
      if (path.extname(pathname)) return send(res, 404, { error: 'Not found' });
      file = path.join(PUBLIC, 'index.html'); // SPA fallback
    }
    const ext = path.extname(file).toLowerCase();
    res.writeHead(200, { 'Content-Type': MIME[ext] || 'application/octet-stream',
      'Cache-Control': ['.html', '.css', '.js'].includes(ext) ? 'no-cache' : 'public, max-age=3600' });
    fs.createReadStream(file).pipe(res);
  });
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  if (!url.pathname.startsWith('/api/')) return serveStatic(req, res, decodeURIComponent(url.pathname));
  const r = routes.find((x) => x.method === req.method && x.re.test(url.pathname));
  if (!r) return send(res, 404, { error: 'Endpoint not found.' });
  const m = r.re.exec(url.pathname);
  const params = Object.fromEntries(r.keys.map((k, i) => [k, decodeURIComponent(m[i + 1])]));
  // allow token via query for file downloads
  if (!req.headers.authorization && url.searchParams.get('token')) req.headers.authorization = 'Bearer ' + url.searchParams.get('token');
  const ctx = { req, params, query: url.searchParams, user: authUser(req), body: () => readBody(req) };
  try {
    const out = await r.handler(ctx);
    if (out && out.__raw) return send(res, 200, out.__raw, out.headers);
    send(res, 200, out);
  } catch (e) {
    if (e instanceof HttpError) return send(res, e.status, { error: e.message });
    console.error('[server]', req.method, url.pathname, e);
    send(res, 500, { error: 'The server hit an unexpected error. Please try again.' });
  }
});

if (require.main === module) {
  server.listen(PORT, () => {
    console.log(`\n  Gadedly is running →  http://localhost:${PORT}`);
    console.log(`  Public URL (QR codes) → ${PUBLIC_URL || 'not set — taken from each request (set PUBLIC_URL in production)'}\n`);
    console.log('  Demo accounts');
    console.log('   customer   customer@gadedly.com / demo1234');
    console.log('   store      raytex@gadedly.com   / store1234   (also texmar, shatta, elgabry, elkhawaga)');
    console.log('   craftsman  karim@gadedly.com    / craft1234   (also hassan, sherif, omar, mahmoud)');
    console.log('   designer   designer@gadedly.com / design1234  (also sara, omar.tarek)');
    console.log('   admin      admin@gadedly.com    / admin1234\n');
  });
}
module.exports = { server, STEPS };
