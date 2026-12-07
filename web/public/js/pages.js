/* Gadedly — public pages (mockups 2–8) */
'use strict';

const page = (html) => { $('#main').innerHTML = `<div class="page">${html}</div>`; };
const head = (title, sub = '', extra = '') => `<div class="page-head"><div><h1 class="page-title">${title}</h1>${sub ? `<p class="muted" style="margin-top:4px">${sub}</p>` : ''}</div>${extra}</div>`;
function notFound(msg = 'The page you’re looking for doesn’t exist or has moved.') {
  page(`<section class="wrap page-pad">${UI.empty('search', 'Page not found', msg, '<a class="btn" href="#/">Back home</a>')}</section>`);
}

/* ───────────── Home (mockup 2) */
Router.on('/', () => {
  if (Store.isBiz() && Store.role() !== 'admin') { /* business users can still browse the marketplace */ }
  const D = Store.data;
  const feat = Store.fabric('f01') || D.fabrics[0];
  page(`
  <section class="hero"><div class="wrap hero-in">
    <div>
      <h1><span style="--d:0">Give your furniture</span><span style="--d:1">a new life</span></h1>
      <p>Renovate, customize and redesign with the best stores, craftsmen and designers in Egypt.</p>
      <a class="btn btn-pill" href="#/stores" style="height:46px;padding:0 24px">Explore Now ${icon('arrow')}</a>
    </div>
    <div class="hero-art"><div class="photo"><img src="/assets/brand/hero-sofa.jpg" alt="A renovated daybed with patterned velvet cushions"></div>
      <a class="tag" href="#/fabric/${feat.id}"><img src="${asset(feat.image)}" alt=""><span><small class="muted" style="font-size:11px">Fabric of the week</small><br><b style="font-size:13.5px">${esc(feat.name)}</b><br><span style="font-size:12.5px;color:var(--cognac-600);font-weight:800">${egp(feat.price)}/m</span></span></a></div>
  </div></section>
  <div class="wrap"><div class="features">
    ${[['store', 'Top Fabric Stores', 'Thousands of options', '#/stores'], ['verify', 'Verified Craftsmen', 'Trusted & rated', '#/craftsmen'], ['palette', 'Expert Designers', 'Bring your vision to life', '#/designers'], ['truck', 'Fast Delivery', 'Across Egypt', '#/assistant']]
      .map(([ic, t, d, h], i) => `<a class="feature" href="${h}" data-reveal style="--i:${i}"><span class="ic">${icon(ic)}</span><b>${t}</b><small>${d}</small></a>`).join('')}
  </div></div>

  <section class="section"><div class="wrap">
    <div class="section-head"><div><h2>Fabric Stores</h2><p>Verified fabric houses across Cairo</p></div><a class="btn btn-ghost btn-sm" href="#/stores">See all ${icon('arrow')}</a></div>
    <div class="grid g4">${D.stores.slice(0, 4).map(Cards.store).join('')}</div>
  </div></section>

  <section class="section" style="padding-top:0"><div class="wrap">
    <div class="section-head"><div><h2>Featured Fabrics</h2><p>Hand-picked from our partner stores</p></div><a class="btn btn-ghost btn-sm" href="#/search">Browse all ${icon('arrow')}</a></div>
    <div class="grid g5">${D.fabrics.slice(0, 10).map((f, i) => Cards.tile(f, i, { showStore: true })).join('')}</div>
  </div></section>

  <section class="section" style="padding-top:0"><div class="wrap">
    <div class="grid g2">
      <a class="card card-hover card-pad tint-green" href="#/assistant" data-reveal style="display:flex;gap:16px;align-items:center">
        <span class="bot-ic" style="width:56px;height:56px">${icon('bot').replace('<svg', '<svg style="width:28px;height:28px"')}</span>
        <span class="grow"><b style="font-size:16px">Renovation Assistant</b><br><span class="muted" style="font-size:13.5px">Describe your furniture and get fabric suggestions, a cost estimate and the right craftsman — free.</span></span>${icon('arrow').replace('<svg', '<svg style="width:20px;height:20px;flex-shrink:0"')}</a>
      <a class="card card-hover card-pad tint-beige" href="#/furniture" data-reveal style="--i:1;display:flex;gap:16px;align-items:center">
        <span class="bot-ic" style="width:56px;height:56px;background:#fff;color:var(--cognac-600)">${icon('sofa').replace('<svg', '<svg style="width:28px;height:28px"')}</span>
        <span class="grow"><b style="font-size:16px">Design a piece</b><br><span class="muted" style="font-size:13.5px">Preview sofas, armchairs and headboards in any store fabric, with the full price.</span></span>${icon('arrow').replace('<svg', '<svg style="width:20px;height:20px;flex-shrink:0"')}</a>
    </div>
  </div></section>

  <section class="section" style="padding-top:0"><div class="wrap">
    <div class="section-head"><div><h2>Recommended Craftsmen</h2><p>Real people behind every piece</p></div><a class="btn btn-ghost btn-sm" href="#/craftsmen">See all ${icon('arrow')}</a></div>
    <div class="grid g2">${D.people.slice(0, 4).map(Cards.pro).join('')}</div>
  </div></section>

  <section class="section" style="padding-top:0"><div class="wrap">
    <div class="section-head"><div><h2>Interior Designers</h2><p>Paid consultations with professionals</p></div><a class="btn btn-ghost btn-sm" href="#/designers">See all ${icon('arrow')}</a></div>
    <div class="grid g3 one-m">${D.designers.map(Cards.designer).join('')}</div>
  </div></section>`);
});

/* ───────────── Stores list (mockup 3) */
const SF = { minRating: 0, free: false, offers: false, area: '' };
Router.on('/stores', () => {
  const D = Store.data;
  const areas = [...new Set(D.stores.map((s) => s.area))];
  page(`<section class="wrap page-pad">
    ${head('Fabric Stores', 'Verified fabric houses — compare collections, ratings and offers.', `<div style="position:relative"><button class="btn btn-ghost btn-sm" id="filters-btn">${icon('filter')}Filters <span id="fcount"></span></button></div>`)}
    <div class="grid g4" id="store-grid"></div></section>`);
  const draw = () => {
    const list = D.stores.filter((s) => s.rating >= SF.minRating && (!SF.free || s.freeDelivery) && (!SF.offers || s.offer) && (!SF.area || s.area === SF.area));
    const n = [SF.minRating, SF.free, SF.offers, SF.area].filter(Boolean).length;
    $('#fcount').textContent = n ? `(${n})` : '';
    $('#store-grid').innerHTML = list.length ? list.map(Cards.store).join('') : `<div style="grid-column:1/-1">${UI.empty('store', 'No stores match', 'Try clearing a filter.', '<button class="btn" id="fclear">Clear filters</button>')}</div>`;
    $('#fclear')?.addEventListener('click', () => { Object.assign(SF, { minRating: 0, free: false, offers: false, area: '' }); draw(); });
    UI.observe();
  };
  $('#filters-btn').addEventListener('click', (e) => {
    e.stopPropagation();
    if ($('.menu')) return UI.closeMenus();
    const m = document.createElement('div'); m.className = 'menu'; m.style.width = '260px'; m.style.padding = '14px';
    m.innerHTML = `<b style="font-size:13px">Rating</b><div class="pills" style="margin:8px 0 12px">${[0, 4.7, 4.8].map((r) => `<button class="pill ${SF.minRating === r ? 'on' : ''}" data-r="${r}">${r ? r + '+' : 'Any'}</button>`).join('')}</div>
      <label class="check"><input type="checkbox" id="f-free" ${SF.free ? 'checked' : ''}> Free delivery</label><label class="check" style="margin-top:6px"><input type="checkbox" id="f-off" ${SF.offers ? 'checked' : ''}> Has an offer</label>
      <b style="font-size:13px;display:block;margin-top:12px">Area</b><select class="select" id="f-area" style="margin-top:6px;height:38px"><option value="">All areas</option>${areas.map((a) => `<option ${SF.area === a ? 'selected' : ''}>${esc(a)}</option>`).join('')}</select>`;
    e.currentTarget.parentElement.append(m);
    m.addEventListener('click', (ev) => { ev.stopPropagation(); const p = ev.target.closest('[data-r]'); if (p) { SF.minRating = +p.dataset.r; $$('[data-r]', m).forEach((x) => x.classList.toggle('on', x === p)); draw(); } });
    m.addEventListener('change', () => { SF.free = $('#f-free', m).checked; SF.offers = $('#f-off', m).checked; SF.area = $('#f-area', m).value; draw(); });
  });
  draw();
});

/* ───────────── Store catalog (mockup 4) */
Router.on('/store/:id', ({ id }, q) => {
  const s = Store.store(id); if (!s) return notFound();
  API.post(`/api/stores/${id}/view`).catch(() => {});
  const fabs = Store.storeFabrics(id);
  const cats = [...new Set(fabs.map((f) => f.category))];
  const main = cats.slice(0, 3); const more = cats.slice(3);
  let cat = q.get('cat') || 'All';
  let tab = q.get('tab') || 'fabrics';
  page(`<section class="wrap page-pad">
    <a class="back" href="#/stores">${icon('back')} ${esc(s.name)}</a>
    <div class="store-banner" style="margin-top:14px">${fabs.slice(0, 8).map((f) => `<img src="${asset(f.image)}" alt="">`).join('')}</div>
    <div class="store-info"><img class="logo" src="${asset(s.logo)}" alt="">
      <div class="grow"><h1 style="font-size:22px;font-weight:800">${esc(s.name)} ${s.verified ? `<span class="chip green">${icon('verify').replace('<svg', '<svg width="13" height="13"')} Verified</span>` : ''}</h1>
        <div class="row" style="gap:12px;flex-wrap:wrap;margin-top:4px">${rating(s.rating, s.reviews)}${loc(s.area)}${s.freeDelivery ? `<span class="chip ok">${icon('truck').replace('<svg', '<svg width="13" height="13"')} Free delivery</span>` : ''}${s.offer ? `<span class="chip warn">${esc(s.offer)}</span>` : ''}</div></div>
      <div class="row" style="gap:8px"><button class="btn btn-ghost btn-sm" data-act="qr" data-path="/#/store/${s.id}">${icon('qr')}Share</button><a class="btn btn-ghost btn-sm" href="tel:${esc(s.phone.replace(/\s/g, ''))}">${icon('phone')}Call store</a></div></div>
    <div class="tabs" role="tablist">${[['fabrics', `Fabrics (${fabs.length})`], ['furniture', 'Furniture'], ['about', 'Store Info'], ['reviews', 'Reviews']].map(([k, l]) => `<button role="tab" data-tab="${k}" class="${tab === k ? 'on' : ''}">${l}</button>`).join('')}</div>
    <div id="store-body"></div></section>`);
  const body = $('#store-body');
  const draw = () => {
    $$('[data-tab]').forEach((b) => b.classList.toggle('on', b.dataset.tab === tab));
    if (tab === 'fabrics') {
      const list = fabs.filter((f) => cat === 'All' || f.category === cat);
      body.innerHTML = `<div class="pills" style="margin-bottom:16px">${['All', ...main].map((c) => `<button class="pill ${cat === c ? 'on' : ''}" data-cat="${esc(c)}">${esc(c)}</button>`).join('')}
        ${more.length ? `<select class="pill" id="more-cat" aria-label="More categories" style="padding-right:10px">${['More', ...more].map((c) => `<option ${cat === c ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select>` : ''}</div>
        <div class="grid g4">${list.map((f, i) => Cards.tile(f, i)).join('')}</div>`;
      $$('[data-cat]', body).forEach((b) => b.addEventListener('click', () => { cat = b.dataset.cat; draw(); }));
      $('#more-cat', body)?.addEventListener('change', (e) => { if (e.target.value !== 'More') { cat = e.target.value; draw(); } });
    } else if (tab === 'furniture') {
      body.innerHTML = `<p class="muted" style="margin-bottom:14px">Pieces ${esc(s.name)} makes and reupholsters — open one to try it in any of the store’s fabrics.</p><div class="grid g3">${Store.storePieces(id).map(Cards.piece).join('')}</div>`;
    } else if (tab === 'about') {
      const team = Store.data.people.filter((p) => p.store === id);
      body.innerHTML = `<div class="grid g2" style="align-items:start"><div class="card card-pad"><h3 style="font-size:16px;margin-bottom:8px">${esc(s.tagline)}</h3><p class="muted">${esc(s.about)}</p><div class="divider"></div>
        <div class="kv"><span>Address</span><b>${esc(s.address)}</b></div><div class="kv"><span>Phone</span><b>${esc(s.phone)}</b></div><div class="kv"><span>Hours</span><b>${esc(s.hours)}</b></div><div class="kv"><span>Since</span><b>${s.since}</b></div></div>
        <div>${team.map(Cards.pro).join('')}</div></div>`;
    } else {
      body.innerHTML = '<div class="sk" style="height:120px"></div>';
      API.get(`/api/reviews?type=store&id=${id}`).then(({ reviews }) => {
        body.innerHTML = `<div class="card card-pad" style="max-width:720px"><div class="row" style="margin-bottom:10px"><b style="font-size:34px">${s.rating.toFixed(1)}</b><div>${rating(s.rating)}<div class="muted" style="font-size:12.5px">${s.reviews} ratings</div></div></div>
          ${reviews.length ? reviews.map((r) => `<div style="padding:12px 0;border-top:1px solid var(--border)"><div class="between"><b>${esc(r.name)}</b>${rating(r.rating)}</div><p style="margin-top:4px">${esc(r.text)}</p><small class="muted">${fmtDate(r.at)} · Verified order</small></div>`).join('') : '<p class="muted">No Gadedly reviews yet — reviews appear here after delivered orders.</p>'}</div>`;
      }).catch((e) => { body.innerHTML = `<p class="muted">${esc(e.message)}</p>`; });
    }
    history.replaceState(null, '', `#/store/${id}?tab=${tab}`); Router.current = `/store/${id}?tab=${tab}`;
    UI.observe();
  };
  $$('[data-tab]').forEach((b) => b.addEventListener('click', () => { tab = b.dataset.tab; draw(); }));
  draw();
});

/* ───────────── Search results */
Router.on('/search', (_, q) => {
  const query = (q.get('q') || '').trim();
  const D = Store.data;
  let cat = q.get('cat') || 'All'; let sort = 'featured';
  const cats = ['All', ...new Set(D.fabrics.map((f) => f.category))];
  page(`<section class="wrap page-pad">${head(query ? `Results for “${esc(query)}”` : 'All Fabrics', '', `<select class="select" id="sort" style="width:190px;height:38px"><option value="featured">Featured</option><option value="price-asc">Price: low to high</option><option value="price-desc">Price: high to low</option><option value="rating">Top rated</option></select>`)}
    <div class="pills" id="cats" style="margin-bottom:16px"></div><div id="results"></div></section>`);
  const draw = () => {
    const v = query.toLowerCase();
    let list = D.fabrics.filter((f) => (cat === 'All' || f.category === cat) && (!v || [f.name, f.type, f.palette, f.category, f.color, Store.store(f.store).name].join(' ').toLowerCase().includes(v)));
    const by = { 'price-asc': (a, b) => a.price - b.price, 'price-desc': (a, b) => b.price - a.price, rating: (a, b) => (b.rating || 0) - (a.rating || 0) };
    if (by[sort]) list = [...list].sort(by[sort]);
    $('#cats').innerHTML = cats.map((c) => `<button class="pill ${c === cat ? 'on' : ''}" data-c="${esc(c)}">${esc(c)}</button>`).join('');
    $('#results').innerHTML = list.length ? `<p class="muted" style="margin-bottom:12px;font-size:13.5px">${list.length} fabric${list.length === 1 ? '' : 's'}</p><div class="grid g5">${list.map((f, i) => Cards.tile(f, i, { showStore: true })).join('')}</div>`
      : UI.empty('search', 'No fabrics found', 'Try a different colour, weave or store name.', '<a class="btn" href="#/search">Show all fabrics</a>');
    $$('[data-c]').forEach((b) => b.addEventListener('click', () => { cat = b.dataset.c; draw(); }));
    UI.observe();
  };
  $('#sort').addEventListener('change', (e) => { sort = e.target.value; draw(); });
  draw();
});

/* ───────────── Fabric details (mockup 5) */
const ESTIMATES = [['Dining chair', 1.5], ['Armchair', 5], ['Wingback chair', 6], ['Two-seater sofa', 8], ['Three-seater sofa', 11], ['Corner sofa', 16], ['Headboard', 3.5], ['Cushion', 0.5]];
Router.on('/fabric/:id', ({ id }, q) => {
  const f = Store.fabric(id); if (!f) return notFound('This fabric is no longer listed.');
  const s = Store.store(f.store); const fav = Store.favorites.includes(id);
  const siblings = Store.storeFabrics(f.store);
  const tab = q.get('tab') || 'desc';
  const views = [['photo', `<img src="${asset(f.image)}" alt="${esc(f.name)}">`], ['zoom', `<img src="${asset(f.image)}" alt="" style="transform:scale(2.2)">`],
    ['sofa', `<div class="stage">${furnitureSVG('sofa', asset(f.image), { label: `${f.name} on a sofa` })}</div>`], ['armchair', `<div class="stage">${furnitureSVG('armchair', asset(f.image), { label: `${f.name} on an armchair` })}</div>`]];
  page(`<section class="wrap page-pad"><nav class="crumbs"><a href="#/">Home</a>/<a href="#/store/${s.id}">${esc(s.name)}</a>/<span>${esc(f.name)}</span></nav>
    <div class="detail">
      <div class="gallery"><div class="main" id="g-main">${views[0][1]}</div>
        <div class="thumbs">${views.map(([k], i) => `<button class="${i ? '' : 'on'}" data-view="${i}" aria-label="${['Photo', 'Close-up', 'On a sofa', 'On an armchair'][i]}">${k === 'photo' || k === 'zoom' ? `<img src="${asset(f.image)}" alt="" ${k === 'zoom' ? 'style="transform:scale(2.2)"' : ''}>` : furnitureSVG(k, asset(f.image))}</button>`).join('')}</div></div>
      <div>
        <h1>${esc(f.name)}</h1>
        <div class="price-big">${egp(f.price)} <small>/ meter</small></div>
        ${rating(f.rating || s.rating, f.reviews || 0)}
        <p style="margin:14px 0;color:var(--ink-2)">${esc(f.type)}. ${esc(f.description.split('. ')[0])}.</p>
        <b style="font-size:13.5px">Colors:</b>
        <div class="color-dots" style="margin:8px 0 14px">${siblings.map((x) => `<a href="#/fabric/${x.id}" class="${x.id === id ? 'on' : ''}" title="${esc(x.name)}" aria-label="${esc(x.name)}"><img src="${asset(x.image)}" alt=""></a>`).join('')}</div>
        <div style="font-size:14px;margin-bottom:14px"><b>Available:</b> <span style="color:${f.stock > 0 ? 'var(--ok)' : 'var(--err)'};font-weight:800">${f.stock > 0 ? `In Stock · ${f.stock} m` : 'Out of stock'}</span></div>
        <div class="row" style="flex-wrap:wrap"><div class="stepper"><button data-step="-0.5" aria-label="Less">−</button><input id="meters" type="number" min="0.5" step="0.5" value="1" aria-label="Meters"><button data-step="0.5" aria-label="More">+</button></div>
          <span class="muted" style="font-size:13px">meters · <b id="total" class="num" style="color:var(--ink)">${egp(f.price)}</b></span>
          <button class="btn-text btn" data-act="estimate" style="font-size:13px">${icon('ruler')}How much do I need?</button></div>
        <div class="row" style="margin-top:14px"><button class="btn" id="add" style="min-width:200px" ${f.stock <= 0 ? 'disabled' : ''}>${icon('bag')}Add to Cart</button>
          <button class="fav-btn ${fav ? 'on' : ''}" data-act="fav" data-id="${f.id}" aria-pressed="${fav}" aria-label="Save">${icon('heart')}</button>
          <button class="fav-btn" data-act="qr" data-path="/#/fabric/${f.id}" aria-label="Share or get a QR code">${icon('qr')}</button></div>
        <div class="tabs" style="margin-top:28px">${[['desc', 'Description'], ['reviews', 'Reviews'], ['store', 'Store Info']].map(([k, l]) => `<button data-t="${k}" class="${tab === k ? 'on' : ''}">${l}</button>`).join('')}</div>
        <div id="tab-body"></div>
      </div></div>
    <div class="section" style="padding-bottom:0"><div class="section-head"><h2>See it on ${esc(s.name)}’s furniture</h2></div>
      <div class="grid g3">${Store.storePieces(s.id).map((p, i) => `<a class="tile" href="#/piece/${p.id}?fabric=${f.id}" data-reveal style="--i:${i}"><div class="img"><div class="stage">${furnitureSVG(p.shape, asset(f.image))}</div></div><b>${esc(p.name)}</b><span class="price">from ${egp(p.labor + f.price * p.meters)}</span></a>`).join('')}</div></div>
  </section>`);
  const m = $('#meters'); const upd = () => { $('#total').textContent = egp(Math.max(0.5, +m.value || 0.5) * f.price); };
  $$('[data-step]').forEach((b) => b.addEventListener('click', () => { m.value = Math.max(0.5, (+m.value || 0) + +b.dataset.step); upd(); }));
  m.addEventListener('input', upd);
  const main = $('#g-main');
  $$('[data-view]').forEach((b) => b.addEventListener('click', () => { $$('[data-view]').forEach((x) => x.classList.toggle('on', x === b)); main.innerHTML = views[+b.dataset.view][1]; main.classList.remove('zoom'); }));
  main.addEventListener('pointermove', (e) => { const img = $(':scope > img', main); if (!img || $$('[data-view]')[1].classList.contains('on')) return; const r = main.getBoundingClientRect(); img.style.transformOrigin = `${(e.clientX - r.left) / r.width * 100}% ${(e.clientY - r.top) / r.height * 100}%`; main.classList.add('zoom'); });
  main.addEventListener('pointerleave', () => main.classList.remove('zoom'));
  const tb = $('#tab-body');
  const drawTab = (t) => {
    $$('[data-t]').forEach((b) => b.classList.toggle('on', b.dataset.t === t));
    if (t === 'desc') tb.innerHTML = `<p style="color:var(--ink-2)">${esc(f.description)}</p><div class="divider"></div><div class="kv"><span>Palette</span><b>${esc(f.palette || '—')}</b></div><div class="kv"><span>Material</span><b>${esc(f.composition || '—')}</b></div><div class="kv"><span>Width</span><b>${f.width} cm</b></div><div class="kv"><span>Durability</span><b>${f.rubs ? f.rubs.toLocaleString() + ' rubs' : '—'}</b></div><div class="kv"><span>Best for</span><b>${esc(f.use)}</b></div>`;
    else if (t === 'store') tb.innerHTML = `<a class="row card card-pad card-hover" href="#/store/${s.id}"><img src="${asset(s.logo)}" alt="" style="width:48px;height:48px;border-radius:12px"><div class="grow"><b>${esc(s.name)}</b><div class="muted" style="font-size:13px">${esc(s.address)} · ${esc(s.hours)}</div></div>${icon('arrow').replace('<svg', '<svg width="18"')}</a>`;
    else { tb.innerHTML = '<div class="sk" style="height:80px"></div>'; API.get(`/api/reviews?type=store&id=${s.id}`).then(({ reviews }) => { tb.innerHTML = reviews.length ? reviews.slice(0, 5).map((r) => `<div style="padding:10px 0;border-bottom:1px solid var(--border)"><div class="between"><b>${esc(r.name)}</b>${rating(r.rating)}</div><p style="margin-top:2px;font-size:14px">${esc(r.text)}</p></div>`).join('') : `<p class="muted">${esc(s.name)} has ${s.reviews} ratings averaging ${s.rating}★. Gadedly reviews appear after delivered orders.</p>`; }); }
  };
  $$('[data-t]').forEach((b) => b.addEventListener('click', () => drawTab(b.dataset.t)));
  drawTab(tab);
  $('#add').addEventListener('click', async (e) => {
    if (!Store.user) return Router.go('#/login?next=' + encodeURIComponent('#/fabric/' + id));
    const meters = Math.max(0.5, +m.value || 1);
    await Form.submit(e.currentTarget, () => addFabricToCart(f, meters, $('#g-main')));
  });
});
async function addFabricToCart(f, meters, fromEl) {
  if (Store.isBiz()) return UI.toast('Business accounts can’t shop — sign in as a customer.', 'err');
  const items = [...Store.cart]; const ex = items.find((i) => i.kind === 'fabric' && i.fabricId === f.id);
  if (ex) ex.meters = +(ex.meters + meters).toFixed(2); else items.push({ kind: 'fabric', fabricId: f.id, meters });
  try { await Store.saveCart(items); UI.flyToCart(fromEl); UI.toast(`${meters} m of ${f.name} added`, 'ok', { href: '#/cart', label: 'View cart' }); }
  catch (err) { UI.toast(err.message, 'err'); }
}

/* ───────────── Furniture designer */
Router.on('/furniture', () => {
  page(`<section class="wrap page-pad">${head('Design a piece', 'Every piece below is made or renewed by one of our stores. Open one to try their fabrics and see the full price.')}
    <div class="grid g4">${Store.data.furniture.map(Cards.piece).join('')}</div></section>`);
});
Router.on('/piece/:id', ({ id }, q) => {
  const p = Store.piece(id); if (!p) return notFound();
  const s = Store.store(p.store); const fabs = Store.storeFabrics(p.store);
  let fab = Store.fabric(q.get('fabric')); if (!fab || fab.store !== p.store) fab = Store.fabric(p.fabric) || fabs[0];
  let qty = 1;
  page(`<section class="wrap page-pad"><nav class="crumbs"><a href="#/furniture">Furniture</a>/<a href="#/store/${s.id}">${esc(s.name)}</a>/<span>${esc(p.name)}</span></nav>
    <div class="detail"><div class="gallery"><div class="main" style="cursor:default"><div class="stage" id="stage">${furnitureSVG(p.shape, asset(fab.image), { label: p.name })}</div></div></div>
    <div><h1>${esc(p.name)}</h1><div class="muted" style="margin:4px 0 14px">${esc(p.description)}</div>
      <b style="font-size:13.5px">Fabric: <span id="fab-name" style="font-weight:600">${esc(fab.name)}</span></b>
      <div class="swatch-pick" style="margin:8px 0 16px">${fabs.map((f) => `<button data-fab="${f.id}" class="${f.id === fab.id ? 'on' : ''}" title="${esc(f.name)}" aria-label="${esc(f.name)}"><img src="${asset(f.image)}" alt=""></button>`).join('')}</div>
      <div class="card card-pad" id="bd"></div>
      <div class="row" style="margin-top:14px"><div class="stepper"><button data-q="-1" aria-label="Fewer">−</button><input id="qty" type="number" value="1" min="1" aria-label="Quantity"><button data-q="1" aria-label="More">+</button></div>
        <button class="btn grow" id="add-piece">${icon('bag')}Add to Cart</button></div>
      <p class="muted" style="font-size:12.5px;margin-top:10px">Includes collection of your piece, foam where needed, upholstery and delivery · ready in about ${p.days} days.</p></div></div></section>`);
  const bd = () => { const fc = fab.price * p.meters; $('#bd').innerHTML = `<div class="kv"><span>Labour</span><b>${egp(p.labor)}</b></div><div class="kv"><span>${esc(fab.name)} · ${p.meters} m</span><b>${egp(fc)}</b></div>${qty > 1 ? `<div class="kv"><span>Quantity</span><b>× ${qty}</b></div>` : ''}<div class="kv total"><span>Total</span><b>${egp((p.labor + fc) * qty)}</b></div>`; };
  bd();
  $$('[data-fab]').forEach((b) => b.addEventListener('click', () => {
    fab = Store.fabric(b.dataset.fab); $$('[data-fab]').forEach((x) => x.classList.toggle('on', x === b));
    const st = $('#stage'); st.style.opacity = 0; setTimeout(() => { st.innerHTML = furnitureSVG(p.shape, asset(fab.image), { label: p.name }); st.style.opacity = 1; }, 180);
    $('#fab-name').textContent = fab.name; bd();
  }));
  $('#stage').style.transition = 'opacity .2s';
  const qi = $('#qty'); const setQ = (v) => { qty = Math.max(1, Math.min(20, v || 1)); qi.value = qty; bd(); };
  $$('[data-q]').forEach((b) => b.addEventListener('click', () => setQ(qty + +b.dataset.q))); qi.addEventListener('change', () => setQ(+qi.value));
  $('#add-piece').addEventListener('click', async (e) => {
    if (!Store.user) return Router.go('#/login?next=' + encodeURIComponent(`#/piece/${id}`));
    if (Store.isBiz()) return UI.toast('Business accounts can’t shop — sign in as a customer.', 'err');
    const items = [...Store.cart]; const ex = items.find((i) => i.kind === 'piece' && i.pieceId === id && i.fabricId === fab.id);
    if (ex) ex.qty = Math.min(20, ex.qty + qty); else items.push({ kind: 'piece', pieceId: id, fabricId: fab.id, qty });
    await Form.submit(e.currentTarget, async () => { try { await Store.saveCart(items); UI.toast(`${p.name} added`, 'ok', { href: '#/cart', label: 'View cart' }); } catch (err) { UI.toast(err.message, 'err'); } });
  });
});

/* ───────────── Craftsmen (mockup 7) & designers (mockup 8) */
Router.on('/craftsmen', (_, q) => {
  let sort = q.get('sort') || 'recommended';
  page(`<section class="wrap page-pad">${head('Recommended Craftsmen', 'Compare price, rating and turnaround — then request a quote.', `<div class="pills">${[['recommended', 'Recommended'], ['price', 'Price'], ['rating', 'Rating'], ['time', 'Time']].map(([k, l]) => `<button class="pill ${sort === k ? 'on' : ''}" data-s="${k}">${l}</button>`).join('')}</div>`)}<div class="grid g2" id="pros"></div></section>`);
  const days = (p) => parseInt(p.duration, 10) || 3;
  const draw = () => {
    const by = { price: (a, b) => a.priceFrom - b.priceFrom, rating: (a, b) => b.rating - a.rating, time: (a, b) => days(a) - days(b), recommended: (a, b) => b.rating * b.jobs - a.rating * a.jobs };
    $('#pros').innerHTML = [...Store.data.people].sort(by[sort]).map(Cards.pro).join('');
    $$('[data-s]').forEach((b) => b.classList.toggle('on', b.dataset.s === sort)); UI.observe();
  };
  $$('[data-s]').forEach((b) => b.addEventListener('click', () => { sort = b.dataset.s; draw(); }));
  draw();
});
Router.on('/designers', () => {
  page(`<section class="wrap page-pad">${head('Interior Designers', 'Get expert advice on colour, fabric selection and full room design.')}
    <div class="card card-pad tint-beige" style="margin-bottom:18px;display:flex;gap:14px;align-items:center" data-reveal>${icon('palette').replace('<svg', '<svg style="width:34px;height:34px;color:var(--cognac-600);flex-shrink:0"')}<div><b>Paid professional consultations</b><div class="muted" style="font-size:13.5px">Different from the free Renovation Assistant — a designer reviews your space and sends personal recommendations.</div></div></div>
    <div class="grid g2">${Store.data.designers.map(Cards.designer).join('')}</div></section>`);
});

/* ───────────── Favourites */
Router.on('/favorites', () => {
  const list = Store.favorites.map((id) => Store.fabric(id)).filter(Boolean);
  page(`<section class="wrap page-pad">${head('Saved Fabrics', Store.user ? 'Fabrics you’ve saved, synced to your account.' : 'Sign in to save fabrics.')}
    ${list.length ? `<div class="grid g5">${list.map((f, i) => Cards.tile(f, i, { showStore: true })).join('')}</div>` : UI.empty('heart', 'No saved fabrics yet', 'Tap the heart on any fabric to keep it here.', `<a class="btn" href="${Store.user ? '#/search' : '#/login?next=%23%2Ffavorites'}">${Store.user ? 'Browse fabrics' : 'Sign in'}</a>`)}</section>`);
});

Router.on('/404', () => notFound(), { notFound: true });
