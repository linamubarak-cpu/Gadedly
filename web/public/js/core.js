/* Gadedly — core: helpers, icons, API client, state, router, toasts, modals */
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const egp = (n) => 'EGP ' + Number(n || 0).toLocaleString('en-US', { maximumFractionDigits: 2 });
const fmtDate = (iso, time = false) => new Date(iso).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric', ...(time ? { hour: '2-digit', minute: '2-digit' } : {}) });
const ago = (iso) => {
  const s = (Date.now() - new Date(iso)) / 1000;
  if (s < 60) return 'just now'; if (s < 3600) return Math.floor(s / 60) + 'm ago';
  if (s < 86400) return Math.floor(s / 3600) + 'h ago'; return Math.floor(s / 86400) + 'd ago';
};
const asset = (p) => (p ? (p.startsWith('uploads/') ? p : 'assets/' + p) : '');
const initials = (n) => String(n || '?').split(/\s+/).map((w) => w[0]).slice(0, 2).join('').toUpperCase();
const REDUCED = matchMedia('(prefers-reduced-motion: reduce)').matches;
const debounce = (fn, ms) => { let t; return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); }; };

/* ─────────── Icons (24×24 stroke) */
const ICONS = {
  search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
  heart: '<path d="M12 20s-7.5-4.6-9.2-9.4C1.7 7.3 3.9 4 7.3 4c2 0 3.6 1.1 4.7 2.7C13.1 5.1 14.7 4 16.7 4c3.4 0 5.6 3.3 4.5 6.6C19.5 15.4 12 20 12 20Z"/>',
  bag: '<path d="M5 8h14l-1.2 11.2a2 2 0 0 1-2 1.8H8.2a2 2 0 0 1-2-1.8L5 8Z"/><path d="M9 8V6.5a3 3 0 0 1 6 0V8"/>',
  bell: '<path d="M6 16V11a6 6 0 1 1 12 0v5l1.5 2h-15L6 16Z"/><path d="M10 20.5a2 2 0 0 0 4 0"/>',
  user: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  home: '<path d="M3 11 12 4l9 7"/><path d="M5 10v10h14V10"/><path d="M10 20v-5h4v5"/>',
  store: '<path d="M4 9.5 5.5 4h13L20 9.5"/><path d="M4 9.5a2.7 2.7 0 0 0 5.3 0 2.7 2.7 0 0 0 5.4 0 2.7 2.7 0 0 0 5.3 0"/><path d="M5 11v9h14v-9"/><path d="M10 20v-5h4v5"/>',
  layers: '<path d="m12 3 9 5-9 5-9-5 9-5Z"/><path d="m3 13 9 5 9-5"/>',
  sofa: '<path d="M4 11V8a3 3 0 0 1 3-3h10a3 3 0 0 1 3 3v3"/><path d="M2 13a2 2 0 0 1 4 0v2h12v-2a2 2 0 0 1 4 0v4a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2v-4Z"/><path d="M5 19v2M19 19v2"/>',
  arrow: '<path d="M5 12h14"/><path d="m13 6 6 6-6 6"/>',
  back: '<path d="M19 12H5"/><path d="m11 18-6-6 6-6"/>',
  x: '<path d="M6 6l12 12M18 6 6 18"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  minus: '<path d="M5 12h14"/>',
  star: '<path d="m12 3.5 2.6 5.4 5.9.8-4.3 4.1 1 5.9L12 17l-5.2 2.7 1-5.9-4.3-4.1 5.9-.8L12 3.5Z"/>',
  pin: '<path d="M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21Z"/><circle cx="12" cy="9.5" r="2.5"/>',
  phone: '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2Z"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  shield: '<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6l-8-3Z"/><path d="m8.5 12 2.5 2.5 4.5-5"/>',
  truck: '<path d="M3 6h11v10H3z"/><path d="M14 9h4l3 3v4h-7"/><circle cx="7" cy="17.5" r="1.8"/><circle cx="17" cy="17.5" r="1.8"/>',
  scissors: '<circle cx="6" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="M8.1 8.1 20 20M8.1 15.9 20 4"/>',
  ruler: '<path d="m3 17 14-14 4 4L7 21l-4-4Z"/><path d="m7 13 2 2M10 10l2 2M13 7l2 2"/>',
  sparkle: '<path d="M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6"/>',
  compare: '<path d="M8 3v18M16 3v18"/><path d="m4 7 4-4 4 4M12 17l4 4 4-4"/>',
  box: '<path d="m12 3 8 4.5v9L12 21l-8-4.5v-9L12 3Z"/><path d="m4 7.5 8 4.5 8-4.5M12 12v9"/>',
  receipt: '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2V3Z"/><path d="M9 8h6M9 12h6M9 16h4"/>',
  chart: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  users: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><circle cx="17" cy="9" r="2.5"/><path d="M16 14.2a5 5 0 0 1 6 4.8"/>',
  grid: '<rect x="4" y="4" width="7" height="7" rx="1.5"/><rect x="13" y="4" width="7" height="7" rx="1.5"/><rect x="4" y="13" width="7" height="7" rx="1.5"/><rect x="13" y="13" width="7" height="7" rx="1.5"/>',
  edit: '<path d="M4 20h4L19 9l-4-4L4 16v4Z"/><path d="m13.5 6.5 4 4"/>',
  trash: '<path d="M4 7h16M10 11v6M14 11v6"/><path d="M6 7l1 13h10l1-13M9 7V4h6v3"/>',
  logout: '<path d="M15 4h4v16h-4"/><path d="M10 8l-4 4 4 4M6 12h10"/>',
  qr: '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3h-3zM20 14v1M14 20h1M17 17h3v3h-3z"/>',
  share: '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="m8.6 13.5 6.8 4M15.4 6.5l-6.8 4"/>',
  copy: '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/>',
  download: '<path d="M12 4v11"/><path d="m7 10 5 5 5-5"/><path d="M5 20h14"/>',
  upload: '<path d="M12 20V9"/><path d="m7 13 5-5 5 5"/><path d="M5 4h14"/>',
  card: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 10h18M7 15h3"/>',
  cash: '<rect x="2.5" y="6" width="19" height="12" rx="2"/><circle cx="12" cy="12" r="2.5"/><path d="M6 9.5v5M18 9.5v5"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 7.5v.5"/>',
  alert: '<path d="M12 3 2 20h20L12 3Z"/><path d="M12 10v4M12 17v.5"/>',
  eye: '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/>',
  eyeoff: '<path d="M3 3l18 18"/><path d="M10.6 5.1A10 10 0 0 1 12 5c6.4 0 10 7 10 7a17 17 0 0 1-3 3.8M6.6 6.6A17 17 0 0 0 2 12s3.6 7 10 7a9.7 9.7 0 0 0 5.4-1.6"/><path d="M9.9 9.9a3 3 0 0 0 4.2 4.2"/>',
  filter: '<path d="M4 5h16l-6 8v6l-4-2v-4L4 5Z"/>',
  settings: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1Z"/>',
  swatch: '<rect x="3" y="3" width="8" height="18" rx="2"/><path d="M11 7.5 15.5 5l4 7L11 17"/><circle cx="7" cy="17" r="1"/>',
  package: '<path d="M3 7.5 12 3l9 4.5v9L12 21l-9-4.5v-9Z"/><path d="m3 7.5 9 4.5 9-4.5M7.5 5.2l9 4.6"/>',
  menu: '<path d="M4 7h16M4 12h16M4 17h16"/>',
  refresh: '<path d="M20 11a8 8 0 0 0-14.3-4.5L4 8"/><path d="M4 4v4h4"/><path d="M4 13a8 8 0 0 0 14.3 4.5L20 16"/><path d="M20 20v-4h-4"/>',
  quote: '<path d="M7 11H4V7h4v4l-2 5M17 11h-3V7h4v4l-2 5"/>',
  wand: '<path d="m4 20 11-11M15 4v3M19.5 5.5l-2 2M20 10h-3M13.5 6.5l4 4"/>',
  chat: '<path d="M4 5h16v11H8l-4 4V5Z"/>',
  bot: '<rect x="4" y="8" width="16" height="11" rx="3"/><path d="M12 4v4M8.5 13h.01M15.5 13h.01M9 16.5h6"/>',
  calendar: '<rect x="3.5" y="5" width="17" height="15" rx="2"/><path d="M3.5 10h17M8 3v4M16 3v4"/>',
  briefcase: '<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M9 7V5h6v2M3 13h18"/>',
  image: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="2"/><path d="m21 16-5-5L5 20"/>',
  wallet: '<rect x="3" y="6" width="18" height="14" rx="2"/><path d="M3 10h18M16 15h2"/>',
  verify: '<path d="m12 3 2.4 1.8 3-.2.8 2.9 2.4 1.8-1 2.8 1 2.8-2.4 1.8-.8 2.9-3-.2L12 21l-2.4-1.8-3 .2-.8-2.9-2.4-1.8 1-2.8-1-2.8 2.4-1.8.8-2.9 3 .2L12 3Z"/><path d="m8.8 12 2.2 2.2 4.2-4.4"/>',
  palette: '<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.6-.9 1.2-1.8-.5-1 .2-2.2 1.3-2.2H17a4 4 0 0 0 4-4c0-5.5-4-10-9-10Z"/><circle cx="7.5" cy="11" r="1"/><circle cx="10.5" cy="7" r="1"/><circle cx="15" cy="7.5" r="1"/>',
  gift: '<rect x="3" y="8" width="18" height="4" rx="1"/><path d="M5 12v8h14v-8M12 8v12M12 8c-2 0-4-1-4-2.5S10 3 12 8Zm0 0c2 0 4-1 4-2.5S14 3 12 8Z"/>',
  dashboard: '<rect x="3.5" y="3.5" width="7" height="9" rx="1.5"/><rect x="13.5" y="3.5" width="7" height="5" rx="1.5"/><rect x="13.5" y="11.5" width="7" height="9" rx="1.5"/><rect x="3.5" y="15.5" width="7" height="5" rx="1.5"/>',
};
const icon = (name, cls = '') => `<svg class="${cls}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICONS[name] || ''}</svg>`;
const starIcon = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m12 3.5 2.6 5.4 5.9.8-4.3 4.1 1 5.9L12 17l-5.2 2.7 1-5.9-4.3-4.1 5.9-.8L12 3.5Z"/></svg>';
const stars = (r) => `<span class="stars" aria-label="Rated ${r} out of 5">${starIcon}${Number(r).toFixed(1)}</span>`;

/* ─────────── API client */
const API = {
  token: localStorage.getItem('gadedly.token'),
  async req(method, url, body) {
    let res;
    try {
      res = await fetch(url, { method, headers: { 'Content-Type': 'application/json', ...(this.token ? { Authorization: 'Bearer ' + this.token } : {}) },
        body: body ? JSON.stringify(body) : undefined });
    } catch {
      throw new Error('Cannot reach the Gadedly server. Make sure it is running (node server.js) and try again.');
    }
    const data = await res.json().catch(() => ({}));
    if (res.status === 401 && this.token && !url.includes('/auth/')) { Store.signOutLocal(); }
    if (!res.ok) { const e = new Error(data.error || `Request failed (${res.status}).`); e.status = res.status; throw e; }
    return data;
  },
  get(u) { return this.req('GET', u); }, post(u, b) { return this.req('POST', u, b || {}); },
  put(u, b) { return this.req('PUT', u, b); }, patch(u, b) { return this.req('PATCH', u, b); }, del(u) { return this.req('DELETE', u); },
  setToken(t) { this.token = t; t ? localStorage.setItem('gadedly.token', t) : localStorage.removeItem('gadedly.token'); },
};

/* ─────────── File downloads (Excel, QR codes): fetched and saved here rather than left to the browser, because in the
   GitHub Pages build the server runs in a service worker and browsers send <a download> links straight to the network. */
document.addEventListener('click', async (e) => {
  const a = e.target.closest && e.target.closest('a[download][href^="api/"]');
  if (!a || e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
  e.preventDefault();
  try {
    const res = await fetch(a.getAttribute('href'), { headers: API.token ? { Authorization: 'Bearer ' + API.token } : {} });
    if (!res.ok) throw new Error((await res.json().catch(() => ({}))).error || `Download failed (${res.status}).`);
    const name = /filename="([^"]+)"/.exec(res.headers.get('Content-Disposition') || '')?.[1] || a.getAttribute('download') || 'gadedly-download';
    const url = URL.createObjectURL(await res.blob());
    const link = Object.assign(document.createElement('a'), { href: url, download: name });
    document.body.appendChild(link); link.click(); link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 30000);
  } catch (err) { UI.toast(err.message || 'Download failed.', 'err'); }
});

/* ─────────── App state */
const Store = {
  data: null, user: null, favorites: [], cart: [], unread: 0,
  compare: JSON.parse(localStorage.getItem('gadedly.compare') || '[]'),
  recent: JSON.parse(localStorage.getItem('gadedly.recent') || '[]'),
  searches: JSON.parse(localStorage.getItem('gadedly.searches') || '[]'),
  async boot() {
    this.data = await API.get('api/bootstrap');
    if (API.token) { try { await this.refreshMe(); } catch { this.signOutLocal(); } }
  },
  async refreshMe() {
    const me = await API.get('api/me');
    this.user = me.user; this.favorites = me.favorites; this.cart = me.cart; this.unread = me.unread;
  },
  async reloadCatalog() { this.data = await API.get('api/bootstrap'); },
  signOutLocal() { API.setToken(null); this.user = null; this.favorites = []; this.cart = []; this.unread = 0; },
  store: (id) => Store.data.stores.find((s) => s.id === id),
  fabric: (id) => Store.data.fabrics.find((f) => f.id === id),
  piece: (id) => Store.data.furniture.find((p) => p.id === id),
  person: (storeId) => Store.data.people.find((p) => p.store === storeId),
  personById: (id) => Store.data.people.find((p) => p.id === id),
  designer: (id) => Store.data.designers.find((d) => d.id === id),
  role() { return this.user?.role || 'guest'; },
  isBiz() { return ['owner', 'craftsman', 'designer', 'admin'].includes(this.role()); },
  storeFabrics: (id) => Store.data.fabrics.filter((f) => f.store === id),
  storePieces: (id) => Store.data.furniture.filter((p) => p.store === id),
  pushRecent(id) { this.recent = [id, ...this.recent.filter((x) => x !== id)].slice(0, 8); localStorage.setItem('gadedly.recent', JSON.stringify(this.recent)); },
  pushSearch(q) { q = q.trim(); if (!q) return; this.searches = [q, ...this.searches.filter((x) => x.toLowerCase() !== q.toLowerCase())].slice(0, 6); localStorage.setItem('gadedly.searches', JSON.stringify(this.searches)); },
  saveCompare() { localStorage.setItem('gadedly.compare', JSON.stringify(this.compare)); },
  cartCount() { return this.cart.length; },
  itemPrice(it) {
    if (it.kind === 'fabric') { const f = this.fabric(it.fabricId); return f ? f.price * it.meters : 0; }
    const p = this.piece(it.pieceId), f = this.fabric(it.fabricId);
    return p && f ? (p.labor + f.price * p.meters) * (it.qty || 1) : 0;
  },
  async saveCart(items) {
    const prev = this.cart; this.cart = items; UI.updateBadges();
    try { const r = await API.put('api/cart', { items }); this.cart = r.cart; }
    catch (e) { this.cart = prev; UI.updateBadges(); throw e; }
    UI.updateBadges();
  },
};

/* ─────────── Router (hash based) */
const Router = {
  routes: [],
  on(pattern, handler, opts = {}) {
    const keys = [];
    const re = new RegExp('^' + pattern.replace(/:(\w+)/g, (_, k) => { keys.push(k); return '([^/?]+)'; }) + '/?$');
    this.routes.push({ re, keys, handler, opts });
  },
  current: '',
  go(hash) { if (location.hash === hash) this.render(); else location.hash = hash; },
  async render() {
    const raw = location.hash.slice(1) || '/';
    const [path, qs] = raw.split('?');
    const query = new URLSearchParams(qs || '');
    const r = this.routes.find((x) => x.re.test(path)) || this.routes.find((x) => x.opts.notFound);
    const m = r.re.exec(path) || [];
    const params = Object.fromEntries(r.keys.map((k, i) => [k, decodeURIComponent(m[i + 1] || '')]));
    if (r.opts.auth && !Store.user) { this.go('#/login?next=' + encodeURIComponent('#' + raw)); return; }
    if (r.opts.roles && !r.opts.roles.includes(Store.user.role)) { UI.toast('That area is not available for your account.', 'err'); this.go('#/'); return; }
    const sameBase = this.current.split('?')[0] === path;
    this.current = raw;
    UI.closeMenus();
    const swap = async () => {
      document.body.classList.toggle('in-dash', !!r.opts.dash);
      try { await r.handler(params, query); }
      catch (e) { console.error(e); $('#main').innerHTML = UI.errorState(e.message); }
      UI.afterRender(r.opts);
      if (!sameBase) { window.scrollTo({ top: 0, behavior: 'instant' }); }
    };
    if (document.startViewTransition && !REDUCED && !sameBase) {
      const vt = document.startViewTransition(swap);
      vt.ready.catch(() => {}); vt.finished.catch(() => {});
      await vt.updateCallbackDone.catch(() => {});
    }
    else await swap();
  },
};

/* ─────────── Toasts & modals */
const UI = {};
UI.toast = (msg, type = 'ok', action) => {
  const el = document.createElement('div');
  el.className = `toast ${type}`;
  el.innerHTML = `${icon(type === 'err' ? 'alert' : 'check')}<span>${esc(msg)}</span>${action ? `<a href="${action.href}">${esc(action.label)}</a>` : ''}`;
  $('#toasts').append(el);
  const kill = () => { el.classList.add('out'); setTimeout(() => el.remove(), 300); };
  setTimeout(kill, type === 'err' ? 5200 : 3400);
  el.addEventListener('click', kill);
};
UI.modal = (html, { wide = false, onMount } = {}) => {
  const ov = document.createElement('div');
  ov.className = 'overlay';
  ov.innerHTML = `<div class="modal ${wide ? 'wide' : ''}" role="dialog" aria-modal="true"><button class="icon-btn x" data-close aria-label="Close">${icon('x')}</button>${html}</div>`;
  const prevFocus = document.activeElement;
  const close = () => { ov.classList.add('closing'); document.removeEventListener('keydown', onKey); setTimeout(() => { ov.remove(); prevFocus?.focus?.(); }, 260); };
  const onKey = (e) => {
    if (e.key === 'Escape') close();
    if (e.key === 'Tab') { // focus trap
      const f = $$('button, [href], input, select, textarea', ov).filter((x) => !x.disabled && x.offsetParent);
      if (!f.length) return;
      if (e.shiftKey && document.activeElement === f[0]) { e.preventDefault(); f[f.length - 1].focus(); }
      else if (!e.shiftKey && document.activeElement === f[f.length - 1]) { e.preventDefault(); f[0].focus(); }
    }
  };
  ov.addEventListener('click', (e) => { if (e.target === ov || e.target.closest('[data-close]')) close(); });
  document.addEventListener('keydown', onKey);
  $('#modal-root').append(ov);
  setTimeout(() => ($('input, select, textarea', ov) || $('.modal', ov)).focus?.(), 60);
  onMount?.(ov, close);
  return { el: ov, close };
};
UI.confirm = (title, text, { confirm = 'Confirm', danger = false } = {}) => new Promise((resolve) => {
  let done = false;
  const m = UI.modal(`<h2>${esc(title)}</h2><p class="muted">${esc(text)}</p><div class="foot"><button class="btn btn-ghost" data-no>Keep it</button><button class="btn ${danger ? 'btn-danger' : ''}" data-yes>${esc(confirm)}</button></div>`, {
    onMount: (ov, close) => {
      $('[data-yes]', ov).onclick = () => { done = true; resolve(true); close(); };
      $('[data-no]', ov).onclick = () => { done = true; resolve(false); close(); };
      new MutationObserver((_, obs) => { if (!ov.isConnected) { obs.disconnect(); if (!done) resolve(false); } }).observe($('#modal-root'), { childList: true });
    },
  });
  return m;
});
UI.errorState = (msg) => `<div class="page page-pad"><div class="wrap"><div class="empty"><div class="art">${icon('alert')}</div><h3>We couldn’t load this page</h3><p>${esc(msg)}</p><button class="btn" onclick="Router.render()">${icon('refresh')}Try again</button></div></div></div>`;
UI.empty = (ic, title, text, cta) => `<div class="empty"><div class="art">${icon(ic)}</div><h3>${esc(title)}</h3><p>${esc(text)}</p>${cta || ''}</div>`;

/* Form helpers: validation with inline messages */
const Form = {
  values(form) { return Object.fromEntries(new FormData(form).entries()); },
  setError(form, name, msg) {
    const f = form.querySelector(`[name="${name}"]`)?.closest('.field');
    if (!f) return UI.toast(msg, 'err');
    f.classList.add('err'); const m = $('.msg', f); if (m) m.textContent = msg;
  },
  clear(form) { $$('.field.err', form).forEach((f) => f.classList.remove('err')); },
  validate(form, rules) {
    this.clear(form); const v = this.values(form); let first = null;
    for (const [name, checks] of Object.entries(rules)) {
      for (const [ok, msg] of checks(v[name] ?? '', v)) {
        if (!ok) { this.setError(form, name, msg); first = first || name; break; }
      }
    }
    if (first) form.querySelector(`[name="${first}"]`)?.focus();
    return first ? null : v;
  },
  async submit(btn, fn) {
    btn.classList.add('is-loading');
    try { return await fn(); } finally { btn.classList.remove('is-loading'); }
  },
};
const field = (name, label, { type = 'text', value = '', placeholder = '', hint = '', attrs = '', textarea = false, options = null } = {}) => {
  let control;
  if (textarea) control = `<textarea class="textarea" id="f-${name}" name="${name}" placeholder="${esc(placeholder)}" ${attrs}>${esc(value)}</textarea>`;
  else if (options) control = `<select class="select" id="f-${name}" name="${name}" ${attrs}>${options.map((o) => { const [v, l] = Array.isArray(o) ? o : [o, o]; return `<option value="${esc(v)}" ${String(v) === String(value) ? 'selected' : ''}>${esc(l)}</option>`; }).join('')}</select>`;
  else if (type === 'password') control = `<div class="pw-wrap"><input class="input" id="f-${name}" name="${name}" type="password" value="${esc(value)}" placeholder="${esc(placeholder)}" ${attrs}><button type="button" class="icon-btn" data-act="pw-toggle" aria-label="Show password">${icon('eye')}</button></div>`;
  else control = `<input class="input" id="f-${name}" name="${name}" type="${type}" value="${esc(value)}" placeholder="${esc(placeholder)}" ${attrs}>`;
  return `<div class="field"><label for="f-${name}">${esc(label)}</label>${control}${hint ? `<span class="hint">${esc(hint)}</span>` : ''}<span class="msg" role="alert"></span></div>`;
};
const V = {
  req: (m) => (v) => [String(v).trim().length > 0, m],
  min: (n, m) => (v) => [String(v).trim().length >= n, m],
  email: (v) => [/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(String(v).trim()), 'Please enter a valid email address.'],
  phone: (v) => [!v || /^[+\d][\d\s-]{6,}$/.test(String(v).trim()), 'Please enter a valid phone number.'],
  num: (min, max, m) => (v) => [v !== '' && !isNaN(v) && +v >= min && +v <= max, m],
};

/* Image file → compressed data URL */
function fileToDataUrl(file, maxSide = 1200) {
  return new Promise((resolve, reject) => {
    if (!/^image\/(png|jpe?g|webp)$/.test(file.type)) return reject(new Error('Please choose a PNG, JPG or WEBP image.'));
    const img = new Image(); const url = URL.createObjectURL(file);
    img.onload = () => {
      const s = Math.min(1, maxSide / Math.max(img.width, img.height));
      const c = document.createElement('canvas'); c.width = Math.round(img.width * s); c.height = Math.round(img.height * s);
      c.getContext('2d').drawImage(img, 0, 0, c.width, c.height); URL.revokeObjectURL(url);
      resolve(c.toDataURL('image/jpeg', 0.86));
    };
    img.onerror = () => reject(new Error('That image could not be read.'));
    img.src = url;
  });
}
