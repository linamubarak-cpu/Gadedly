/* Gadedly — UI kit: furniture renderer, chrome, cards, motion */
'use strict';

/* ═════════════ Furniture SVG renderer (any piece × any fabric) ═════════════ */
let __svgId = 0;
const rr = (x, y, w, h, r) => `M${x + r} ${y}H${x + w - r}Q${x + w} ${y} ${x + w} ${y + r}V${y + h - r}Q${x + w} ${y + h} ${x + w - r} ${y + h}H${x + r}Q${x} ${y + h} ${x} ${y + h - r}V${y + r}Q${x} ${y} ${x + r} ${y}Z`;
const leg = (x, top, bottom, w = 12, splay = 0) => `M${x} ${top}L${x + w} ${top}L${x + w - 3 + splay} ${bottom}L${x + 3 + splay} ${bottom}Z`;
const FURNITURE_SHAPES = {
  sofa: [['wood', leg(70, 222, 250, 10)], ['wood', leg(320, 222, 250, 10)], ['fab', rr(48, 62, 304, 120, 30)], ['fab', rr(86, 82, 112, 80, 20)], ['fab', rr(202, 82, 112, 80, 20)],
    ['fab', rr(48, 176, 304, 52, 12), 'dark'], ['fab', rr(84, 150, 116, 46, 14)], ['fab', rr(200, 150, 116, 46, 14)], ['fab', rr(26, 112, 64, 120, 28), 'side'], ['fab', rr(310, 112, 64, 120, 28), 'side'],
    ['wood', leg(48, 226, 262, 13, -4)], ['wood', leg(339, 226, 262, 13, 4)]],
  armchair: [['wood', leg(140, 220, 248, 10)], ['wood', leg(250, 220, 248, 10)], ['fab', rr(118, 44, 164, 152, 42)], ['fab', rr(108, 186, 184, 46, 12), 'dark'], ['fab', rr(136, 158, 128, 42, 14)],
    ['fab', rr(90, 112, 60, 120, 26), 'side'], ['fab', rr(250, 112, 60, 120, 26), 'side'], ['wood', leg(104, 228, 266, 13, -6)], ['wood', leg(283, 228, 266, 13, 6)]],
  loveseat: [['wood', leg(92, 220, 248, 10)], ['wood', leg(298, 220, 248, 10)], ['fab', 'M70 182L70 102Q70 72 112 74Q160 52 200 52Q240 52 288 74Q330 72 330 102L330 182Z'],
    ['fab', rr(70, 176, 260, 52, 12), 'dark'], ['fab', rr(100, 150, 100, 44, 14)], ['fab', rr(200, 150, 100, 44, 14)], ['fab', rr(50, 116, 58, 114, 26), 'side'], ['fab', rr(292, 116, 58, 114, 26), 'side'],
    ['wood', leg(62, 226, 262, 12, -4)], ['wood', leg(326, 226, 262, 12, 4)]],
  wingback: [['wood', leg(150, 226, 250, 10)], ['wood', leg(240, 226, 250, 10)], ['fab', 'M140 204L140 80Q140 30 200 28Q260 30 260 80L260 204Z'],
    ['fab', 'M142 92Q110 84 108 122L110 176L150 176Z', 'side'], ['fab', 'M258 92Q290 84 292 122L290 176L250 176Z', 'side'], ['fab', rr(118, 194, 164, 40, 10), 'dark'], ['fab', rr(140, 166, 120, 40, 14)],
    ['fab', rr(102, 148, 52, 86, 22), 'side'], ['fab', rr(246, 148, 52, 86, 22), 'side'],
    ['wood', 'M112 232h14c0 10-6 16-2 30h-8c-6-12 0-18-4-30Z'], ['wood', 'M274 232h14c-4 12 2 18-4 30h-8c4-14-2-20-2-30Z']],
  chaise: [['wood', leg(78, 220, 256, 11, -3)], ['wood', leg(326, 220, 256, 11, 3)], ['wood', leg(200, 220, 250, 10)], ['fab', rr(60, 176, 300, 48, 12), 'dark'], ['fab', rr(96, 148, 252, 42, 16)],
    ['fab', 'M52 224L52 110Q52 58 92 62Q124 66 118 100Q114 122 98 132L102 224Z', 'side'], ['fab', rr(98, 126, 54, 32, 16)]],
  ottoman: [['wood', rr(122, 222, 20, 30, 6)], ['wood', rr(258, 222, 20, 30, 6)], ['fab', rr(112, 132, 176, 96, 18), 'dark'], ['fab', rr(104, 108, 192, 44, 18)],
    ['btn', '150,130 200,130 250,130']],
  bench: [['wood', leg(84, 186, 254, 12, -4)], ['wood', leg(304, 186, 254, 12, 4)], ['wood', leg(120, 186, 240, 10)], ['wood', leg(270, 186, 240, 10)], ['wood', rr(70, 176, 260, 16, 4)],
    ['fab', rr(62, 134, 276, 48, 16)], ['btn', '100,156 150,156 200,156 250,156 300,156']],
  headboard: [['fab', 'M88 252L88 118Q88 36 200 36Q312 36 312 118L312 252Z', 'chan'], ['bed', rr(66, 204, 268, 50, 10)], ['pillow', rr(98, 178, 92, 38, 16)], ['pillow', rr(210, 178, 92, 38, 16)]],
  dining: [['wood', rr(152, 150, 10, 104, 4)], ['wood', rr(238, 150, 10, 104, 4)], ['fab', rr(146, 36, 108, 128, 34)], ['fab', rr(128, 164, 144, 36, 12)], ['wood', leg(134, 196, 266, 11, -3)], ['wood', leg(255, 196, 266, 11, 3)]],
};
function furnitureSVG(shape, fabricImg, { label = '', cls = '' } = {}) {
  const id = 'fv' + (++__svgId);
  const parts = FURNITURE_SHAPES[shape] || FURNITURE_SHAPES.armchair;
  const out = parts.map(([kind, d, mod]) => {
    if (kind === 'wood') return `<path d="${d}" fill="url(#${id}w)"/>`;
    if (kind === 'btn') return d.split(' ').map((p) => { const [x, y] = p.split(','); return `<circle cx="${x}" cy="${y}" r="3.2" fill="rgba(0,0,0,.35)"/><circle cx="${x - .8}" cy="${y - .8}" r="1.2" fill="rgba(255,255,255,.35)"/>`; }).join('');
    if (kind === 'bed') return `<path d="${d}" fill="#F5F0E6" stroke="rgba(0,0,0,.08)"/>`;
    if (kind === 'pillow') return `<path d="${d}" fill="#FFFDF8" stroke="rgba(0,0,0,.08)"/><path d="${d}" fill="url(#${id}s)" opacity=".5"/>`;
    let s = `<path d="${d}" fill="url(#${id}p)"/><path d="${d}" fill="url(#${id}${mod === 'side' ? 'h' : 's'})"/>`;
    if (mod === 'dark') s += `<path d="${d}" fill="rgba(0,0,0,.14)"/>`;
    if (mod === 'chan') s += `<g clip-path="url(#${id}c)">${[124, 162, 200, 238, 276].map((x) => `<path d="M${x} 30V260" stroke="rgba(0,0,0,.22)" stroke-width="3"/><path d="M${x + 2} 30V260" stroke="rgba(255,255,255,.12)" stroke-width="1.5"/>`).join('')}</g><clipPath id="${id}c"><path d="${d}"/></clipPath>`;
    return s + `<path d="${d}" fill="none" stroke="rgba(0,0,0,.22)" stroke-width="1.2"/>`;
  }).join('');
  return `<svg class="${cls}" viewBox="0 0 400 290" role="img" aria-label="${esc(label)}"><defs>
    <pattern id="${id}p" patternUnits="userSpaceOnUse" width="120" height="120"><image href="${fabricImg}" width="120" height="120" preserveAspectRatio="xMidYMid slice"/></pattern>
    <linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".26"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".34"/></linearGradient>
    <linearGradient id="${id}h" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#000" stop-opacity=".28"/><stop offset=".5" stop-color="#fff" stop-opacity=".1"/><stop offset="1" stop-color="#000" stop-opacity=".22"/></linearGradient>
    <linearGradient id="${id}w" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4A2E19"/><stop offset=".5" stop-color="#8A5A34"/><stop offset="1" stop-color="#3E2614"/></linearGradient>
    <radialGradient id="${id}f"><stop offset="0" stop-color="#2A1C10" stop-opacity=".32"/><stop offset="1" stop-color="#2A1C10" stop-opacity="0"/></radialGradient>
  </defs><ellipse cx="200" cy="266" rx="178" ry="14" fill="url(#${id}f)"/>${out}</svg>`;
}


/* ═════════════ Small helpers ═════════════ */
const mono = (name, hex, size = 48) => `<span class="mono" style="width:${size}px;height:${size}px;font-size:${Math.round(size * .38)}px;background:linear-gradient(135deg, ${hex}, ${hex}cc)">${esc(initials(name))}</span>`;
const loc = (t) => `<span class="loc">${icon('pin')}${esc(t)}</span>`;
const rating = (r, count) => `<span class="stars">${starIcon}${Number(r).toFixed(1)}${count !== undefined ? ` <small>(${Number(count) >= 1000 ? (count / 1000).toFixed(1) + 'k' : count} reviews)</small>` : ''}</span>`;
const STEP_ICONS = ['receipt', 'check', 'scissors', 'sofa', 'sofa', 'package', 'sparkle'];
function statusChip(o) {
  if (o.status === 'cancelled') return '<span class="chip err">Cancelled</span>';
  const last = Store.data.steps.length - 1;
  const label = Store.data.steps[o.status];
  return `<span class="chip ${o.status === last ? 'ok' : o.status === 0 ? 'warn' : 'info'}">${esc(label)}</span>`;
}
const bookingChip = (s) => `<span class="chip ${{ Accepted: 'info', Completed: 'ok', Declined: 'err', Cancelled: 'err' }[s] || 'warn'}">${esc(s)}</span>`;
const itemThumb = (i) => (i.kind === 'piece' ? furnitureSVG(i.shape || Store.piece(i.pieceId)?.shape, asset(i.image)) : `<img src="${asset(i.image)}" alt="">`);

/* ═════════════ Cards ═════════════ */
const Cards = {
  store(s, i = 0) {
    const fabs = Store.storeFabrics(s.id).slice(0, 3);
    return `<a class="card card-hover store-card" href="#/store/${s.id}" data-reveal style="--i:${i % 8}">
      <div class="cover">${fabs.map((f) => `<img loading="lazy" src="${asset(f.image)}" alt="">`).join('')}</div>
      <div class="body"><img class="logo" src="${asset(s.logo)}" alt="${esc(s.name)} logo">
        <div class="grow"><h3 class="ellipsis">${esc(s.name)}${s.verified ? icon('verify') : ''}</h3>
          <div class="row" style="gap:10px;flex-wrap:wrap">${rating(s.rating, s.reviews)}${loc(s.area)}</div>
          ${s.offer ? `<div class="offer">${esc(s.offer)}</div>` : ''}</div>${icon('arrow', 'chev')}</div></a>`;
  },
  tile(f, i = 0, { showStore = false } = {}) {
    const fav = Store.favorites.includes(f.id);
    return `<div class="tile" data-reveal style="--i:${i % 10}">
      <div class="img"><a href="#/fabric/${f.id}" tabindex="-1" aria-hidden="true"><img loading="lazy" src="${asset(f.image)}" alt=""></a>
        <button class="fav ${fav ? 'on' : ''}" data-act="fav" data-id="${f.id}" aria-pressed="${fav}" aria-label="${fav ? 'Remove from' : 'Save to'} favourites">${icon('heart')}</button>
        <button class="add-fab" data-act="quick-add" data-id="${f.id}" aria-label="Add 1 meter of ${esc(f.name)} to cart">${icon('plus')}</button></div>
      <a href="#/fabric/${f.id}"><b class="ellipsis">${esc(f.name)}</b><span class="price">${egp(f.price)}/m</span>${showStore ? `<div class="store-name">${esc(Store.store(f.store)?.name || '')}</div>` : ''}</a></div>`;
  },
  piece(p, i = 0) {
    const f = Store.fabric(p.fabric);
    return `<a class="tile" href="#/piece/${p.id}" data-reveal style="--i:${i % 10}"><div class="img"><div class="stage">${furnitureSVG(p.shape, asset(f?.image), { label: p.name })}</div></div>
      <b class="ellipsis">${esc(p.name)}</b><span class="price">from ${egp(p.labor + (f ? f.price * p.meters : 0))}</span></a>`;
  },
  pro(p, i = 0) {
    const s = Store.store(p.store);
    return `<div class="card card-hover pro" data-reveal style="--i:${i}"><div class="ph"><img loading="lazy" src="${asset(p.photo)}" alt="${esc(p.name)}"></div>
      <div><h3>${esc(p.name)}</h3><div class="muted" style="font-size:13px">${esc(p.role)}</div>
        <div class="row" style="gap:10px;margin-top:4px;flex-wrap:wrap">${rating(p.rating, p.jobs)}${loc(s?.area || 'Cairo')}</div>
        <div style="font-size:13px;font-weight:800;color:var(--green);margin-top:4px">${egp(p.priceFrom)} – ${p.priceTo} · ${esc(p.duration)} days</div>
        <div class="actions"><button class="btn btn-ghost btn-sm" data-act="pro-profile" data-id="${p.id}">View Profile</button><button class="btn btn-sm" data-act="book" data-kind="craftsman" data-id="${p.id}">Request Quote</button></div></div></div>`;
  },
  designer(d, i = 0) {
    return `<div class="card card-hover pro" data-reveal style="--i:${i}"><div class="ph mono" style="background:linear-gradient(135deg, ${d.color}, ${d.color}bb)">${esc(initials(d.name))}</div>
      <div><h3>${esc(d.name)}</h3><div class="muted" style="font-size:13px">${esc(d.title)}</div>
        <div style="margin-top:4px">${rating(d.rating, d.reviews)}</div>
        <div style="font-size:13px;margin-top:4px">${esc(d.styles.join(' & '))} Style · <b style="color:var(--green)">${egp(d.price)}/session</b></div>
        <div class="actions"><button class="btn btn-ghost btn-sm" data-act="designer-profile" data-id="${d.id}">View Profile</button><button class="btn btn-sm" data-act="book" data-kind="designer" data-id="${d.id}">Book Consultation</button></div></div></div>`;
  },
  orderRow(o, href, { who = false } = {}) {
    const pct = o.status === 'cancelled' ? 0 : Math.round((o.status / (Store.data.steps.length - 1)) * 100);
    return `<a class="card card-hover order-row" href="${href}" data-reveal><div class="im">${itemThumb(o.items[0] || {})}</div>
      <div class="grow"><b>${o.id}${who ? ` · ${esc(o.customerName)}` : ` · ${esc(Store.store(o.storeId)?.name || '')}`}</b>
        <div class="muted" style="font-size:12.5px">${fmtDate(o.createdAt)} · ${o.items.length} item${o.items.length > 1 ? 's' : ''}${o.craftsmanName ? ` · ${esc(o.craftsmanName)}` : ''}</div>
        <div class="progress" style="margin-top:8px;max-width:280px"><i data-w="${pct}"></i></div></div>
      <div class="end">${statusChip(o)}<b class="num">${egp(o.total)}</b></div></a>`;
  },
};

/* ═════════════ Chrome ═════════════ */
UI.renderChrome = () => {
  const u = Store.user; const role = Store.role();
  const biz = Store.isBiz();
  const links = biz ? [['#/biz', 'Dashboard'], ['#/', 'Marketplace']] : [['#/', 'Home'], ['#/stores', 'Stores'], ['#/craftsmen', 'Craftsmen'], ['#/designers', 'Designers'], ['#/assistant', 'Assistant']];
  $('#topbar').innerHTML = `<div class="wrap nav">
    <a class="brand" href="${biz ? '#/biz' : '#/'}" aria-label="Gadedly home"><img src="/assets/brand/gadedly.png" alt="Gadedly"></a>
    <nav class="nav-links" aria-label="Main">${links.map(([h, l]) => `<a href="${h}" data-nav="${h}">${l}</a>`).join('')}</nav>
    <div class="nav-actions">
      <div style="position:relative"><button class="icon-btn" data-act="search" aria-label="Search">${icon('search')}</button></div>
      ${!biz ? `<a class="icon-btn hide-m" href="#/favorites" aria-label="Saved fabrics">${icon('heart')}<span class="dot-badge" data-badge="fav" hidden></span></a>
      <a class="icon-btn" href="#/cart" aria-label="Cart" id="cart-icon">${icon('bag')}<span class="dot-badge" data-badge="cart" hidden></span></a>` : ''}
      ${u ? `<a class="icon-btn" href="#/notifications" aria-label="Notifications">${icon('bell')}<span class="dot-badge" data-badge="notif" hidden></span></a>
        <div style="position:relative"><button class="icon-btn" data-act="menu" aria-label="Account menu" style="width:auto;padding:0 4px"><span class="avatar">${initials(u.name)}</span></button></div>`
        : `<a class="btn btn-sm" href="#/login" style="margin-left:6px">Sign in</a>`}
    </div></div>`;
  const tabs = [['#/', 'home', 'Home'], ['#/stores', 'store', 'Stores'], ['#/assistant', 'bot', 'Assistant'], ['#/orders', 'receipt', 'Orders'], [u ? '#/profile' : '#/login', 'user', u ? 'Profile' : 'Sign in']];
  $('#tabbar').innerHTML = biz ? '' : tabs.map(([h, ic, l]) => `<a href="${h}" data-nav="${h}">${icon(ic)}<span>${l}</span></a>`).join('');
  $('#footer').innerHTML = `<div class="wrap"><div class="foot-grid">
    <div><img src="/assets/brand/gadedly.png" alt="Gadedly" style="height:40px;margin-bottom:12px"><p style="max-width:300px">Renovate, customise and redesign with the best fabric stores, craftsmen and designers in Egypt.</p></div>
    <div><h4>Explore</h4><a href="#/stores">Fabric stores</a><a href="#/craftsmen">Craftsmen</a><a href="#/designers">Interior designers</a><a href="#/assistant">Renovation assistant</a><a href="#/" data-act="qr" data-path="/">Share Gadedly · QR code</a></div>
    <div><h4>Account</h4><a href="#/orders">My orders</a><a href="#/favorites">Saved fabrics</a><a href="#/cart">Cart</a><a href="#/profile">Profile</a></div>
    <div><h4>For business</h4><a href="#/login">Store owner login</a><a href="#/login">Craftsman login</a><a href="#/login">Designer login</a><a href="#/login">Admin</a></div>
  </div><div class="foot-bottom"><span>© ${new Date().getFullYear()} Gadedly · Renovate · Customize · Redesign</span><span>Payments on this demo are simulated — no real money moves.</span></div></div>`;
  UI.updateBadges();
};
UI.updateBadges = () => {
  const set = (k, n) => $$(`[data-badge="${k}"]`).forEach((b) => { const prev = b.textContent; b.hidden = !n; b.textContent = n > 99 ? '99+' : n; if (n && prev !== String(n)) { b.classList.remove('bump'); void b.offsetWidth; b.classList.add('bump'); } });
  set('cart', Store.cartCount()); set('fav', Store.favorites.length); set('notif', Store.unread);
};
UI.closeMenus = () => $$('.menu, .search-pop').forEach((m) => m.remove());

/* ═════════════ Motion ═════════════ */
let revealObs;
UI.observe = () => {
  revealObs?.disconnect();
  revealObs = new IntersectionObserver((entries) => entries.forEach((en) => {
    if (!en.isIntersecting) return;
    const el = en.target; el.classList.add('in'); revealObs.unobserve(el);
    $$('[data-w]', el).concat(el.matches('[data-w]') ? [el] : []).forEach((b) => (b.style.width = b.dataset.w + '%'));
    $$('[data-h]', el).forEach((b) => (b.style.height = b.dataset.h + '%'));
    $$('[data-count]', el).concat(el.matches('[data-count]') ? [el] : []).forEach(UI.countUp);
  }), { threshold: .1, rootMargin: '0px 0px -30px 0px' });
  $$('[data-reveal], .timeline, .progress, .bars, [data-count]').forEach((el) => revealObs.observe(el));
};
UI.countUp = (el) => {
  if (el.dataset.done) return; el.dataset.done = 1;
  const end = parseFloat(el.dataset.count); const dec = (el.dataset.count.split('.')[1] || '').length; const pre = el.dataset.pre || ''; const suf = el.dataset.suf || '';
  const fmt = (v) => pre + v.toLocaleString('en-US', { minimumFractionDigits: dec, maximumFractionDigits: dec }) + suf;
  if (REDUCED) { el.textContent = fmt(end); return; }
  const t0 = performance.now();
  const step = (t) => { const p = Math.min(1, (t - t0) / 1100); el.textContent = fmt(end * (1 - Math.pow(1 - p, 3))); if (p < 1) requestAnimationFrame(step); };
  requestAnimationFrame(step);
};
UI.afterRender = () => {
  const h = '#' + (Router.current.split('?')[0] || '/');
  $$('[data-nav]').forEach((a) => { const n = a.dataset.nav; a.classList.toggle('active', n === h || (n !== '#/' && h.startsWith(n))); });
  UI.observe(); UI.updateBadges();
};

/* ═════════════ Search popover ═════════════ */
UI.openSearch = (btn) => {
  if ($('.search-pop')) return UI.closeMenus();
  const pop = document.createElement('div'); pop.className = 'search-pop';
  pop.innerHTML = `<input class="input" id="sq" placeholder="Search fabrics, stores, craftsmen…" autocomplete="off" aria-label="Search"><div class="res" id="sres"></div>`;
  btn.parentElement.append(pop);
  const q = $('#sq', pop); const res = $('#sres', pop);
  const draw = () => {
    const v = q.value.trim().toLowerCase(); const D = Store.data;
    if (!v) { res.innerHTML = `<h6>Popular</h6>${['Velvet', 'Jacquard', 'Satin', 'Linen', 'Green'].map((t) => `<a href="#/search?q=${t}">${icon('search').replace('<svg', '<svg width="16" height="16"')} ${t}</a>`).join('')}`; return; }
    const fabs = D.fabrics.filter((f) => [f.name, f.type, f.palette, f.category, f.color].join(' ').toLowerCase().includes(v)).slice(0, 5);
    const stores = D.stores.filter((s) => s.name.toLowerCase().includes(v)).slice(0, 3);
    const people = D.people.filter((p) => [p.name, p.role, ...(p.skills || [])].join(' ').toLowerCase().includes(v)).slice(0, 3);
    const des = D.designers.filter((d) => [d.name, ...d.styles].join(' ').toLowerCase().includes(v)).slice(0, 2);
    res.innerHTML = (fabs.length ? `<h6>Fabrics</h6>${fabs.map((f) => `<a href="#/fabric/${f.id}"><img src="${asset(f.image)}" alt=""><span><b>${esc(f.name)}</b><br><small class="muted">${egp(f.price)}/m · ${esc(Store.store(f.store).name)}</small></span></a>`).join('')}` : '')
      + (stores.length ? `<h6>Stores</h6>${stores.map((s) => `<a href="#/store/${s.id}"><img src="${asset(s.logo)}" alt=""><b>${esc(s.name)}</b></a>`).join('')}` : '')
      + (people.length ? `<h6>Craftsmen</h6>${people.map((p) => `<a href="#/craftsmen"><img src="${asset(p.photo)}" alt=""><span><b>${esc(p.name)}</b><br><small class="muted">${esc(p.role)}</small></span></a>`).join('')}` : '')
      + (des.length ? `<h6>Designers</h6>${des.map((d) => `<a href="#/designers">${mono(d.name, d.color, 38)}<b>${esc(d.name)}</b></a>`).join('')}` : '')
      + `<a href="#/search?q=${encodeURIComponent(q.value.trim())}">${icon('search').replace('<svg', '<svg width="16" height="16"')} See all results for “${esc(q.value.trim())}”</a>`;
  };
  q.addEventListener('input', debounce(draw, 80));
  q.addEventListener('keydown', (e) => { if (e.key === 'Enter') { Router.go('#/search?q=' + encodeURIComponent(q.value.trim())); UI.closeMenus(); } if (e.key === 'Escape') UI.closeMenus(); });
  res.addEventListener('click', (e) => { if (e.target.closest('a')) setTimeout(UI.closeMenus, 0); });
  draw(); q.focus();
};

/* fly-to-cart */
UI.flyToCart = (fromEl) => {
  const target = $('#cart-icon');
  if (!fromEl || !target || REDUCED || !target.offsetParent) return;
  const a = fromEl.getBoundingClientRect(), b = target.getBoundingClientRect();
  const g = document.createElement('div');
  g.style.cssText = `position:fixed;left:${a.left}px;top:${a.top}px;width:${a.width}px;height:${a.height}px;border-radius:16px;z-index:200;pointer-events:none;background:center/cover url("${$('img', fromEl)?.src || ''}")`;
  document.body.append(g);
  g.animate([{ transform: 'none', opacity: 1 }, { transform: `translate(${b.left - a.left - a.width / 2 + 20}px, ${b.top - a.top - a.height / 2 + 20}px) scale(.05)`, opacity: .3 }], { duration: 750, easing: 'cubic-bezier(.5,0,.3,1)' }).onfinish = () => g.remove();
};

/* Simple SVG line chart (sales overview) */
function lineChart(values, labels) {
  const W = 640, H = 230, pad = 34; const max = Math.max(1, ...values) * 1.15;
  const x = (i) => pad + (i * (W - pad * 1.5)) / Math.max(1, values.length - 1); const y = (v) => H - pad - (v / max) * (H - pad * 1.6);
  const pts = values.map((v, i) => [x(i), y(v)]);
  const d = pts.map((p, i) => {
    if (!i) return `M${p[0]},${p[1]}`;
    const [px, py] = pts[i - 1]; const cx = (px + p[0]) / 2;
    return `C${cx},${py} ${cx},${p[1]} ${p[0]},${p[1]}`;
  }).join(' ');
  const grid = [0, .25, .5, .75, 1].map((t) => { const v = max * t; return `<line x1="${pad}" x2="${W - pad / 2}" y1="${y(v)}" y2="${y(v)}" stroke="#EDE6DA"/><text x="${pad - 6}" y="${y(v) + 4}" font-size="10" text-anchor="end" fill="#7A837E">${v >= 1000 ? Math.round(v / 100) / 10 + 'k' : Math.round(v)}</text>`; }).join('');
  const step = Math.ceil(labels.length / 7);
  const xl = labels.map((l, i) => (i % step === 0 || i === labels.length - 1 ? `<text x="${x(i)}" y="${H - 10}" font-size="10" text-anchor="middle" fill="#7A837E">${esc(l)}</text>` : '')).join('');
  return `<div class="chart"><svg viewBox="0 0 ${W} ${H}" role="img" aria-label="Sales chart">${grid}${xl}
    <defs><linearGradient id="lcg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3F7A62" stop-opacity=".25"/><stop offset="1" stop-color="#3F7A62" stop-opacity="0"/></linearGradient></defs>
    <path class="area" d="${d} L${x(values.length - 1)},${H - pad} L${pad},${H - pad} Z" fill="url(#lcg)"/>
    <path class="line" d="${d}" fill="none" stroke="#1E4A3B" stroke-width="2.5" stroke-linecap="round"/>
    ${pts.map((p, i) => (values[i] ? `<circle cx="${p[0]}" cy="${p[1]}" r="3" fill="#fff" stroke="#1E4A3B" stroke-width="2"><title>${esc(labels[i])}: ${values[i]}</title></circle>` : '')).join('')}</svg></div>`;
}
