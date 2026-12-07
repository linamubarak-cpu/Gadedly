/* Gadedly — admin console: manage users, stores, craftsmen, designers, orders, bookings, fabrics, reviews & data */
'use strict';

const verifyToggle = (type, id, on) => `<label class="check" style="font-size:13px"><input type="checkbox" data-verify="${type}|${id}" ${on ? 'checked' : ''}> ${on ? 'Verified' : 'Unverified'}</label>`;
function bindVerify() {
  $$('[data-verify]').forEach((c) => c.addEventListener('change', async () => {
    const [type, id] = c.dataset.verify.split('|');
    try { await API.patch('/api/admin/verify', { type, id, verified: c.checked }); await Store.reloadCatalog(); c.parentElement.lastChild.textContent = c.checked ? ' Verified' : ' Unverified'; UI.toast(c.checked ? 'Marked verified' : 'Verification removed'); }
    catch (e) { c.checked = !c.checked; UI.toast(e.message, 'err'); }
  }));
}
const searchBox = (id, ph) => `<input class="input" id="${id}" placeholder="${ph}" style="max-width:260px;height:38px">`;

window.AdminPages = {
  async home() {
    const [st, { orders }, { bookings }] = await Promise.all([API.get('/api/admin/stats'), API.get('/api/orders'), API.get('/api/bookings')]);
    const max = Math.max(1, ...st.byStore.map((s) => s.revenue));
    bizShell('', 'Admin overview', 'Everything happening on Gadedly right now.', `
      <div class="kpis">${kpi('Gross sales', Math.round(st.gmv), { pre: 'EGP ', dark: true, delta: `EGP ${Math.round(st.commission).toLocaleString()} commission` })}${kpi('Orders', st.orders)}${kpi('Active orders', st.active)}${kpi('Users', st.users)}${kpi('Bookings', st.bookings)}${kpi('Live fabrics', st.fabrics)}</div>
      <div class="dash-grid">${salesPanel(orders, 'Platform sales', (o) => o.total)}
        <div class="panel" data-reveal><h3>Revenue by store</h3><div class="bars">${st.byStore.map((s, i) => `<div class="b" style="--i:${i}"><em>${s.revenue >= 1000 ? Math.round(s.revenue / 100) / 10 + 'k' : s.revenue}</em><i data-h="${(s.revenue / max) * 100}"></i><small>${esc(s.name.split(' ')[0])}</small></div>`).join('')}</div></div></div>
      <div class="dash-grid" style="margin-top:16px"><div class="panel" data-reveal><h3>Latest orders <a class="btn btn-ghost btn-xs" href="#/biz/orders">All orders</a></h3>${ordersTable(orders.slice(0, 6), { store: true, craftsman: false })}</div>
        <div class="panel" data-reveal><h3>Latest bookings <a class="btn btn-ghost btn-xs" href="#/biz/bookings">All</a></h3>${bookings.slice(0, 6).map((b) => `<a class="row" href="#/biz/booking/${b.id}" style="padding:9px 0;border-bottom:1px solid var(--border)"><span class="grow" style="font-size:13.5px"><b>${esc(b.customerName)}</b> → ${esc(b.providerName)}<br><small class="muted">${b.kind === 'designer' ? 'Consultation' : 'Quote'} · ${esc(b.date)}</small></span>${bookingChip(b.status)}</a>`).join('') || '<p class="muted">None yet.</p>'}</div></div>`,
    `<a class="btn btn-ghost btn-sm" href="/api/export.xlsx?token=${encodeURIComponent(API.token)}" download>${icon('download')}Excel</a>`);
  },

  async users() {
    const { users } = await API.get('/api/admin/users'); let q = ''; let role = 'all';
    const linkOpts = (r) => (r === 'owner' ? Store.data.stores.map((s) => [s.id, s.name]) : r === 'craftsman' ? Store.data.people.map((p) => [p.id, p.name]) : r === 'designer' ? Store.data.designers.map((d) => [d.id, d.name]) : []);
    const linkOf = (u) => u.storeId || u.personId || u.designerId || '';
    bizShell('users', 'Users', `${users.length} accounts`, `<div class="row" style="flex-wrap:wrap;margin-bottom:14px"><div class="pills" id="rtabs">${['all', 'customer', 'owner', 'craftsman', 'designer', 'admin'].map((r) => `<button class="pill ${r === role ? 'on' : ''}" data-r="${r}">${r === 'all' ? 'All' : ROLE_LABEL[r]} <small>(${users.filter((u) => r === 'all' || u.role === r).length})</small></button>`).join('')}</div><span class="grow"></span>${searchBox('uq', 'Search name or email')}</div><div class="panel" id="ut"></div>`);
    const draw = () => {
      const v = q.toLowerCase();
      $('#ut').innerHTML = tbl(['User', 'Role', 'Linked profile', 'Joined', ''], users.filter((u) => (role === 'all' || u.role === role) && (!v || (u.name + u.email).toLowerCase().includes(v))).map((u) => {
        const me = u.id === Store.user.id; const lo = linkOpts(u.role);
        return `<tr data-u="${u.id}"><td>${custCell(u.name)}<small class="muted" style="margin-left:42px">${esc(u.email)}</small></td>
          <td><select class="select" data-role style="height:36px;width:150px" ${me ? 'disabled' : ''}>${Object.entries(ROLE_LABEL).map(([k, l]) => `<option value="${k}" ${k === u.role ? 'selected' : ''}>${l}</option>`).join('')}</select></td>
          <td><select class="select" data-link style="height:36px;width:170px;${lo.length ? '' : 'visibility:hidden'}" ${me ? 'disabled' : ''}>${lo.map(([k, l]) => `<option value="${k}" ${k === linkOf(u) ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select></td>
          <td><small>${fmtDate(u.createdAt)}</small></td><td style="white-space:nowrap">${me ? '<small class="muted">You</small>' : `<button class="btn btn-xs" data-save>Save</button><button class="icon-btn" data-delu aria-label="Delete user">${icon('trash')}</button>`}</td></tr>`;
      }), 'No users match.');
    };
    $('#rtabs').addEventListener('click', (e) => { const b = e.target.closest('[data-r]'); if (!b) return; role = b.dataset.r; $$('#rtabs .pill').forEach((x) => x.classList.toggle('on', x === b)); draw(); });
    $('#uq').addEventListener('input', debounce((e) => { q = e.target.value; draw(); }, 120));
    $('#ut').addEventListener('change', (e) => { const sel = e.target.closest('[data-role]'); if (!sel) return; const ls = $('[data-link]', sel.closest('tr')); const lo = linkOpts(sel.value); ls.innerHTML = lo.map(([k, l]) => `<option value="${k}">${esc(l)}</option>`).join(''); ls.style.visibility = lo.length ? '' : 'hidden'; });
    $('#ut').addEventListener('click', async (e) => {
      const tr = e.target.closest('tr[data-u]'); if (!tr) return; const u = users.find((x) => x.id === tr.dataset.u);
      if (e.target.closest('[data-save]')) {
        const body = { role: $('[data-role]', tr).value, link: $('[data-link]', tr).value };
        try { const r = await API.patch('/api/admin/users/' + u.id, body); Object.assign(u, r.user || { role: body.role }); UI.toast(`${u.name} is now ${ROLE_LABEL[body.role]}`); } catch (err) { UI.toast(err.message, 'err'); }
      }
      if (e.target.closest('[data-delu]')) {
        if (!(await UI.confirm(`Delete ${u.name}?`, 'Their account and sessions are removed. Orders stay in the records.', { confirm: 'Delete user', danger: true }))) return;
        try { await API.del('/api/admin/users/' + u.id); users.splice(users.indexOf(u), 1); draw(); UI.toast('User deleted'); } catch (err) { UI.toast(err.message, 'err'); }
      }
    });
    draw();
  },

  async stores() {
    const { orders } = await API.get('/api/orders');
    bizShell('stores', 'Stores', 'Verify, edit and monitor every fabric store.', `<div class="panel">${tbl(['Store', 'Area', 'Products', 'Orders', 'Views', 'Rating', 'Verified', ''], Store.data.stores.map((s) => `<tr><td><div class="cell"><img src="${asset(s.logo)}" alt=""><div><b>${esc(s.name)}</b><br><small class="muted">${esc(s.phone)}</small></div></div></td><td>${esc(s.area)}</td>
      <td>${Store.storeFabrics(s.id).length}</td><td>${orders.filter((o) => o.storeId === s.id).length}</td><td>${(s.views || 0).toLocaleString()}</td><td>${rating(s.rating)}</td><td>${verifyToggle('store', s.id, s.verified)}</td>
      <td style="white-space:nowrap"><a class="icon-btn" href="#/store/${s.id}" aria-label="View">${icon('eye')}</a><button class="icon-btn" data-edit-store="${s.id}" aria-label="Edit">${icon('edit')}</button></td></tr>`))}</div>`);
    bindVerify();
    $$('[data-edit-store]').forEach((b) => b.addEventListener('click', () => { const s = Store.store(b.dataset.editStore); UI.modal(`<h2>Edit ${esc(s.name)}</h2><div style="margin-top:14px">${storeForm(s)}</div>`, { wide: true, onMount: (ov, close) => bindStoreForm(s, () => { close(); Router.render(); }) }); }));
  },

  async craftsmen() {
    const { orders } = await API.get('/api/orders');
    bizShell('craftsmen', 'Craftsmen', 'Profiles, pricing and verification.', `<div class="panel">${tbl(['Craftsman', 'Store', 'Price range', 'Active jobs', 'Rating', 'Verified', ''], Store.data.people.map((p) => `<tr><td><div class="cell"><img src="${asset(p.photo)}" alt=""><div><b>${esc(p.name)}</b><br><small class="muted">${esc(p.role)}</small></div></div></td><td>${esc(Store.store(p.store)?.name || '')}</td>
      <td>${egp(p.priceFrom)} – ${p.priceTo}</td><td>${orders.filter((o) => o.craftsmanId === p.id && live(o) && o.status < Store.data.steps.length - 1).length}</td><td>${rating(p.rating, p.jobs)}</td><td>${verifyToggle('craftsman', p.id, p.verified !== false)}</td>
      <td><button class="icon-btn" data-edit-p="${p.id}" aria-label="Edit">${icon('edit')}</button></td></tr>`))}</div>`);
    bindVerify();
    $$('[data-edit-p]').forEach((b) => b.addEventListener('click', () => {
      const p = Store.personById(b.dataset.editP);
      UI.modal(`<h2>Edit ${esc(p.name)}</h2><form id="ep" novalidate style="margin-top:14px">${field('role', 'Title', { value: p.role })}${field('quote', 'Motto', { value: p.quote || '' })}${field('skills', 'Skills (comma separated)', { value: (p.skills || []).join(', ') })}
        <div class="form-row">${field('priceFrom', 'Price from', { type: 'number', value: p.priceFrom })}${field('priceTo', 'Price to', { type: 'number', value: p.priceTo })}</div>${field('duration', 'Turnaround (days)', { value: p.duration })}<div class="foot"><button type="button" class="btn btn-ghost" data-close>Cancel</button><button class="btn" type="submit">Save</button></div></form>`, {
        onMount: (ov, close) => $('#ep', ov).addEventListener('submit', async (e) => {
          e.preventDefault(); const v = Form.validate(e.target, { role: (x) => [V.min(3, 'Add a title.')(x)], priceFrom: (x) => [V.num(0, 1e5, 'Enter a price.')(x)], priceTo: (x, a) => [V.num(+a.priceFrom || 0, 1e5, 'Must be ≥ price from.')(x)], duration: (x) => [V.req('Required.')(x)] }); if (!v) return;
          try { await API.put('/api/people/' + p.id, v); await Store.reloadCatalog(); close(); UI.toast('Saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); }
        }),
      });
    }));
  },

  async designers() {
    const { bookings } = await API.get('/api/bookings');
    bizShell('designers', 'Interior designers', 'Profiles, consultation prices and verification.', `<div class="panel">${tbl(['Designer', 'Styles', 'Price', 'Consultations', 'Rating', 'Verified', ''], Store.data.designers.map((d) => `<tr><td><div class="cell">${mono(d.name, d.color, 38)}<div><b>${esc(d.name)}</b><br><small class="muted">${esc(d.title)}</small></div></div></td><td>${d.styles.map((s) => `<span class="chip" style="margin:2px">${esc(s)}</span>`).join('')}</td>
      <td>${egp(d.price)}</td><td>${bookings.filter((b) => b.kind === 'designer' && b.providerId === d.id).length}</td><td>${rating(d.rating, d.reviews)}</td><td>${verifyToggle('designer', d.id, d.verified !== false)}</td>
      <td><button class="icon-btn" data-edit-d="${d.id}" aria-label="Edit">${icon('edit')}</button></td></tr>`))}</div>`);
    bindVerify();
    $$('[data-edit-d]').forEach((b) => b.addEventListener('click', () => {
      const d = Store.designer(b.dataset.editD);
      UI.modal(`<h2>Edit ${esc(d.name)}</h2><form id="ed" novalidate style="margin-top:14px">${field('title', 'Title', { value: d.title })}${field('bio', 'Bio', { textarea: true, value: d.bio, attrs: 'rows="4"' })}${field('styles', 'Styles', { value: d.styles.join(', ') })}${field('price', 'Price (EGP)', { type: 'number', value: d.price })}<div class="foot"><button type="button" class="btn btn-ghost" data-close>Cancel</button><button class="btn" type="submit">Save</button></div></form>`, {
        onMount: (ov, close) => $('#ed', ov).addEventListener('submit', async (e) => {
          e.preventDefault(); const v = Form.validate(e.target, { title: (x) => [V.min(3, 'Add a title.')(x)], bio: (x) => [V.min(20, '20+ characters.')(x)], price: (x) => [V.num(1, 1e5, 'Enter a price.')(x)] }); if (!v) return;
          try { await API.put('/api/designers/' + d.id, v); await Store.reloadCatalog(); close(); UI.toast('Saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); }
        }),
      });
    }));
  },

  async orders() {
    const { orders } = await API.get('/api/orders'); ordersPage('orders', orders, { store: true });
  },

  async bookings() {
    const { bookings } = await API.get('/api/bookings');
    const tabs = ['All', 'Requested', 'Accepted', 'Completed', 'Declined', 'Cancelled']; let tab = 'All';
    bizShell('bookings', 'Bookings', 'Craftsman quote visits and designer consultations.', `<div class="pills" id="btabs" style="margin-bottom:14px">${tabs.map((k) => `<button class="pill ${k === tab ? 'on' : ''}" data-k="${k}">${k}</button>`).join('')}</div><div class="panel" id="btbl"></div>`);
    const draw = () => { $('#btbl').innerHTML = tbl(['When', 'Customer', 'Professional', 'Type', 'Fee', 'Status', ''], bookings.filter((b) => tab === 'All' || b.status === tab).map((b) => `<tr><td><b>${esc(b.date)}</b><br><small class="muted">${esc(b.slot)}</small></td><td>${custCell(b.customerName)}</td><td>${esc(b.providerName)}</td><td>${b.kind === 'designer' ? 'Consultation' : 'Quote'}</td><td>${egp(b.price)}</td><td>${bookingChip(b.status)}</td><td><a class="btn btn-ghost btn-xs" href="#/biz/booking/${b.id}">Open</a></td></tr>`), 'No bookings.'); };
    $('#btabs').addEventListener('click', (e) => { const b = e.target.closest('[data-k]'); if (!b) return; tab = b.dataset.k; $$('#btabs .pill').forEach((x) => x.classList.toggle('on', x === b)); draw(); });
    draw();
  },

  async fabrics() {
    let store = ''; let q = '';
    bizShell('fabrics', 'Fabrics', `${Store.data.fabrics.length} live products across all stores`, `<div class="row" style="flex-wrap:wrap;margin-bottom:14px"><select class="select" id="fs" style="width:220px;height:38px"><option value="">All stores</option>${Store.data.stores.map((s) => `<option value="${s.id}">${esc(s.name)}</option>`).join('')}</select>${searchBox('fq', 'Search fabrics')}</div><div id="ft"></div>`,
      `<button class="btn btn-sm" data-act="fabric-form" id="add-fab">${icon('plus')}Add fabric</button>`);
    const draw = () => { const v = q.toLowerCase(); $('#ft').innerHTML = productsTable(Store.data.fabrics.filter((f) => (!store || f.store === store) && (!v || (f.name + f.type + f.category).toLowerCase().includes(v))), { showStore: true }); $('#add-fab').dataset.store = store; };
    $('#fs').addEventListener('change', (e) => { store = e.target.value; draw(); });
    $('#fq').addEventListener('input', debounce((e) => { q = e.target.value; draw(); }, 120));
    draw();
  },

  async reviews() {
    const { reviews } = await API.get('/api/admin/reviews');
    const target = (r) => (r.targetType === 'store' ? Store.store(r.targetId)?.name : r.targetType === 'craftsman' ? Store.personById(r.targetId)?.name : Store.designer(r.targetId)?.name) || r.targetId;
    bizShell('reviews', 'Reviews', 'Moderate customer reviews. Deleting recalculates the rating.', `<div class="panel" id="rt">${tbl(['Customer', 'About', 'Rating', 'Review', 'Date', ''], reviews.map((r) => `<tr><td>${custCell(r.name)}</td><td><b>${esc(target(r))}</b><br><small class="muted">${esc(r.targetType)}</small></td><td>${rating(r.rating)}</td><td style="max-width:320px">${esc(r.text)}</td><td><small>${fmtDate(r.at)}</small></td><td><button class="icon-btn" data-delr="${r.id}" aria-label="Delete review">${icon('trash')}</button></td></tr>`), 'No reviews yet.')}</div>`);
    $$('[data-delr]').forEach((b) => b.addEventListener('click', async () => {
      if (!(await UI.confirm('Delete this review?', 'It is removed permanently and the rating is recalculated.', { confirm: 'Delete', danger: true }))) return;
      try { await API.del('/api/admin/reviews/' + b.dataset.delr); await Store.reloadCatalog(); UI.toast('Review deleted'); Router.render(); } catch (e) { UI.toast(e.message, 'err'); }
    }));
  },

  async data() {
    const st = await API.get('/api/admin/stats');
    bizShell('data', 'Data & Excel', 'Gadedly stores everything in a local JSON database that you can export to Excel at any time.', `<div class="dash-grid" style="align-items:start">
      <div class="panel"><h3>Export to Excel</h3><p class="muted" style="margin-bottom:12px">One workbook with sheets for Stores, Fabrics, Orders, Craftsmen, Designers, Bookings, Reviews and Users.</p>
        <div class="kv"><span>Orders</span><b>${st.orders}</b></div><div class="kv"><span>Bookings</span><b>${st.bookings}</b></div><div class="kv"><span>Users</span><b>${st.users}</b></div><div class="kv"><span>Reviews</span><b>${st.reviews}</b></div>
        <a class="btn" style="margin-top:14px" href="/api/export.xlsx?token=${encodeURIComponent(API.token)}" download>${icon('download')}Download gadedly.xlsx</a></div>
      <div class="panel"><h3>QR code & public link</h3><p class="muted" style="margin-bottom:10px">QR codes use the site’s public address:</p><p style="margin-bottom:12px"><code id="app-url">…</code> <span id="app-url-src" class="chip"></span></p><button class="btn btn-ghost" data-act="qr" data-path="/">${icon('qr')}Generate QR code</button></div>
      <div class="panel" style="border-color:#F3C9C2"><h3>Reset demo data</h3><p class="muted" style="margin-bottom:12px">Restores the original stores, fabrics, demo accounts, orders and bookings. Everything created since is erased.</p><button class="btn btn-danger" id="reset">${icon('refresh')}Reset database</button></div></div>`);
    API.get('/api/app-url').then((r) => { $('#app-url').textContent = r.url; $('#app-url-src').textContent = r.configured ? 'from PUBLIC_URL' : 'from this request — set PUBLIC_URL'; $('#app-url-src').className = 'chip ' + (r.configured ? 'ok' : 'warn'); }).catch(() => {});
    $('#reset').addEventListener('click', async (e) => {
      if (!(await UI.confirm('Reset all data?', 'All orders, users and changes since the seed will be erased. You will be signed out.', { confirm: 'Reset', danger: true }))) return;
      await Form.submit(e.currentTarget, async () => { try { await API.post('/api/admin/reset'); Store.signOutLocal(); await Store.reloadCatalog(); UI.renderChrome(); UI.toast('Database reset — sign in again'); Router.go('#/login'); } catch (err) { UI.toast(err.message, 'err'); } });
    });
  },
};
