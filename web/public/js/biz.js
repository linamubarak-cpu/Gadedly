/* Gadedly — business dashboards: store owner (mockup 12), craftsman (mockup 13), interior designer, shared order/booking screens */
'use strict';

const BIZ_ROLES = ['owner', 'craftsman', 'designer', 'admin'];
const ROLE_LABEL = { owner: 'Store owner', craftsman: 'Craftsman', designer: 'Interior designer', admin: 'Administrator', customer: 'Customer' };
const BIZ_NAV = {
  owner: [['', 'dashboard', 'Dashboard'], ['store', 'store', 'My Store'], ['products', 'swatch', 'Products'], ['orders', 'receipt', 'Orders'], ['analytics', 'chart', 'Analytics'], ['reviews', 'star', 'Reviews'], ['notifications', 'bell', 'Notifications'], ['settings', 'settings', 'Settings']],
  craftsman: [['', 'dashboard', 'Dashboard'], ['services', 'calendar', 'My Services'], ['orders', 'receipt', 'Orders'], ['portfolio', 'briefcase', 'Portfolio'], ['reviews', 'star', 'Reviews'], ['notifications', 'bell', 'Notifications'], ['settings', 'settings', 'Settings']],
  designer: [['', 'dashboard', 'Dashboard'], ['consultations', 'calendar', 'Consultations'], ['portfolio', 'briefcase', 'Portfolio'], ['reviews', 'star', 'Reviews'], ['notifications', 'bell', 'Notifications'], ['settings', 'settings', 'Settings']],
  admin: [['', 'dashboard', 'Overview'], ['users', 'users', 'Users'], ['stores', 'store', 'Stores'], ['craftsmen', 'sofa', 'Craftsmen'], ['designers', 'palette', 'Designers'], ['orders', 'receipt', 'Orders'], ['bookings', 'calendar', 'Bookings'], ['fabrics', 'swatch', 'Fabrics'], ['reviews', 'star', 'Reviews'], ['notifications', 'bell', 'Notifications'], ['data', 'download', 'Data & Excel']],
};
function bizWho() {
  const u = Store.user;
  if (u.role === 'owner') { const s = Store.store(u.storeId); return `<img src="${asset(s?.logo)}" alt=""><div><b>${esc(s?.name || 'My store')}</b><small>${esc(u.name)} · Store owner</small></div>`; }
  if (u.role === 'craftsman') { const p = Store.personById(u.personId); return `<img src="${asset(p?.photo)}" alt=""><div><b>${esc(p?.name || u.name)}</b><small>${esc(p?.role || 'Craftsman')}</small></div>`; }
  if (u.role === 'designer') { const d = Store.designer(u.designerId); return `${mono(d?.name || u.name, d?.color || '#1E4A3B', 38)}<div><b>${esc(d?.name || u.name)}</b><small>Interior designer</small></div>`; }
  return `<span class="bot-ic" style="width:38px;height:38px">${icon('shield')}</span><div><b>${esc(u.name)}</b><small>Administrator</small></div>`;
}
function bizShell(active, title, sub, content, actions = '') {
  const nav = BIZ_NAV[Store.role()] || [];
  const href = (k) => (k === 'notifications' ? '#/notifications' : '#/biz' + (k ? '/' + k : ''));
  $('#main').innerHTML = `<div class="dash">
    <aside class="dash-side" aria-label="Dashboard">${`<div class="who">${bizWho()}</div>`}
      ${nav.map(([k, ic, l]) => `<a href="${href(k)}" class="${active === k ? 'on' : ''}">${icon(ic)}${l}${k === 'notifications' && Store.unread ? `<span class="cnt">${Store.unread}</span>` : ''}</a>`).join('')}
      <div class="sp"></div><a href="#/">${icon('home')}View marketplace</a><a href="#/" data-act="logout">${icon('logout')}Logout</a></aside>
    <section class="dash-main"><nav class="dash-nav-m">${nav.map(([k, , l]) => `<a href="${href(k)}" class="${active === k ? 'on' : ''}">${l}</a>`).join('')}</nav>
      ${title ? `<div class="page-head"><div><h1 class="page-title" style="font-size:26px">${title}</h1>${sub ? `<p class="muted" style="margin-top:2px">${sub}</p>` : ''}</div><div class="row" style="flex-wrap:wrap">${actions}</div></div>` : ''}
      <div id="biz-body">${content}</div></section></div>`;
}
const tbl = (heads, rows, empty = 'Nothing here yet.') => rows.length
  ? `<div class="table-wrap"><table class="table"><thead><tr>${heads.map((h) => `<th>${h}</th>`).join('')}</tr></thead><tbody>${rows.join('')}</tbody></table></div>`
  : `<p class="muted" style="padding:14px 4px">${empty}</p>`;
const kpi = (label, value, { pre = '', suf = '', dark = false, delta = '' } = {}) => `<div class="kpi ${dark ? 'dark' : ''}" data-reveal><small>${label}</small><b data-count="${value}" data-pre="${pre}" data-suf="${suf}">${pre}0${suf}</b>${delta ? `<span class="delta">${delta}</span>` : ''}</div>`;
const live = (o) => o.status !== 'cancelled';
function seriesByDay(list, days, val) {
  const out = Array(days).fill(0); const labels = []; const start = new Date(); start.setHours(0, 0, 0, 0); start.setDate(start.getDate() - days + 1);
  for (let i = 0; i < days; i++) { const d = new Date(start); d.setDate(d.getDate() + i); labels.push(d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short' })); }
  list.forEach((x) => { const i = Math.floor((new Date(x.createdAt) - start) / 864e5); if (i >= 0 && i < days) out[i] += val(x); });
  return { values: out.map((v) => Math.round(v)), labels };
}
function salesPanel(list, title = 'Sales Overview', val = (o) => o.subtotal) {
  setTimeout(() => {
    const sel = $('#range'); if (!sel) return;
    const draw = () => { const { values, labels } = seriesByDay(list.filter(live), +sel.value, val); $('#chart').innerHTML = lineChart(values, labels); $('#range-total').textContent = egp(values.reduce((a, b) => a + b, 0)); };
    sel.addEventListener('change', draw); draw();
  });
  return `<div class="panel" data-reveal><h3><span>${title} <small class="muted" style="font-weight:600;font-size:12.5px;margin-left:6px" id="range-total"></small></span><select class="select" id="range" style="width:auto;height:34px;font-size:13px"><option value="7">Last 7 Days</option><option value="30" selected>Last 30 Days</option><option value="90">Last 90 Days</option></select></h3><div id="chart"></div></div>`;
}
const custCell = (name) => `<div class="cell"><span class="avatar" style="width:32px;height:32px;font-size:12px">${initials(name)}</span>${esc(name)}</div>`;
const orderItemsText = (o) => o.items.map((i) => (i.kind === 'piece' ? `${i.name} × ${i.qty}` : `${i.name} · ${i.meters} m`)).join(', ');
function ordersTable(orders, { store = false, craftsman = true } = {}) {
  return tbl(['Order', 'Customer', ...(store ? ['Store'] : []), 'Items', ...(craftsman ? ['Craftsman'] : []), 'Total', 'Status', ''],
    orders.map((o) => `<tr><td><b>${o.id}</b><br><small class="muted">${fmtDate(o.createdAt)}</small></td><td>${custCell(o.customerName)}</td>${store ? `<td>${esc(Store.store(o.storeId)?.name || '')}</td>` : ''}
      <td style="max-width:260px"><div class="ellipsis">${esc(orderItemsText(o))}</div></td>${craftsman ? `<td>${esc(o.craftsmanName || '—')}</td>` : ''}<td><b class="num">${egp(o.total)}</b></td><td>${statusChip(o)}</td><td><a class="btn btn-ghost btn-xs" href="#/biz/order/${o.id}">Open</a></td></tr>`), 'No orders yet.');
}
function bookingsTable(list) {
  return tbl(['When', 'Customer', 'Type', 'Details', 'Fee', 'Status', ''], list.map((b) => `<tr><td><b>${esc(b.date)}</b><br><small class="muted">${esc(b.slot)}</small></td><td>${custCell(b.customerName)}</td><td>${b.kind === 'designer' ? 'Consultation' : 'Quote visit'}</td>
    <td style="max-width:260px"><div class="ellipsis">${esc(b.note || '—')}</div></td><td>${egp(b.price)}</td><td>${bookingChip(b.status)}</td><td><a class="btn btn-ghost btn-xs" href="#/biz/booking/${b.id}">Open</a></td></tr>`), 'No requests yet — they appear here when customers book you.');
}
function reviewsList(reviews, emptyText) {
  return reviews.length ? reviews.map((r) => `<div style="padding:12px 0;border-bottom:1px solid var(--border)"><div class="between"><span class="row" style="gap:10px">${custCell(r.name)}</span>${rating(r.rating)}</div><p style="margin:6px 0 2px">${esc(r.text)}</p><small class="muted">${fmtDate(r.at)}${r.orderId ? ` · order ${esc(r.orderId)}` : ''}</small></div>`).join('') : `<p class="muted">${emptyText}</p>`;
}

/* ───────────── Router entry */
Router.on('/biz', () => bizRoute(''), { auth: true, roles: BIZ_ROLES, dash: true });
Router.on('/biz/:section', ({ section }) => bizRoute(section), { auth: true, roles: BIZ_ROLES, dash: true });
async function bizRoute(section) {
  bizShell(section, '', '', '<div class="sk" style="height:120px;margin-bottom:14px"></div><div class="sk" style="height:300px"></div>');
  const role = Store.role();
  const pages = { owner: OwnerPages, craftsman: CraftPages, designer: DesignerPages, admin: window.AdminPages }[role] || {};
  const fn = pages[section || 'home'] || (section === 'settings' ? SettingsPage : null);
  if (!fn) return bizShell(section, 'Not found', '', UI.empty('search', 'This section doesn’t exist', 'Pick a section from the menu.', '<a class="btn" href="#/biz">Dashboard</a>'));
  await fn();
}

/* ───────────── Store owner */
const OwnerPages = {
  async home() {
    const u = Store.user; const s = Store.store(u.storeId);
    const { orders } = await API.get('/api/orders');
    const mine = orders.filter((o) => o.storeId === u.storeId);
    const pending = mine.filter((o) => o.status === 0);
    const month = mine.filter((o) => live(o) && Date.now() - new Date(o.createdAt) < 30 * 864e5);
    bizShell('', `Welcome back, ${esc(u.name.split(' ')[0])}`, `${esc(s.name)} · here’s how your store is doing`, `
      <div class="kpis">${kpi('Total Products', Store.storeFabrics(s.id).length)}${kpi('Total Views', s.views || 0)}${kpi('Total Orders', mine.length)}${kpi('Revenue · 30 days', Math.round(month.reduce((a, o) => a + o.subtotal, 0)), { pre: 'EGP ', dark: true, delta: `${month.length} orders` })}</div>
      ${pending.length ? `<a class="card card-pad card-hover tint-beige row" href="#/biz/orders" style="margin-bottom:16px">${icon('bell').replace('<svg', '<svg width="22" height="22" style="color:var(--cognac-600)"')}<span class="grow"><b>${pending.length} new order${pending.length > 1 ? 's' : ''} waiting for confirmation</b><br><small class="muted">Confirm, assign a craftsman and hand over the fabric.</small></span>${icon('arrow').replace('<svg', '<svg width="18"')}</a>` : ''}
      <div class="dash-grid">${salesPanel(mine)}
        <div class="panel" data-reveal><h3>Top fabrics</h3>${topFabrics(mine, 5)}</div></div>
      <div class="panel" style="margin-top:16px" data-reveal><h3>Recent orders <a class="btn btn-ghost btn-xs" href="#/biz/orders">View all</a></h3>${ordersTable(mine.slice(0, 6))}</div>`,
    `<a class="btn btn-ghost btn-sm" href="#/store/${s.id}">${icon('eye')}View store</a><button class="btn btn-sm" data-act="fabric-form">${icon('plus')}Add product</button>`);
  },
  async store() {
    const s = Store.store(Store.user.storeId);
    bizShell('store', 'My Store', 'What customers see on your store page.', `<div class="dash-grid" style="align-items:start">
      <div class="panel">${storeForm(s)}</div>
      <div><div class="panel" style="padding:0;overflow:hidden">${Cards.store(s)}</div>
        <div class="panel" style="margin-top:16px"><h3>Team</h3>${Store.data.people.filter((p) => p.store === s.id).map((p) => `<div class="row" style="padding:8px 0"><img src="${asset(p.photo)}" alt="" style="width:44px;height:44px;border-radius:10px;object-fit:cover"><div class="grow"><b>${esc(p.name)}</b><div class="muted" style="font-size:12.5px">${esc(p.role)}</div></div>${rating(p.rating)}</div>`).join('')}</div>
        <div class="panel" style="margin-top:16px"><h3>Furniture pieces</h3>${Store.storePieces(s.id).map((p) => `<div class="row" style="padding:6px 0"><div style="width:64px;height:48px">${furnitureSVG(p.shape, asset(Store.fabric(p.fabric)?.image))}</div><div class="grow"><b style="font-size:13.5px">${esc(p.name)}</b><div class="muted" style="font-size:12px">${p.meters} m · labour ${egp(p.labor)}</div></div></div>`).join('')}</div></div></div>`,
    `<a class="btn btn-ghost btn-sm" href="#/store/${s.id}">${icon('eye')}Preview</a>`);
    bindStoreForm(s);
  },
  async products() {
    const s = Store.store(Store.user.storeId);
    bizShell('products', 'Products', 'Fabrics customers can buy by the meter.', productsTable(Store.storeFabrics(s.id)), `<button class="btn btn-sm" data-act="fabric-form">${icon('plus')}Add product</button>`);
  },
  async orders() {
    const { orders } = await API.get('/api/orders'); const mine = orders.filter((o) => o.storeId === Store.user.storeId);
    ordersPage('orders', mine, {});
  },
  async analytics() {
    const s = Store.store(Store.user.storeId);
    const { orders } = await API.get('/api/orders'); const mine = orders.filter((o) => o.storeId === s.id); const ok = mine.filter(live);
    const rev = ok.reduce((a, o) => a + o.subtotal, 0); const meters = ok.flatMap((o) => o.items).filter((i) => i.kind === 'fabric').reduce((a, i) => a + i.meters, 0);
    const byStatus = Store.data.steps.map((l, i) => [l, mine.filter((o) => o.status === i).length]).concat([['Cancelled', mine.length - ok.length]]);
    const max = Math.max(1, ...byStatus.map((x) => x[1]));
    bizShell('analytics', 'Analytics', 'All-time performance for your store.', `
      <div class="kpis">${kpi('Revenue', Math.round(rev), { pre: 'EGP ', dark: true })}${kpi('Avg. order value', Math.round(ok.length ? rev / ok.length : 0), { pre: 'EGP ' })}${kpi('Meters sold', Math.round(meters), { suf: ' m' })}${kpi('View → order', +(s.views ? (mine.length / s.views) * 100 : 0).toFixed(1), { suf: '%' })}</div>
      <div class="dash-grid">${salesPanel(mine, 'Revenue')}
        <div class="panel" data-reveal><h3>Orders by stage</h3><div class="bars">${byStatus.map(([l, n], i) => `<div class="b" style="--i:${i}"><em>${n}</em><i data-h="${(n / max) * 100}" style="${l === 'Cancelled' ? 'background:var(--err)' : ''}"></i><small>${esc(l.replace('Craftsman ', '').replace('Ready for ', ''))}</small></div>`).join('')}</div></div></div>
      <div class="panel" style="margin-top:16px" data-reveal><h3>Best sellers</h3>${topFabrics(mine, 10)}</div>`);
  },
  async reviews() {
    const s = Store.store(Store.user.storeId); const { reviews } = await API.get(`/api/reviews?type=store&id=${s.id}`);
    bizShell('reviews', 'Reviews', `${s.rating.toFixed(1)}★ average · ${s.reviews} ratings`, `<div class="panel">${reviewsList(reviews, 'No reviews yet. Customers can review after delivery.')}</div>`);
  },
};
function topFabrics(orders, n) {
  const m = {}; orders.filter(live).forEach((o) => o.items.forEach((i) => { const k = i.fabricId; m[k] = m[k] || { meters: 0, rev: 0 }; m[k].meters += i.kind === 'fabric' ? i.meters : 0; m[k].rev += i.total; }));
  const rows = Object.entries(m).sort((a, b) => b[1].rev - a[1].rev).slice(0, n);
  const max = Math.max(1, ...rows.map((r) => r[1].rev));
  return rows.length ? rows.map(([id, v]) => { const f = Store.fabric(id); return `<div class="row" style="padding:7px 0"><img src="${asset(f?.image)}" alt="" style="width:38px;height:38px;border-radius:8px;object-fit:cover"><div class="grow" style="min-width:0"><div class="between"><b class="ellipsis" style="font-size:13.5px">${esc(f?.name || id)}</b><b class="num" style="font-size:13px">${egp(v.rev)}</b></div><div class="progress" style="margin-top:5px"><i data-w="${(v.rev / max) * 100}"></i></div></div></div>`; }).join('') : '<p class="muted">No sales yet.</p>';
}
function productsTable(list, { showStore = false } = {}) {
  return `<div class="panel">${tbl(['Fabric', ...(showStore ? ['Store'] : []), 'Category', 'Price / m', 'Stock', 'Rating', ''], list.map((f) => `<tr><td><div class="cell"><img src="${asset(f.image)}" alt=""><div><b>${esc(f.name)}</b><br><small class="muted">${esc(f.type)}</small></div></div></td>${showStore ? `<td>${esc(Store.store(f.store)?.name)}</td>` : ''}
    <td><span class="chip">${esc(f.category)}</span></td><td><b class="num">${egp(f.price)}</b></td><td>${f.stock <= 10 ? `<span class="chip ${f.stock ? 'warn' : 'err'}">${f.stock} m</span>` : `${f.stock} m`}</td><td>${rating(f.rating || 4.7)}</td>
    <td style="white-space:nowrap"><a class="icon-btn" href="#/fabric/${f.id}" aria-label="View">${icon('eye')}</a><button class="icon-btn" data-act="fabric-form" data-id="${f.id}" aria-label="Edit">${icon('edit')}</button><button class="icon-btn" data-act="fabric-del" data-id="${f.id}" aria-label="Remove">${icon('trash')}</button></td></tr>`), 'No products yet — add your first fabric.')}</div>`;
}
function storeForm(s) {
  return `<form id="sf" novalidate>${field('tagline', 'Tagline', { value: s.tagline })}${field('subtitle', 'Short description (cards)', { value: s.subtitle || '' })}${field('about', 'About the store', { textarea: true, value: s.about, attrs: 'rows="4"' })}
    <div class="form-row">${field('phone', 'Phone', { value: s.phone })}${field('hours', 'Opening hours', { value: s.hours })}</div>${field('address', 'Address', { value: s.address })}
    <div class="form-row">${field('offer', 'Current offer (optional)', { value: s.offer || '', placeholder: 'e.g. 10% off velvet' })}<div class="field"><label>&nbsp;</label><label class="check" style="height:44px"><input type="checkbox" name="freeDelivery" ${s.freeDelivery ? 'checked' : ''}> Free delivery</label></div></div>
    ${Store.role() === 'admin' ? `<label class="check" style="margin-bottom:14px"><input type="checkbox" name="verified" ${s.verified ? 'checked' : ''}> Verified store</label>` : ''}
    <button class="btn" type="submit">Save changes</button></form>`;
}
function bindStoreForm(s, after) {
  $('#sf').addEventListener('submit', async (e) => {
    e.preventDefault(); const f = e.target;
    const v = Form.validate(f, { tagline: (x) => [V.min(3, 'Add a short tagline.')(x)], about: (x) => [V.min(20, 'Tell customers a little more (20+ characters).')(x)], phone: (x) => [V.min(7, 'Enter a phone number.')(x)], hours: (x) => [V.min(3, 'Add opening hours.')(x)], address: (x) => [V.min(8, 'Enter the full address.')(x)] });
    if (!v) return;
    v.freeDelivery = f.freeDelivery.checked; if (f.verified) v.verified = f.verified.checked;
    await Form.submit($('button[type=submit]', f), async () => { try { await API.put('/api/stores/' + s.id, v); await Store.reloadCatalog(); UI.toast('Store updated'); after ? after() : Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
  });
}
function ordersPage(active, orders, opts) {
  const tabs = [['all', 'All'], ['new', 'New'], ['active', 'In progress'], ['done', 'Delivered'], ['cancelled', 'Cancelled']];
  const last = Store.data.steps.length - 1;
  const test = { all: () => true, new: (o) => o.status === 0, active: (o) => live(o) && o.status > 0 && o.status < last, done: (o) => o.status === last, cancelled: (o) => !live(o) };
  let tab = 'all'; let q = '';
  bizShell(active, Store.role() === 'craftsman' ? 'Orders' : 'Orders', Store.role() === 'craftsman' ? 'Jobs stores have assigned to you.' : 'Every order, from confirmation to delivery.',
    `<div class="row" style="flex-wrap:wrap;margin-bottom:14px"><div class="pills" id="otabs">${tabs.map(([k, l]) => `<button class="pill ${k === tab ? 'on' : ''}" data-k="${k}">${l} <small>(${orders.filter(test[k]).length})</small></button>`).join('')}</div><input class="input" id="oq" placeholder="Search order or customer" style="max-width:240px;height:38px;margin-left:auto"></div><div class="panel" id="otbl"></div>`);
  const draw = () => { const v = q.toLowerCase(); $('#otbl').innerHTML = ordersTable(orders.filter(test[tab]).filter((o) => !v || (o.id + o.customerName + orderItemsText(o)).toLowerCase().includes(v)), opts); };
  $('#otabs').addEventListener('click', (e) => { const b = e.target.closest('[data-k]'); if (!b) return; tab = b.dataset.k; $$('#otabs .pill').forEach((x) => x.classList.toggle('on', x === b)); draw(); });
  $('#oq').addEventListener('input', debounce((e) => { q = e.target.value; draw(); }, 120));
  draw();
}

/* ───────────── Craftsman */
const CraftPages = {
  async home() {
    const u = Store.user; const p = Store.personById(u.personId);
    const [{ orders }, { bookings }] = await Promise.all([API.get('/api/orders'), API.get('/api/bookings')]);
    const jobs = orders.filter((o) => o.craftsmanId === p.id); const last = Store.data.steps.length - 1;
    const happy = new Set([...jobs.filter((o) => o.status === last).map((o) => o.userId), ...bookings.filter((b) => b.status === 'Completed').map((b) => b.customerId)]).size;
    const recent = [...jobs.map((o) => ({ at: o.createdAt, title: orderItemsText(o), who: o.customerName, chip: statusChip(o), href: '#/biz/order/' + o.id, ic: 'sofa' })),
      ...bookings.map((b) => ({ at: b.createdAt, title: b.note || 'Quote visit', who: `${b.customerName} · ${b.date}, ${b.slot}`, chip: bookingChip(b.status), href: '#/biz/booking/' + b.id, ic: 'calendar' }))].sort((a, b) => b.at.localeCompare(a.at)).slice(0, 8);
    const todo = jobs.filter((o) => live(o) && o.status >= 2 && o.status < last).length + bookings.filter((b) => b.status === 'Requested').length;
    bizShell('', `Hello, ${esc(p.name.split(' ')[0])}`, `${esc(p.role)} · ${esc(Store.store(p.store)?.name || '')}`, `
      <div class="kpis">${kpi('Total Orders', jobs.length + bookings.length)}${kpi('Rating', p.rating, { suf: '★' })}${kpi('Happy Clients', happy + p.jobs)}${kpi('Needs your action', todo, { dark: true })}</div>
      <div class="dash-grid"><div class="panel" data-reveal><h3>Recent Orders</h3>${recent.length ? recent.map((r) => `<a class="row" href="${r.href}" style="padding:10px 0;border-bottom:1px solid var(--border)"><span class="bot-ic" style="width:42px;height:42px;border-radius:10px">${icon(r.ic)}</span><div class="grow" style="min-width:0"><b class="ellipsis" style="display:block;font-size:14px">${esc(r.title)}</b><small class="muted">${esc(r.who)}</small></div>${r.chip}</a>`).join('') : '<p class="muted">No work yet.</p>'}</div>
        <div class="panel" data-reveal><h3>Earnings</h3>${salesPanelLite(jobs, bookings)}</div></div>`,
    `<a class="btn btn-ghost btn-sm" href="#/biz/portfolio">${icon('edit')}Edit services</a>`);
  },
  async services() {
    const { bookings } = await API.get('/api/bookings');
    bookingsPage('services', 'My Services', 'Quote requests and home visits customers booked with you.', bookings);
  },
  async orders() {
    const { orders } = await API.get('/api/orders'); ordersPage('orders', orders.filter((o) => o.craftsmanId === Store.user.personId), { craftsman: false, store: true });
  },
  async portfolio() {
    const p = Store.personById(Store.user.personId);
    bizShell('portfolio', 'Portfolio & pricing', 'This is what customers see on your profile.', `<div class="dash-grid" style="align-items:start"><form class="panel" id="pp" novalidate>
      ${field('role', 'Title', { value: p.role })}${field('quote', 'Motto', { value: p.quote || '', textarea: true, attrs: 'rows="2"' })}${field('skills', 'Skills (comma separated)', { value: (p.skills || []).join(', ') })}
      <div class="form-row">${field('priceFrom', 'Price from (EGP)', { type: 'number', value: p.priceFrom })}${field('priceTo', 'Price to (EGP)', { type: 'number', value: p.priceTo })}</div>${field('duration', 'Typical turnaround (days)', { value: p.duration, placeholder: 'e.g. 3-5' })}
      <button class="btn" type="submit">Save profile</button></form><div>${Cards.pro(p)}<div class="panel" style="margin-top:16px"><h3>Recent work</h3><div class="grid g3">${Store.storePieces(p.store).map((x) => `<div class="tile"><div class="img"><div class="stage">${furnitureSVG(x.shape, asset(Store.fabric(x.fabric)?.image))}</div></div><b style="font-size:13px">${esc(x.name)}</b></div>`).join('')}</div></div></div></div>`);
    $('#pp').addEventListener('submit', async (e) => {
      e.preventDefault(); const v = Form.validate(e.target, { role: (x) => [V.min(3, 'Add your title.')(x)], priceFrom: (x) => [V.num(0, 1e5, 'Enter a price.')(x)], priceTo: (x, a) => [V.num(+a.priceFrom || 0, 1e5, 'Must be at least “price from”.')(x)], duration: (x) => [V.req('Add a turnaround.')(x)] });
      if (!v) return;
      await Form.submit($('button[type=submit]', e.target), async () => { try { await API.put('/api/people/' + p.id, v); await Store.reloadCatalog(); UI.toast('Profile saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
    });
  },
  async reviews() {
    const p = Store.personById(Store.user.personId); const { reviews } = await API.get(`/api/reviews?type=craftsman&id=${p.id}`);
    bizShell('reviews', 'Reviews', `${p.rating.toFixed(1)}★ average · ${p.jobs} jobs`, `<div class="panel">${reviewsList(reviews, 'No reviews yet — customers review you after delivery or a completed visit.')}</div>`);
  },
};
function salesPanelLite(jobs, bookings) {
  const last = Store.data.steps.length - 1;
  const value = jobs.filter((o) => o.status === last).reduce((a, o) => a + o.subtotal, 0);
  const visits = bookings.filter((b) => b.status === 'Completed').reduce((a, b) => a + b.price, 0);
  const upcoming = bookings.filter((b) => b.status === 'Accepted');
  return `<div class="kv"><span>Completed jobs</span><b>${jobs.filter((o) => o.status === last).length}</b></div><div class="kv"><span>Delivered job value</span><b>${egp(value)}</b></div><div class="kv"><span>Visits & quotes</span><b>${egp(visits)}</b></div>
    <div class="divider"></div><b style="font-size:13px">Upcoming visits</b>${upcoming.length ? upcoming.map((b) => `<a class="row" href="#/biz/booking/${b.id}" style="padding:8px 0">${icon('calendar').replace('<svg', '<svg width="18" style="color:var(--green)"')}<span class="grow" style="font-size:13.5px"><b>${esc(b.date)}</b> · ${esc(b.slot)}<br><small class="muted">${esc(b.customerName)}</small></span></a>`).join('') : '<p class="muted" style="font-size:13px;margin-top:6px">Nothing scheduled.</p>'}`;
}
function bookingsPage(active, title, sub, list) {
  const tabs = ['All', 'Requested', 'Accepted', 'Completed', 'Declined', 'Cancelled']; let tab = 'All';
  bizShell(active, title, sub, `<div class="pills" id="btabs" style="margin-bottom:14px">${tabs.map((k) => `<button class="pill ${k === tab ? 'on' : ''}" data-k="${k}">${k} <small>(${list.filter((b) => k === 'All' || b.status === k).length})</small></button>`).join('')}</div><div class="panel" id="btbl"></div>`);
  const draw = () => { $('#btbl').innerHTML = bookingsTable(list.filter((b) => tab === 'All' || b.status === tab)); };
  $('#btabs').addEventListener('click', (e) => { const b = e.target.closest('[data-k]'); if (!b) return; tab = b.dataset.k; $$('#btabs .pill').forEach((x) => x.classList.toggle('on', x === b)); draw(); });
  draw();
}

/* ───────────── Interior designer */
const DesignerPages = {
  async home() {
    const d = Store.designer(Store.user.designerId); const { bookings } = await API.get('/api/bookings');
    const done = bookings.filter((b) => b.status === 'Completed');
    const upcoming = bookings.filter((b) => b.status === 'Accepted'); const req = bookings.filter((b) => b.status === 'Requested');
    bizShell('', `Hello, ${esc(d.name.split(' ')[0])}`, `${esc(d.title)} · ${egp(d.price)} per consultation`, `
      <div class="kpis">${kpi('Consultations', bookings.length)}${kpi('Rating', d.rating, { suf: '★' })}${kpi('Happy Clients', new Set(done.map((b) => b.customerId)).size + d.reviews)}${kpi('Earned', done.reduce((a, b) => a + b.price, 0), { pre: 'EGP ', dark: true })}</div>
      ${req.length ? `<a class="card card-pad card-hover tint-blue row" href="#/biz/consultations" style="margin-bottom:16px">${icon('calendar').replace('<svg', '<svg width="22" height="22" style="color:var(--info)"')}<span class="grow"><b>${req.length} new consultation request${req.length > 1 ? 's' : ''}</b><br><small class="muted">Accept or decline so the customer can plan.</small></span>${icon('arrow').replace('<svg', '<svg width="18"')}</a>` : ''}
      <div class="dash-grid">${salesPanel(done, 'Consultation income', (b) => b.price)}
        <div class="panel" data-reveal><h3>Upcoming</h3>${upcoming.length ? upcoming.map((b) => `<a class="row" href="#/biz/booking/${b.id}" style="padding:9px 0;border-bottom:1px solid var(--border)">${custCell(b.customerName)}<span class="grow"></span><small class="muted">${esc(b.date)}, ${esc(b.slot)}</small></a>`).join('') : '<p class="muted">No accepted sessions yet.</p>'}</div></div>
      <div class="panel" style="margin-top:16px" data-reveal><h3>Recent requests <a class="btn btn-ghost btn-xs" href="#/biz/consultations">View all</a></h3>${bookingsTable(bookings.slice(0, 6))}</div>`);
  },
  async consultations() {
    const { bookings } = await API.get('/api/bookings');
    bookingsPage('consultations', 'Consultations', 'Requests, sessions and the recommendations you send.', bookings);
  },
  async portfolio() {
    const d = Store.designer(Store.user.designerId);
    bizShell('portfolio', 'Portfolio', 'Your public designer profile.', `<div class="dash-grid" style="align-items:start"><form class="panel" id="dp" novalidate>
      ${field('title', 'Title', { value: d.title })}${field('bio', 'Bio', { textarea: true, value: d.bio, attrs: 'rows="5"' })}${field('styles', 'Styles (comma separated)', { value: d.styles.join(', ') })}${field('price', 'Consultation price (EGP)', { type: 'number', value: d.price })}
      <button class="btn" type="submit">Save profile</button></form><div>${Cards.designer(d)}</div></div>`);
    $('#dp').addEventListener('submit', async (e) => {
      e.preventDefault(); const v = Form.validate(e.target, { title: (x) => [V.min(3, 'Add your title.')(x)], bio: (x) => [V.min(20, 'Write at least 20 characters.')(x)], price: (x) => [V.num(1, 1e5, 'Enter a price.')(x)] });
      if (!v) return;
      await Form.submit($('button[type=submit]', e.target), async () => { try { await API.put('/api/designers/' + d.id, v); await Store.reloadCatalog(); UI.toast('Profile saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
    });
  },
  async reviews() {
    const d = Store.designer(Store.user.designerId); const { reviews } = await API.get(`/api/reviews?type=designer&id=${d.id}`);
    bizShell('reviews', 'Reviews', `${d.rating.toFixed(1)}★ average`, `<div class="panel">${reviewsList(reviews, 'No reviews yet — clients review you after a completed consultation.')}</div>`);
  },
};

/* ───────────── Settings (all business roles) */
async function SettingsPage() {
  const u = Store.user; const canExport = ['owner', 'admin'].includes(u.role);
  bizShell('settings', 'Settings', 'Your account details.', `<div class="dash-grid" style="align-items:start"><div>
    <form class="panel" id="acc" novalidate><h3>Account</h3>${field('name', 'Full name', { value: u.name })}${field('phone', 'Phone', { type: 'tel', value: u.phone || '' })}${field('location', 'Location', { value: u.location || '' })}<button class="btn">Save</button></form>
    <form class="panel" id="pw" novalidate style="margin-top:16px"><h3>Password</h3>${field('current', 'Current password', { type: 'password' })}${field('next', 'New password', { type: 'password', hint: '8+ characters with letters and numbers.' })}<button class="btn">Update password</button></form></div>
    <div><div class="panel"><h3>Signed in as</h3><div class="kv"><span>Email</span><b>${esc(u.email)}</b></div><div class="kv"><span>Role</span><b>${ROLE_LABEL[u.role]}</b></div></div>
    ${u.role !== 'admin' ? `<div class="panel" style="margin-top:16px"><h3>Share your page</h3><p class="muted" style="font-size:13.5px;margin-bottom:12px">Get a QR code customers can scan to open your ${u.role === 'owner' ? 'store' : 'profile'} — print it or add it to your social posts.</p><button class="btn btn-ghost" data-act="qr" data-path="${u.role === 'owner' ? `/#/store/${u.storeId}` : u.role === 'craftsman' ? '/#/craftsmen' : '/#/designers'}">${icon('qr')}Get QR code</button></div>` : ''}
    ${canExport ? `<div class="panel" style="margin-top:16px"><h3>Export</h3><p class="muted" style="font-size:13.5px;margin-bottom:12px">Download ${u.role === 'admin' ? 'the whole database' : 'your store, products and orders'} as an Excel workbook.</p><a class="btn btn-ghost" href="/api/export.xlsx?token=${encodeURIComponent(API.token)}" download>${icon('download')}Download Excel</a></div>` : ''}</div></div>`);
  $('#acc').addEventListener('submit', async (e) => { e.preventDefault(); const v = Form.validate(e.target, { name: (x) => [V.min(2, 'Enter your name.')(x)], phone: (x) => [V.phone(x)] }); if (!v) return; try { const r = await API.put('/api/me', v); Store.user = r.user; UI.renderChrome(); UI.toast('Saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
  $('#pw').addEventListener('submit', async (e) => { e.preventDefault(); const f = e.target; const v = Form.validate(f, { current: (x) => [V.req('Enter your current password.')(x)], next: (x) => [[x.length >= 8 && /[A-Za-z]/.test(x) && /\d/.test(x), '8+ characters with letters and numbers.']] }); if (!v) return; try { await API.post('/api/me/password', v); f.reset(); UI.toast('Password updated'); } catch (err) { Form.setError(f, 'current', err.message); } });
}

/* ───────────── Business order detail (store / craftsman / admin) */
Router.on('/biz/order/:id', async ({ id }) => {
  bizShell('orders', '', '', '<div class="sk" style="height:400px"></div>');
  const { order: o } = await API.get('/api/orders/' + encodeURIComponent(id));
  const role = Store.role(); const last = Store.data.steps.length - 1; const isLive = live(o);
  const storeSide = role === 'owner' || role === 'admin'; const craftSide = (role === 'craftsman' && o.craftsmanId === Store.user.personId) || role === 'admin';
  const s = Store.store(o.storeId);
  const team = [...Store.data.people].sort((a, b) => (b.store === o.storeId) - (a.store === o.storeId));
  let actions = '';
  if (isLive && storeSide && o.status === 0) actions += `<button class="btn" data-ord="advance">${icon('check')}Confirm order</button><button class="btn btn-ghost" style="color:var(--err)" data-ord="cancel">Decline</button>`;
  if (isLive && storeSide && o.status <= 1) actions += `<div class="field" style="margin:0;flex:1;min-width:220px"><label for="assign">Craftsman</label><div class="row"><select class="select" id="assign"><option value="">Choose a craftsman…</option>${team.map((p) => `<option value="${p.id}" ${p.id === o.craftsmanId ? 'selected' : ''}>${esc(p.name)} — ${esc(p.role)}${p.store === o.storeId ? ' (your team)' : ''}</option>`).join('')}</select><button class="btn btn-ghost" data-ord="assign">Assign</button></div></div>`;
  if (isLive && storeSide && o.status === 1) actions += `<button class="btn" data-ord="advance" ${o.craftsmanId ? '' : 'disabled title="Assign a craftsman first"'}>${icon('scissors')}Hand over fabric</button>${role === 'owner' ? `<button class="btn btn-ghost" style="color:var(--err)" data-ord="cancel">Cancel order</button>` : ''}`;
  if (isLive && craftSide && o.status >= 2 && o.status < last) actions += `<button class="btn" data-ord="advance">${icon('check')}Mark as “${esc(Store.data.steps[o.status + 1])}”</button>`;
  if (isLive && role === 'admin' && o.status < last) actions += `<button class="btn btn-ghost" style="color:var(--err)" data-ord="cancel">Cancel (admin)</button>`;
  const back = role === 'admin' ? '#/biz/orders' : '#/biz/orders';
  bizShell('orders', `Order ${esc(o.id)}`, `${esc(o.customerName)} · ${fmtDate(o.createdAt, true)}${role !== 'owner' ? ' · ' + esc(s.name) : ''}`, `<a class="back" href="${back}" style="margin-bottom:14px;display:inline-flex">${icon('back')} All orders</a>
    <div class="dash-grid" style="align-items:start"><div>
      ${actions ? `<div class="panel tint-green" style="margin-bottom:16px"><h3>Next step</h3><div class="row" style="flex-wrap:wrap;align-items:flex-end;gap:10px">${actions}</div>
        <p class="muted" style="font-size:12.5px;margin-top:10px">${o.status <= 1 ? 'Store: confirm → assign a craftsman → hand over the fabric. The craftsman then moves the order to delivery.' : 'Each update notifies the customer instantly.'}</p></div>` : ''}
      <div class="panel"><h3>Items</h3>${o.items.map((i) => `<div class="line-item"><div class="im">${itemThumb(i)}</div><div><b>${esc(i.name)}</b><div class="muted" style="font-size:12.5px">${i.kind === 'piece' ? `in ${esc(i.fabricName)} × ${i.qty}` : `${i.meters} m × ${egp(i.unitPrice)}`}</div></div><b class="num">${egp(i.total)}</b></div>`).join('')}
        <div class="kv"><span>Subtotal</span><b>${egp(o.subtotal)}</b></div><div class="kv"><span>Delivery</span><b>${egp(o.delivery)}</b></div>${role !== 'craftsman' ? `<div class="kv"><span>Platform commission</span><b>− ${egp(o.commission || 0)}</b></div>` : ''}<div class="kv total"><span>Customer paid</span><b>${egp(o.total)}</b></div></div>
      <div class="panel" style="margin-top:16px"><h3>Messages with ${esc(o.customerName.split(' ')[0])}</h3>${threadHTML(o.messages, 'provider', 'bo-msg', 'No messages yet.')}</div>
    </div><div>
      <div class="panel"><h3>Status ${statusChip(o)}</h3>${timelineHTML(o)}</div>
      <div class="panel" style="margin-top:16px"><h3>Customer</h3><div class="row" style="margin-bottom:8px">${custCell(o.customerName)}</div><div class="kv"><span>Phone</span><b><a href="tel:${esc(o.phone)}">${esc(o.phone)}</a></b></div><div class="kv"><span>Address</span><b style="text-align:right">${esc(o.address)}</b></div>${o.notes ? `<div class="kv"><span>Notes</span><b>${esc(o.notes)}</b></div>` : ''}<div class="kv"><span>Payment</span><b>${o.payment.method === 'card' ? 'Card (simulated)' : 'Cash on delivery'}</b></div><div class="kv"><span>Craftsman</span><b>${esc(o.craftsmanName || 'Not assigned')}</b></div></div>
    </div></div>`);
  bindThread('bo-msg', `/api/orders/${o.id}/messages`);
  $$('[data-ord]').forEach((b) => b.addEventListener('click', async () => {
    const a = b.dataset.ord; const body = { action: a };
    if (a === 'assign') { body.personId = $('#assign').value; if (!body.personId) return UI.toast('Choose a craftsman first.', 'err'); }
    if (a === 'cancel' && !(await UI.confirm('Cancel this order?', 'The customer is notified and fabric returns to stock.', { confirm: 'Cancel order', danger: true }))) return;
    await Form.submit(b, async () => { try { await API.patch('/api/orders/' + o.id, body); UI.toast(a === 'assign' ? 'Craftsman assigned' : a === 'cancel' ? 'Order cancelled' : 'Order updated — customer notified'); await Store.reloadCatalog(); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
  }));
}, { auth: true, roles: BIZ_ROLES, dash: true });

/* ───────────── Business booking detail (craftsman / designer / admin) */
Router.on('/biz/booking/:id', async ({ id }) => {
  const role = Store.role(); const sec = role === 'designer' ? 'consultations' : role === 'admin' ? 'bookings' : 'services';
  bizShell(sec, '', '', '<div class="sk" style="height:360px"></div>');
  const { booking: b } = await API.get('/api/bookings/' + id);
  const designer = b.kind === 'designer'; const recs = b.recommendations.map((x) => Store.fabric(x)).filter(Boolean);
  let actions = '';
  if (b.status === 'Requested') actions = `${!designer ? field('price', 'Your quote (EGP)', { type: 'number', value: b.price }) : ''}<div class="row"><button class="btn" data-bk="accept">${icon('check')}Accept</button><button class="btn btn-ghost" style="color:var(--err)" data-bk="decline">Decline</button></div>`;
  else if (b.status === 'Accepted') actions = `<div class="row"><button class="btn" data-bk="complete">${icon('check')}Mark completed</button><button class="btn btn-ghost" style="color:var(--err)" data-bk="cancel">Cancel</button></div>`;
  bizShell(sec, designer ? 'Consultation' : 'Quote request', `${esc(b.customerName)} · ${esc(b.date)}, ${esc(b.slot)}`, `<a class="back" href="#/biz/${sec}" style="margin-bottom:14px;display:inline-flex">${icon('back')} Back</a>
    <div class="dash-grid" style="align-items:start"><div>
      <div class="panel"><h3>Request ${bookingChip(b.status)}</h3><div class="row" style="margin-bottom:8px">${custCell(b.customerName)}</div>
        <div class="kv"><span>When</span><b>${esc(b.date)}, ${esc(b.slot)}</b></div><div class="kv"><span>Professional</span><b>${esc(b.providerName)}</b></div><div class="kv"><span>${designer ? 'Session fee' : 'Quote'}</span><b>${egp(b.price)}</b></div>
        <div style="margin-top:10px;padding:12px;background:var(--bg);border-radius:12px"><small class="muted">Customer’s note</small><p style="margin-top:2px">${esc(b.note || 'No details provided.')}</p></div>
        ${actions ? `<form id="bk-act" style="margin-top:14px" onsubmit="return false">${actions}</form>` : ''}</div>
      ${designer && ['Accepted', 'Completed'].includes(b.status) ? `<form class="panel" id="rec" style="margin-top:16px" novalidate><h3>Recommendations</h3>${field('response', 'Your advice', { textarea: true, value: b.response, placeholder: 'Palette, fabrics, layout, finishes…', attrs: 'rows="4"' })}
        <b style="font-size:13px">Recommend fabrics <small class="muted" id="rec-n">(${b.recommendations.length} selected)</small></b><div class="swatch-pick" style="flex-wrap:wrap;margin:8px 0 14px;max-height:230px;overflow-y:auto">${Store.data.fabrics.map((f) => `<button type="button" data-rec="${f.id}" class="${b.recommendations.includes(f.id) ? 'on' : ''}" title="${esc(f.name)} · ${esc(Store.store(f.store)?.name)}"><img src="${asset(f.image)}" alt="${esc(f.name)}"></button>`).join('')}</div>
        <button class="btn" type="submit">${icon('arrow')}Send to ${esc(b.customerName.split(' ')[0])}</button></form>` : ''}
      ${!designer || !['Accepted', 'Completed'].includes(b.status) ? (recs.length ? `<div class="panel" style="margin-top:16px"><h3>Sent recommendations</h3><div class="grid g3">${recs.map((f, i) => Cards.tile(f, i)).join('')}</div></div>` : '') : ''}
    </div><div class="panel"><h3>Messages</h3>${threadHTML(b.messages, 'provider', 'bb-msg', 'No messages yet.')}</div></div>`);
  bindThread('bb-msg', `/api/bookings/${b.id}/messages`);
  $$('[data-bk]').forEach((btn) => btn.addEventListener('click', async () => {
    const a = btn.dataset.bk; const body = { action: a };
    if (a === 'accept' && $('#bk-act [name=price]')) body.price = +$('#bk-act [name=price]').value || b.price;
    if (a === 'cancel' && !(await UI.confirm('Cancel this booking?', 'The customer will be notified.', { confirm: 'Cancel booking', danger: true }))) return;
    await Form.submit(btn, async () => { try { await API.patch('/api/bookings/' + b.id, body); UI.toast('Updated — customer notified'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
  }));
  const rec = $('#rec');
  if (rec) {
    const picked = new Set(b.recommendations);
    $$('[data-rec]', rec).forEach((x) => x.addEventListener('click', () => { const k = x.dataset.rec; picked.has(k) ? picked.delete(k) : picked.size < 8 && picked.add(k); x.classList.toggle('on', picked.has(k)); $('#rec-n').textContent = `(${picked.size} selected)`; }));
    rec.addEventListener('submit', async (e) => {
      e.preventDefault(); const v = Form.validate(rec, { response: (x) => [V.min(5, 'Write a short recommendation.')(x)] }); if (!v) return;
      await Form.submit($('button[type=submit]', rec), async () => { try { await API.patch('/api/bookings/' + b.id, { action: 'recommend', response: v.response, recommendations: [...picked] }); UI.toast('Recommendations sent'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
    });
  }
}, { auth: true, roles: BIZ_ROLES, dash: true });

Router.on('/biz/reviews', () => bizRoute('reviews'), { auth: true, roles: BIZ_ROLES, dash: true });

/* ───────────── Fabric add/edit (owner + admin) */
Object.assign(Actions, {
  async 'fabric-form'(el) {
    const f = el.dataset.id ? Store.fabric(el.dataset.id) : null; const admin = Store.role() === 'admin';
    const cats = [...new Set(Store.data.fabrics.map((x) => x.category))]; const colors = [...new Set(Store.data.fabrics.map((x) => x.color))];
    const stock = [...new Set(Store.data.fabrics.map((x) => x.image).filter((i) => /^fabrics\/f\d{2}\.jpg$/.test(i)))].sort();
    let image = f?.image || ''; let imageData = null;
    UI.modal(`<h2>${f ? 'Edit product' : 'Add a product'}</h2><form id="ff" novalidate style="margin-top:14px">
      ${admin ? field('store', 'Store', { options: Store.data.stores.map((s) => [s.id, s.name]), value: f?.store || el.dataset.store || '' }) : ''}
      <div class="form-row">${field('name', 'Fabric name', { value: f?.name || '', placeholder: 'e.g. Midnight Botanical Jacquard' })}${field('price', 'Price per meter (EGP)', { type: 'number', value: f?.price || '' })}</div>
      <div class="form-row">${field('type', 'Fabric type', { value: f?.type || '', placeholder: 'e.g. Woven jacquard, upholstery weight' })}${field('palette', 'Color palette', { value: f?.palette || '', placeholder: 'e.g. Deep navy, sage, ochre' })}</div>
      ${field('description', 'Description', { textarea: true, value: f?.description || '', attrs: 'rows="3"' })}
      <div class="form-row">${field('category', 'Category', { options: cats, value: f?.category || cats[0] })}${field('color', 'Color family', { options: colors, value: f?.color || colors[0] })}</div>
      <div class="form-row">${field('composition', 'Composition', { value: f?.composition || '', placeholder: 'e.g. 60% cotton, 40% polyester' })}${field('stock', 'Stock (meters)', { type: 'number', value: f?.stock ?? 50 })}</div>
      ${field('use', 'Recommended use', { value: f?.use || 'Upholstery' })}
      <b style="font-size:13px">Photo</b><div class="swatch-pick" id="imgs" style="margin:8px 0">${stock.map((i) => `<button type="button" data-img="${i}" class="${i === image ? 'on' : ''}"><img src="${asset(i)}" alt=""></button>`).join('')}</div>
      <label class="upload">${icon('upload').replace('<svg', '<svg width="18" style="vertical-align:-4px"')} <span id="up-l">Or upload your own photo</span><input type="file" accept="image/*" id="up"></label>
      <div class="foot"><button type="button" class="btn btn-ghost" data-close>Cancel</button><button class="btn" type="submit">${f ? 'Save changes' : 'Add product'}</button></div></form>`, {
      wide: true,
      onMount: (ov, close) => {
        $$('[data-img]', ov).forEach((b) => b.addEventListener('click', () => { image = b.dataset.img; imageData = null; $$('[data-img]', ov).forEach((x) => x.classList.toggle('on', x === b)); $('#up-l', ov).textContent = 'Or upload your own photo'; }));
        $('#up', ov).addEventListener('change', async (e) => { const file = e.target.files[0]; if (!file) return; imageData = await fileToDataUrl(file); $$('[data-img]', ov).forEach((x) => x.classList.remove('on')); $('#up-l', ov).textContent = `✓ ${file.name}`; });
        $('#ff', ov).addEventListener('submit', async (e) => {
          e.preventDefault(); const form = e.target;
          const v = Form.validate(form, { name: (x) => [V.min(3, 'Give the fabric a name.')(x)], price: (x) => [V.num(1, 1e5, 'Enter a price per meter.')(x)], type: (x) => [V.min(3, 'Describe the fabric type.')(x)], description: (x) => [V.min(15, 'Write at least 15 characters.')(x)], stock: (x) => [V.num(0, 1e5, 'Enter stock in meters.')(x)] });
          if (!v) return; if (!image && !imageData) return UI.toast('Choose or upload a photo.', 'err');
          Object.assign(v, imageData ? { imageData } : { image });
          await Form.submit($('button[type=submit]', form), async () => {
            try { f ? await API.put('/api/fabrics/' + f.id, v) : await API.post('/api/fabrics', v); await Store.reloadCatalog(); close(); UI.toast(f ? 'Product updated' : 'Product added — it’s live in the store'); Router.render(); }
            catch (err) { UI.toast(err.message, 'err'); }
          });
        });
      },
    });
  },
  async 'fabric-del'(el) {
    const f = Store.fabric(el.dataset.id);
    if (!(await UI.confirm(`Remove ${f.name}?`, 'It disappears from the store and from customers’ carts. Past orders keep their record.', { confirm: 'Remove', danger: true }))) return;
    try { await API.del('/api/fabrics/' + f.id); await Store.reloadCatalog(); UI.toast('Product removed'); Router.render(); } catch (e) { UI.toast(e.message, 'err'); }
  },
});
