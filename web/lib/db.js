// Local JSON database with atomic writes. Seeds itself from data/seed.json on first run.
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const DATA_DIR = process.env.GADEDLY_DATA_DIR || path.join(__dirname, '..', 'data');
const DB_FILE = path.join(DATA_DIR, 'db.json');
const SEED_FILE = path.join(__dirname, '..', 'data', 'seed.json');

// The GitHub Pages build runs this code in the visitor's browser, where it sets fewer rounds (see web/pages/).
const PBKDF2_ROUNDS = Number(process.env.GADEDLY_PBKDF2_ROUNDS) || 120000;

function hashPassword(password, salt = crypto.randomBytes(16).toString('hex')) {
  const hash = crypto.pbkdf2Sync(password, salt, PBKDF2_ROUNDS, 32, 'sha256').toString('hex');
  return { salt, hash };
}
function verifyPassword(password, user) {
  const { hash } = hashPassword(password, user.salt);
  return crypto.timingSafeEqual(Buffer.from(hash, 'hex'), Buffer.from(user.hash, 'hex'));
}
const uid = (p = '') => p + crypto.randomBytes(6).toString('hex');
const now = () => new Date().toISOString();

const STEPS = ['Order placed', 'Order confirmed', 'Fabric picked up', 'Craftsman started work', 'In progress', 'Ready for delivery', 'Delivered'];

/** Small deterministic RNG so demo history is the same on every reset. */
function rng(seed) { let x = seed; return () => (x = (x * 16807) % 2147483647) / 2147483647; }

function seedDatabase() {
  const seed = JSON.parse(fs.readFileSync(SEED_FILE, 'utf8'));
  const mkUser = (name, email, password, role, extra = {}) => ({
    id: uid('u_'), name, email, phone: '', role, createdAt: now(), ...hashPassword(password), ...extra,
  });
  const craftEmail = { p1: 'karim', p2: 'hassan', p3: 'sherif', p4: 'omar', p5: 'mahmoud' };
  const designerEmail = { d1: 'designer', d2: 'sara', d3: 'omar.tarek' };
  const customer = mkUser('Sarah Ahmed', 'customer@gadedly.com', 'demo1234', 'customer', { phone: '+20 111 222 3333', location: 'Cairo, Egypt', addresses: ['12 Nile Corniche, Garden City, Cairo'] });
  const users = [
    customer,
    mkUser('Gadedly Admin', 'admin@gadedly.com', 'admin1234', 'admin'),
    ...seed.stores.map((s) => mkUser(`${s.name} Owner`, `${s.id}@gadedly.com`, 'store1234', 'owner', { storeId: s.id })),
    ...seed.people.map((p) => mkUser(p.name, `${craftEmail[p.id] || p.id}@gadedly.com`, 'craft1234', 'craftsman', { personId: p.id })),
    ...seed.designers.map((d) => mkUser(d.name, `${designerEmail[d.id] || d.id}@gadedly.com`, 'design1234', 'designer', { designerId: d.id })),
  ];
  const fabrics = seed.fabrics.map((f) => ({ ...f, createdAt: now(), active: true }));

  // ── demo history: delivered orders over the last 30 days + a few live ones, so dashboards have data
  const r = rng(42);
  const orders = [];
  let seq = 1000;
  const day = 864e5;
  const mkOrder = (storeId, daysAgo, status, opts = {}) => {
    const storeFabrics = fabrics.filter((f) => f.store === storeId);
    const f = storeFabrics[Math.floor(r() * storeFabrics.length)];
    const meters = [2, 3, 4.5, 5, 6, 8, 11][Math.floor(r() * 7)];
    const created = new Date(Date.now() - daysAgo * day - Math.floor(r() * 8) * 36e5);
    const person = seed.people.find((p) => p.store === storeId);
    const items = [{ kind: 'fabric', fabricId: f.id, storeId, name: f.name, image: f.image, meters, unitPrice: f.price, total: f.price * meters }];
    const subtotal = items[0].total;
    const history = [];
    for (let i = 0; i <= (status === 'cancelled' ? 0 : status); i++) history.push({ status: i, at: new Date(created.getTime() + i * 0.7 * day).toISOString() });
    if (status === 'cancelled') history.push({ status: 'cancelled', at: new Date(created.getTime() + 3600e3).toISOString(), by: 'customer' });
    return {
      id: `GD-${++seq}`, userId: customer.id, customerName: customer.name, storeId, kind: 'fabric', items, subtotal, delivery: 50,
      platformFee: Math.round(subtotal * 0.08), total: subtotal + 50 + Math.round(subtotal * 0.08), commission: Math.round(subtotal * 0.08),
      address: customer.addresses[0], phone: customer.phone, notes: '', payment: { method: r() > .5 ? 'card' : 'cod', simulated: true, last4: '4242' },
      status, history, craftsmanId: status === 'cancelled' || status < 1 ? (opts.craftsmanId || '') : person.id,
      craftsmanName: status === 'cancelled' || status < 1 ? '' : person.name, messages: opts.messages || [], createdAt: created.toISOString(), reviewed: status === 6,
    };
  };
  for (let i = 0; i < 26; i++) {
    const store = seed.stores[Math.floor(r() * seed.stores.length)].id;
    orders.push(mkOrder(i % 3 === 0 ? 'raytex' : store, 2 + Math.floor(r() * 28), 6));
  }
  orders.push(mkOrder('raytex', 1, 4, { messages: [{ from: 'customer', name: customer.name, text: 'Can you come after 5 pm?', at: new Date(Date.now() - 20 * 36e5).toISOString() }] }));
  orders.push(mkOrder('raytex', 0.5, 2));
  orders.push(mkOrder('raytex', 0.2, 0));
  orders.push(mkOrder('shatta', 3, 'cancelled'));
  orders.sort((a, b) => b.createdAt.localeCompare(a.createdAt));

  const bookings = [
    { kind: 'craftsman', providerId: 'p1', providerName: 'Karim Adel', date: 'Thu 27/11', slot: '12:00 PM', note: 'Sofa upholstery — 3-seater, torn fabric', price: 600, status: 'Accepted' },
    { kind: 'craftsman', providerId: 'p1', providerName: 'Karim Adel', date: 'Sat 29/11', slot: '4:00 PM', note: 'Chair repair — wobbly legs and sagging seat', price: 600, status: 'Requested' },
    { kind: 'craftsman', providerId: 'p1', providerName: 'Karim Adel', date: 'Mon 24/11', slot: '10:00 AM', note: 'Headboard padding', price: 600, status: 'Completed' },
    { kind: 'designer', providerId: 'd1', providerName: 'Nour El Din', date: 'Fri 28/11', slot: '2:00 PM', note: 'Living room refresh — modern & warm', price: 500, status: 'Requested' },
    { kind: 'designer', providerId: 'd1', providerName: 'Nour El Din', date: 'Tue 25/11', slot: '6:00 PM', note: 'Bedroom colour palette', price: 500, status: 'Completed',
      response: 'Go with warm whites, a sage headboard (Sage Basket Weave) and a champagne satin accent.', recommendations: ['f13', 'f09'] },
  ].map((b, i) => ({ id: uid('b_'), customerId: customer.id, customerName: customer.name, response: '', recommendations: [], messages: [], ...b,
    createdAt: new Date(Date.now() - (i + 1) * 0.6 * day).toISOString() }));

  const notifications = [
    { userId: customer.id, title: 'Welcome to Gadedly', body: 'Browse our fabric stores and give your furniture a new life.', link: '#/stores' },
  ].map((n) => ({ id: uid('n_'), read: false, at: now(), ...n }));

  return {
    version: 2,
    settings: { ...seed.settings, deliveryFee: 50, pieceDeliveryFee: 350, platformFee: 0.08 },
    stores: seed.stores.map((s, i) => ({ ...s, views: 900 + i * 377 })),
    people: seed.people,
    designers: seed.designers,
    fabrics,
    furniture: seed.furniture,
    testimonials: seed.testimonials,
    users,
    sessions: {},
    favorites: { [customer.id]: ['f01', 'f06'] },
    carts: {},
    orders,
    bookings,
    samples: [],
    reviews: [],
    notifications,
    orderSeq: seq,
  };
}

let db = null;
function load() {
  fs.mkdirSync(DATA_DIR, { recursive: true });
  if (fs.existsSync(DB_FILE)) {
    try {
      db = JSON.parse(fs.readFileSync(DB_FILE, 'utf8'));
      if ((db.version || 1) >= 2) return db;
      fs.renameSync(DB_FILE, DB_FILE + '.v1-backup-' + Date.now()); // older format → keep a copy, then re-seed
      console.log('[db] upgraded database to version 2 (old file kept as backup).');
    }
    catch (e) {
      const broken = DB_FILE + '.broken-' + Date.now();
      fs.renameSync(DB_FILE, broken);
      console.error(`[db] db.json was unreadable (${e.message}); moved to ${broken} and re-seeded.`);
    }
  }
  db = seedDatabase();
  save();
  return db;
}
function save() {
  const tmp = DB_FILE + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(db));
  fs.renameSync(tmp, DB_FILE);
}
function reset() { db = seedDatabase(); save(); return db; }
const get = () => db;

module.exports = { STEPS, load, save, reset, get, hashPassword, verifyPassword, uid, now, DATA_DIR };
