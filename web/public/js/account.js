/* Gadedly — auth, assistant, cart & checkout, tracking, profile, notifications, global actions */
'use strict';

const homeFor = (u) => (u && ['owner', 'craftsman', 'designer', 'admin'].includes(u.role) ? '#/biz' : '#/');

/* ───────────── Auth */
const DEMO = [
  ['user', 'Customer', 'customer@gadedly.com', 'demo1234'], ['store', 'Store owner · Raytex', 'raytex@gadedly.com', 'store1234'],
  ['sofa', 'Craftsman · Karim Adel', 'karim@gadedly.com', 'craft1234'], ['palette', 'Interior designer · Nour El Din', 'designer@gadedly.com', 'design1234'],
  ['shield', 'Administrator', 'admin@gadedly.com', 'admin1234'],
];
function authPage(title, sub, form, foot) {
  page(`<div class="auth"><aside class="auth-art"><img class="photo" src="/assets/brand/hero-sofa.jpg" alt=""><img class="logo" src="/assets/brand/gadedly.png" alt="Gadedly">
    <p style="margin-top:14px;font-size:16px;color:var(--ink-2)">Renovate · Customize · Redesign</p></aside>
    <div class="auth-form"><div class="box" data-reveal><h1 style="font-size:28px;font-weight:800">${title}</h1><p class="muted" style="margin:4px 0 22px">${sub}</p>${form}${foot}</div></div></div>`);
}
Router.on('/login', (_, q) => {
  if (Store.user) return Router.go(q.get('next') || homeFor(Store.user));
  authPage('Welcome back', 'Sign in to your Gadedly account.', `<form id="login" novalidate>
    ${field('email', 'Email', { type: 'email', placeholder: 'you@example.com', attrs: 'autocomplete="email"' })}
    ${field('password', 'Password', { type: 'password', placeholder: 'Your password', attrs: 'autocomplete="current-password"' })}
    <button class="btn btn-block" type="submit">Sign in</button></form>`,
  `<p class="muted" style="margin-top:16px;text-align:center;font-size:14px">New to Gadedly? <a href="#/register" style="color:var(--green);font-weight:800">Create an account</a></p>
   <div class="demo"><b style="font-size:13px;display:block;margin:0 0 6px 4px">Demo accounts — one for each dashboard</b>
    ${DEMO.map(([ic, l, e, p]) => `<button type="button" data-demo="${e}|${p}"><span class="ic">${icon(ic)}</span><span class="grow"><b style="font-size:13px">${l}</b><br><code>${e} · ${p}</code></span></button>`).join('')}</div>`);
  const form = $('#login');
  const go = async (email, password) => {
    const btn = $('button[type=submit]', form);
    await Form.submit(btn, async () => {
      try {
        const r = await API.post('/api/auth/login', { email, password }); API.setToken(r.token); await Store.refreshMe(); UI.renderChrome();
        UI.toast(`Welcome back, ${r.user.name.split(' ')[0]}`); Router.go(q.get('next') || homeFor(r.user));
      } catch (err) { Form.setError(form, 'password', err.message); }
    });
  };
  $$('[data-demo]').forEach((b) => b.addEventListener('click', () => { const [e, p] = b.dataset.demo.split('|'); form.email.value = e; form.password.value = p; go(e, p); }));
  form.addEventListener('submit', (e) => {
    e.preventDefault();
    const v = Form.validate(form, { email: (x) => [V.req('Email is required.')(x), V.email(x)], password: (x) => [V.req('Password is required.')(x)] });
    if (v) go(v.email, v.password);
  });
});
Router.on('/register', (_, q) => {
  if (Store.user) return Router.go('#/');
  authPage('Create your account', 'It takes 30 seconds — no address needed until you order.', `<form id="reg" novalidate>
    ${field('name', 'Full name', { placeholder: 'e.g. Sarah Ahmed', attrs: 'autocomplete="name"' })}
    ${field('email', 'Email', { type: 'email', placeholder: 'you@example.com', attrs: 'autocomplete="email"' })}
    ${field('password', 'Password', { type: 'password', placeholder: 'At least 8 characters', hint: 'Use letters and numbers.', attrs: 'autocomplete="new-password"' })}
    ${field('confirm', 'Confirm password', { type: 'password', attrs: 'autocomplete="new-password"' })}
    <button class="btn btn-block" type="submit">Create account</button></form>`,
  `<p class="muted" style="margin-top:16px;text-align:center;font-size:14px">Already have an account? <a href="#/login" style="color:var(--green);font-weight:800">Sign in</a></p>`);
  $('#reg').addEventListener('submit', async (e) => {
    e.preventDefault(); const form = e.target;
    const v = Form.validate(form, {
      name: (x) => [V.min(2, 'Please enter your full name.')(x)], email: (x) => [V.req('Email is required.')(x), V.email(x)],
      password: (x) => [[x.length >= 8, 'Password must be at least 8 characters.'], [/[A-Za-z]/.test(x) && /\d/.test(x), 'Use letters and numbers.']],
      confirm: (x, all) => [[x === all.password, 'Passwords do not match.']],
    });
    if (!v) return;
    await Form.submit($('button[type=submit]', form), async () => {
      try {
        const r = await API.post('/api/auth/register', { name: v.name, email: v.email, password: v.password });
        API.setToken(r.token); await Store.refreshMe(); UI.renderChrome(); UI.toast(`Welcome to Gadedly, ${r.user.name.split(' ')[0]}!`); Router.go(q.get('next') || '#/');
      } catch (err) { Form.setError(form, err.status === 409 ? 'email' : 'password', err.message); }
    });
  });
});

/* ───────────── Renovation assistant (mockup 6) — rule-based, clearly labelled */
const AS = { piece: null, goal: null, style: null, budget: null, log: [] };
const A_PIECES = { Sofa: [11, 5500], Armchair: [5, 2800], 'Dining chair': [1.5, 800], Loveseat: [8, 4600], Headboard: [3.5, 2000], Ottoman: [2.5, 1400] };
const A_GOALS = ['Reupholster', 'Repair / foam', 'Restyle completely', 'Just choose fabric'];
const A_STYLES = ['Modern', 'Classic', 'Minimal', 'Bold'];
const A_BUDGETS = ['Under EGP 550/m', 'EGP 550–800/m', 'Premium'];
function aMatch(text, options, syn) {
  const t = text.toLowerCase();
  return options.find((o) => t.includes(o.toLowerCase())) || Object.entries(syn).find(([k]) => t.includes(k))?.[1] || null;
}
function aReset() { Object.assign(AS, { piece: null, goal: null, style: null, budget: null, log: [{ bot: true, text: 'Hi! I’m your furniture assistant. Tell me what you’d like to renovate, repair or customize.', replies: Object.keys(A_PIECES) }] }); }
function aReply(text) {
  const t = text.toLowerCase();
  if (/start over|restart/.test(t)) { aReset(); return; }
  if (!AS.piece) {
    AS.piece = aMatch(text, Object.keys(A_PIECES), { couch: 'Sofa', kanaba: 'Sofa', salon: 'Sofa', chair: 'Armchair', bed: 'Headboard', pouf: 'Ottoman' });
    return AS.piece ? { text: `Great — a ${AS.piece.toLowerCase()}. What would you like to do with it?`, replies: A_GOALS } : { text: 'I can help with sofas, armchairs, dining chairs, loveseats, headboards and ottomans. Which one is it?', replies: Object.keys(A_PIECES) };
  }
  if (!AS.goal) {
    AS.goal = aMatch(text, A_GOALS, { fabric: 'Reupholster', upholst: 'Reupholster', torn: 'Reupholster', broken: 'Repair / foam', repair: 'Repair / foam', foam: 'Repair / foam', fix: 'Repair / foam', sag: 'Repair / foam', redesign: 'Restyle completely', style: 'Restyle completely', choose: 'Just choose fabric', suggest: 'Just choose fabric' });
    return AS.goal ? { text: 'Great! What style are you looking for?', replies: A_STYLES } : { text: 'Is it about new fabric, fixing damage (springs, foam, legs) or a complete restyle?', replies: A_GOALS };
  }
  if (!AS.style) {
    AS.style = aMatch(text, A_STYLES, { contemporary: 'Modern', simple: 'Minimal', clean: 'Minimal', vintage: 'Classic', traditional: 'Classic', colorful: 'Bold', statement: 'Bold' });
    return AS.style ? { text: 'And what fabric budget per meter feels right?', replies: A_BUDGETS } : { text: 'Pick the closest style — modern, classic, minimal or bold.', replies: A_STYLES };
  }
  if (!AS.budget) {
    AS.budget = aMatch(text, A_BUDGETS, { cheap: A_BUDGETS[0], low: A_BUDGETS[0], under: A_BUDGETS[0], mid: A_BUDGETS[1], medium: A_BUDGETS[1], luxury: A_BUDGETS[2], high: A_BUDGETS[2], any: A_BUDGETS[2] }) || A_BUDGETS[1];
    const [meters, labour] = A_PIECES[AS.piece];
    const cats = { Classic: ['Jacquard', 'Velvet'], Minimal: ['Weave', 'Satin'], Bold: ['Velvet', 'Jacquard', 'Stripe'] }[AS.style] || ['Weave', 'Satin', 'Stripe'];
    const [lo, hi] = { [A_BUDGETS[0]]: [0, 550], [A_BUDGETS[2]]: [750, 1e9] }[AS.budget] || [550, 800];
    let picks = Store.data.fabrics.filter((f) => cats.includes(f.category) && f.price >= lo && f.price <= hi).sort((a, b) => (b.rating || 0) - (a.rating || 0));
    if (picks.length < 3) picks = Store.data.fabrics.filter((f) => cats.includes(f.category)).sort((a, b) => Math.abs(a.price - (lo + Math.min(hi, 1200)) / 2) - Math.abs(b.price - (lo + Math.min(hi, 1200)) / 2));
    picks = picks.slice(0, 3);
    const repair = AS.goal === 'Repair / foam'; const fabricOnly = AS.goal === 'Just choose fabric';
    const lab = fabricOnly ? 0 : Math.round(labour * (repair ? 1.3 : 1));
    const minP = Math.min(...picks.map((f) => f.price)), maxP = Math.max(...picks.map((f) => f.price));
    const services = [!fabricOnly && 'Reupholstery', repair && 'Foam & spring replacement', repair && 'Frame repair', AS.goal === 'Restyle completely' && 'Design consultation'].filter(Boolean);
    const person = Store.personById(repair ? 'p2' : fabricOnly ? 'p4' : 'p1');
    return [{ text: `Here’s your plan for the ${AS.piece.toLowerCase()}:\n\n• Fabric needed: about ${meters} m\n• ${services.length ? 'Services: ' + services.join(', ') : 'Fabric purchase only'}\n• Estimated total: ${egp(meters * minP + lab)} – ${egp(meters * maxP + lab)}\n\nThese ${AS.style.toLowerCase()} fabrics fit your budget:`, fabrics: picks.map((f) => f.id) },
      { text: repair ? 'For repairs I recommend this craftsman — restoration is his speciality:' : 'This craftsman is a great match for the job:', person: person?.id, designer: AS.goal === 'Restyle completely', replies: ['Start over'] }];
  }
  if (/craft/.test(t)) return { text: 'You can compare all craftsmen by price, rating and turnaround on the Craftsmen page.', link: ['#/craftsmen', 'View craftsmen'], replies: ['Start over'] };
  if (/design/.test(t)) return { text: 'A designer can plan the whole room with you. Consultations are paid and booked separately.', designer: true, replies: ['Start over'] };
  return { text: 'Tap a fabric to open it, or say “start over” to plan another piece.', replies: ['Start over'] };
}
function aMsgHTML(m, last) {
  if (!m.bot) return `<div class="msg me">${esc(m.text)}</div>`;
  const fabs = (m.fabrics || []).map((id) => Store.fabric(id)).filter(Boolean);
  const p = m.person && Store.personById(m.person);
  return `<div class="bot-row"><span class="bot-ic">${icon('bot')}</span><div class="msg bot">${esc(m.text)}</div></div>
    ${fabs.length ? `<div class="chat-extra"><div class="row" style="gap:8px;flex-wrap:wrap">${fabs.map((f) => `<a href="#/fabric/${f.id}" style="width:110px"><img src="${asset(f.image)}" alt="" style="width:110px;height:84px;object-fit:cover;border-radius:10px"><small style="display:block;font-weight:700;font-size:11.5px;margin-top:3px" class="ellipsis">${esc(f.name)}</small><small class="muted" style="font-size:11px">${egp(f.price)}/m</small></a>`).join('')}</div><a class="btn-text btn" href="#/search" style="font-size:13px;margin-top:6px">View Fabrics ${icon('arrow')}</a></div>` : ''}
    ${p ? `<div class="chat-extra"><div class="card" style="display:flex;gap:10px;align-items:center;padding:10px;max-width:380px"><img src="${asset(p.photo)}" alt="" style="width:46px;height:46px;border-radius:10px;object-fit:cover"><div class="grow"><b style="font-size:13.5px">${esc(p.name)}</b><div class="muted" style="font-size:12px">${esc(p.role)}</div></div><button class="btn btn-xs" data-act="book" data-kind="craftsman" data-id="${p.id}">Request Quote</button></div></div>` : ''}
    ${m.designer ? `<div class="chat-extra"><a class="btn btn-ghost btn-sm" href="#/designers">${icon('palette')}Talk to an interior designer (paid)</a></div>` : ''}
    ${m.link ? `<div class="chat-extra"><a class="btn btn-ghost btn-sm" href="${m.link[0]}">${m.link[1]}</a></div>` : ''}
    ${last && m.replies?.length ? `<div class="chat-extra pills" style="flex-wrap:wrap">${m.replies.map((r) => `<button class="pill" data-reply="${esc(r)}">${esc(r)}</button>`).join('')}</div>` : ''}`;
}
Router.on('/assistant', () => {
  if (!AS.log.length) aReset();
  page(`<section class="wrap page-pad" style="max-width:820px">${head('Renovation Assistant', 'Free guided help · rule-based suggestions from our live catalogue (not an AI chatbot).', '<button class="btn btn-ghost btn-sm" id="a-reset">' + icon('refresh') + 'Start over</button>')}
    <div class="card chat"><div class="chat-log" id="log" aria-live="polite"></div>
      <form class="chat-input" id="a-form"><input id="a-in" placeholder="Type your message..." autocomplete="off" aria-label="Message"><button class="send" aria-label="Send">${icon('arrow')}</button></form></div></section>`);
  const log = $('#log');
  const draw = (typing) => { log.innerHTML = AS.log.map((m, i) => aMsgHTML(m, i === AS.log.length - 1)).join('') + (typing ? `<div class="bot-row"><span class="bot-ic">${icon('bot')}</span><div class="msg bot typing"><span></span><span></span><span></span></div></div>` : ''); log.scrollTop = log.scrollHeight; };
  const send = (text) => {
    text = text.trim(); if (!text) return;
    if (/start over|restart/i.test(text)) { aReset(); draw(); return; }
    AS.log.push({ bot: false, text }); draw(true);
    setTimeout(() => { const r = aReply(text); if (r) [].concat(r).forEach((m) => AS.log.push({ bot: true, ...m })); draw(); }, 550);
  };
  log.addEventListener('click', (e) => { const r = e.target.closest('[data-reply]'); if (r) send(r.dataset.reply); });
  $('#a-form').addEventListener('submit', (e) => { e.preventDefault(); send($('#a-in').value); $('#a-in').value = ''; });
  $('#a-reset').addEventListener('click', () => { aReset(); draw(); });
  draw();
});

/* ───────────── Cart + order summary & payment (mockup 9) */
Router.on('/cart', () => {
  if (Store.isBiz()) return page(`<section class="wrap page-pad">${UI.empty('bag', 'Shopping is for customer accounts', 'You’re signed in with a business account. Use the customer demo account to shop.', '<a class="btn" href="#/biz">Go to dashboard</a>')}</section>`);
  const items = Store.cart; const u = Store.user;
  if (!items.length) return page(`<section class="wrap page-pad">${head('Order Summary')}${UI.empty('bag', 'Your cart is empty', 'Add fabric by the meter, or design a furniture piece in the fabric you love.', '<a class="btn" href="#/search">Browse fabrics</a>')}</section>`);
  const stores = [...new Set(items.map((it) => (it.kind === 'fabric' ? Store.fabric(it.fabricId)?.store : Store.piece(it.pieceId)?.store)))];
  const subtotal = items.reduce((s, it) => s + Store.itemPrice(it), 0);
  const delivery = stores.reduce((s, sid) => s + (items.some((it) => it.kind === 'piece' && Store.piece(it.pieceId)?.store === sid) ? Store.data.settings.pieceDeliveryFee : Store.data.settings.deliveryFee), 0);
  const addresses = u.addresses || [];
  page(`<section class="wrap page-pad">${head('Order Summary', `${items.length} item${items.length > 1 ? 's' : ''}${stores.length > 1 ? ` from ${stores.length} stores — each ships separately` : ''}`)}
    <form id="co" novalidate class="summary-layout"><div>
      <div class="card card-pad" style="margin-bottom:16px">${items.map((it, idx) => {
        if (it.kind === 'fabric') { const f = Store.fabric(it.fabricId); return `<div class="line-item"><a class="im" href="#/fabric/${f.id}"><img src="${asset(f.image)}" alt=""></a><div><b>${esc(f.name)}</b><div class="muted" style="font-size:12.5px">${egp(f.price)}/m · ${esc(Store.store(f.store).name)}</div>
          <div class="row" style="margin-top:6px;gap:8px"><div class="stepper sm"><button type="button" data-cart="dec" data-i="${idx}" aria-label="Less">−</button><input value="${it.meters}" data-cart="set" data-i="${idx}" type="number" step="0.5" min="0.5" aria-label="Meters"><button type="button" data-cart="inc" data-i="${idx}" aria-label="More">+</button></div><small class="muted">m</small></div></div>
          <div style="text-align:right"><b class="num">${egp(Store.itemPrice(it))}</b><br><button type="button" class="icon-btn" data-cart="rm" data-i="${idx}" aria-label="Remove">${icon('trash')}</button></div></div>`; }
        const p = Store.piece(it.pieceId), f = Store.fabric(it.fabricId); return `<div class="line-item"><a class="im" href="#/piece/${p.id}?fabric=${f.id}">${furnitureSVG(p.shape, asset(f.image))}</a><div><b>${esc(p.name)}</b><div class="muted" style="font-size:12.5px">in ${esc(f.name)} · ${p.meters} m + labour</div>
          <div class="row" style="margin-top:6px"><div class="stepper sm"><button type="button" data-cart="dec" data-i="${idx}" aria-label="Fewer">−</button><input value="${it.qty}" data-cart="set" data-i="${idx}" type="number" min="1" aria-label="Quantity"><button type="button" data-cart="inc" data-i="${idx}" aria-label="More">+</button></div></div></div>
          <div style="text-align:right"><b class="num">${egp(Store.itemPrice(it))}</b><br><button type="button" class="icon-btn" data-cart="rm" data-i="${idx}" aria-label="Remove">${icon('trash')}</button></div></div>`;
      }).join('')}</div>
      <div class="card card-pad"><h3 style="font-size:16px;margin-bottom:12px">Delivery details</h3>
        ${addresses.length ? `<div style="margin-bottom:8px">${addresses.map((a, i) => `<label class="radio-line"><input type="radio" name="addrPick" value="${i}" ${i === 0 ? 'checked' : ''}>${esc(a)}</label>`).join('')}<label class="radio-line"><input type="radio" name="addrPick" value="new">New address</label></div>` : ''}
        <div id="new-addr" style="${addresses.length ? 'display:none' : ''}">${field('address', 'Delivery address', { textarea: true, placeholder: 'Building, street, area, city', attrs: 'rows="2"' })}<label class="check" style="margin:-6px 0 12px"><input type="checkbox" name="saveAddress" checked> Save this address</label></div>
        <div class="form-row">${field('phone', 'Phone number', { type: 'tel', value: u.phone || '', placeholder: '+20 1xx xxx xxxx' })}${field('notes', 'Notes (optional)', { placeholder: 'e.g. call before arriving' })}</div></div>
    </div>
    <aside class="card card-pad sticky">
      <div class="kv"><span>Subtotal</span><b class="num">${egp(subtotal)}</b></div><div class="kv"><span>Delivery Fee</span><b class="num">${egp(delivery)}</b></div>
      <div class="kv total"><span>Total</span><b class="num">${egp(subtotal + delivery)}</b></div>
      <h3 style="font-size:15px;margin:18px 0 10px">Payment Method</h3>
      <label class="radio-line"><input type="radio" name="method" value="card" checked>Credit Card<span class="end"><span class="visa">VISA</span><span class="mc"><i></i><i></i></span></span></label>
      <label class="radio-line"><input type="radio" name="method" value="cod">Cash on Delivery</label>
      <div id="card-fields" style="margin-top:8px">${field('card', 'Card number', { placeholder: '4242 4242 4242 4242', attrs: 'inputmode="numeric" maxlength="19" autocomplete="off"' })}
        <div class="form-row">${field('exp', 'Expiry', { placeholder: 'MM/YY', attrs: 'maxlength="5" autocomplete="off"' })}${field('cvc', 'CVC', { placeholder: '123', attrs: 'maxlength="4" inputmode="numeric" autocomplete="off"' })}</div></div>
      <div class="sim">${icon('info')}<span>Demo checkout — card details are only format-checked, never stored or charged.</span></div>
      <button class="btn btn-block" type="submit" style="height:48px">Pay Now</button>
      <p class="muted" style="font-size:12px;text-align:center;margin-top:8px">${icon('shield').replace('<svg', '<svg width="13" height="13" style="vertical-align:-2px"')} Your payment is secured and encrypted</p>
    </aside></form></section>`);
  const form = $('#co');
  const pick = () => form.addrPick ? (form.querySelector('[name=addrPick]:checked')?.value ?? 'new') : 'new';
  form.addEventListener('change', (e) => {
    $('#card-fields').style.display = form.method.value === 'card' ? '' : 'none';
    $('button[type=submit]', form).textContent = form.method.value === 'card' ? 'Pay Now' : 'Place Order';
    $('#new-addr').style.display = pick() === 'new' ? '' : 'none';
  });
  $('[name=card]').addEventListener('input', (e) => { e.target.value = e.target.value.replace(/\D/g, '').slice(0, 16).replace(/(\d{4})(?=\d)/g, '$1 '); });
  $('[name=exp]').addEventListener('input', (e) => { let v = e.target.value.replace(/\D/g, '').slice(0, 4); if (v.length > 2) v = v.slice(0, 2) + '/' + v.slice(2); e.target.value = v; });
  const mutate = async (fn) => { const next = Store.cart.map((x) => ({ ...x })); fn(next); try { await Store.saveCart(next); } catch (err) { UI.toast(err.message, 'err'); } Router.render(); };
  form.addEventListener('click', (e) => {
    const b = e.target.closest('button[data-cart]'); if (!b) return;
    const i = +b.dataset.i;
    mutate((next) => { const it = next[i]; const k = it.kind === 'fabric' ? 'meters' : 'qty'; const st = it.kind === 'fabric' ? .5 : 1;
      if (b.dataset.cart === 'rm') next.splice(i, 1); else it[k] = Math.max(st, +(it[k] + (b.dataset.cart === 'inc' ? st : -st)).toFixed(2)); });
  });
  form.addEventListener('change', (e) => { const inp = e.target.closest('input[data-cart="set"]'); if (!inp) return; const i = +inp.dataset.i; mutate((next) => { const it = next[i]; if (it.kind === 'fabric') it.meters = Math.max(.5, Math.round((+inp.value || .5) * 2) / 2); else it.qty = Math.max(1, Math.min(20, Math.round(+inp.value || 1))); }); });
  form.addEventListener('submit', async (e) => {
    e.preventDefault(); const card = form.method.value === 'card'; const usingNew = pick() === 'new';
    const rules = { phone: (x) => [V.req('Phone number is required.')(x), V.phone(x)] };
    if (usingNew) rules.address = (x) => [V.min(8, 'Please enter your full delivery address.')(x)];
    if (card) Object.assign(rules, {
      card: (x) => [[x.replace(/\s/g, '').length === 16, 'Card number must be 16 digits.']],
      exp: (x) => { const [mm, yy] = x.split('/').map(Number); const ok = mm >= 1 && mm <= 12 && yy >= 0; return [[ok, 'Use MM/YY.'], [ok && new Date(2000 + yy, mm) > new Date(), 'This card has expired.']]; },
      cvc: (x) => [[/^\d{3,4}$/.test(x), '3 or 4 digits.']],
    });
    const v = Form.validate(form, rules); if (!v) return;
    const address = usingNew ? v.address : addresses[+pick()];
    await Form.submit($('button[type=submit]', form), async () => {
      try {
        const r = await API.post('/api/orders', { address, phone: v.phone, notes: v.notes, method: v.method, card: v.card, saveAddress: usingNew && !!form.saveAddress?.checked });
        await Store.refreshMe(); UI.updateBadges();
        page(`<section class="wrap page-pad" style="max-width:640px;text-align:center"><div class="way" style="margin-bottom:22px">${truckSVG()}<div class="road"></div></div>
          <h1 class="page-title">Thank you, ${esc(Store.user.name.split(' ')[0])}!</h1><p class="muted" style="margin:6px 0 22px">${r.orders.length > 1 ? `Your cart was split into ${r.orders.length} orders, one per store.` : 'Your order is with the store.'} You’ll get a notification at every step.</p>
          <div style="text-align:left;display:grid;gap:10px">${r.orders.map((o) => Cards.orderRow(o, '#/order/' + o.id)).join('')}</div><a class="btn" href="#/order/${r.orders[0].id}" style="margin-top:20px">Track your order</a></section>`);
        UI.afterRender();
      } catch (err) { UI.toast(err.message, 'err'); }
    });
  });
}, { auth: true });

const truckSVG = () => `<svg class="truck" viewBox="0 0 160 90" aria-hidden="true"><rect x="8" y="22" width="86" height="46" rx="6" fill="#3F7A62"/><rect x="18" y="32" width="30" height="20" rx="3" fill="#E6EFEA"/><path d="M94 36h30l18 18v14H94z" fill="#1E4A3B"/><path d="M102 42h18l10 10h-28z" fill="#E6EFEA"/><circle cx="34" cy="70" r="10" fill="#1C2420"/><circle cx="34" cy="70" r="4" fill="#EADFCB"/><circle cx="122" cy="70" r="10" fill="#1C2420"/><circle cx="122" cy="70" r="4" fill="#EADFCB"/><path d="M58 14c6-10 18-10 22 0" stroke="#C8925A" stroke-width="3" fill="none"/><rect x="60" y="30" width="24" height="18" rx="2" fill="#C8925A"/></svg>`;

/* ───────────── Orders & tracking (mockup 10) */
Router.on('/orders', async () => {
  page(`<section class="wrap page-pad" style="max-width:900px">${head('My Orders')}<div id="ol">${'<div class="sk" style="height:84px;margin-bottom:10px"></div>'.repeat(3)}</div></section>`);
  const { orders } = await API.get('/api/orders');
  const mine = orders.filter((o) => o.userId === Store.user.id);
  $('#ol').innerHTML = mine.length ? `<div style="display:grid;gap:10px">${mine.map((o) => Cards.orderRow(o, '#/order/' + o.id)).join('')}</div>`
    : UI.empty('receipt', 'No orders yet', 'When you place an order it shows up here with live tracking.', '<a class="btn" href="#/stores">Start shopping</a>');
  UI.observe();
}, { auth: true });

function timelineHTML(o) {
  const steps = Store.data.steps; const cancelled = o.status === 'cancelled';
  const reached = cancelled ? Math.max(0, ...o.history.filter((h) => typeof h.status === 'number').map((h) => h.status)) : o.status;
  const when = (i) => o.history.find((h) => h.status === i);
  const rows = steps.map((label, i) => {
    const h = when(i); const done = i < reached || (i === reached && (i === steps.length - 1 || cancelled)); const now = !done && i === reached;
    return `<div class="tl ${done ? 'done' : now ? 'now' : 'future'}" style="--i:${i}"><div class="dot">${done ? icon('check') : ''}</div><div><b>${esc(label)}</b><small>${h ? fmtDate(h.at, true) : now ? 'In progress' : i === steps.length - 1 && !cancelled ? 'Estimated ' + fmtDate(new Date(new Date(o.createdAt).getTime() + 7 * 864e5).toISOString()) : ''}</small></div></div>`;
  });
  if (cancelled) { const h = o.history.find((x) => x.status === 'cancelled'); rows.push(`<div class="tl cancel" style="--i:${steps.length}"><div class="dot">${icon('x')}</div><div><b>Cancelled${h?.by === 'customer' ? ' by you' : h?.by === 'owner' ? ' by the store' : ''}</b><small>${h ? fmtDate(h.at, true) : ''}</small></div></div>`); }
  return `<div class="timeline">${rows.join('')}</div>`;
}
function threadHTML(msgs, meFrom, formId, placeholder) {
  return `<div class="thread">${msgs.length ? msgs.map((m) => `<div class="bubble ${m.from === meFrom ? 'me' : ''}">${m.from !== meFrom ? `<div class="who">${esc(m.name)}</div>` : ''}${esc(m.text)}<small>${fmtDate(m.at, true)}</small></div>`).join('') : `<p class="muted" style="font-size:13px">${placeholder}</p>`}</div>
    <form class="row" id="${formId}"><input class="input grow" name="text" placeholder="Write a message…" aria-label="Message" autocomplete="off"><button class="btn btn-sm">${icon('arrow')}</button></form>`;
}
function bindThread(formId, url) {
  $('#' + formId)?.addEventListener('submit', async (e) => {
    e.preventDefault(); const t = e.target.text.value.trim(); if (!t) return;
    await Form.submit($('button', e.target), async () => { try { await API.post(url, { text: t }); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
  });
}
Router.on('/order/:id', async ({ id }) => {
  page(`<section class="wrap page-pad"><div class="sk" style="height:360px"></div></section>`);
  const { order: o, reviews } = await API.get('/api/orders/' + encodeURIComponent(id));
  const s = Store.store(o.storeId); const last = Store.data.steps.length - 1; const cancelled = o.status === 'cancelled';
  const crafts = o.craftsmanId ? Store.personById(o.craftsmanId) : null;
  const waiting = cancelled || o.status === last ? '' : o.status <= 1 ? `Waiting for ${s.name} to ${o.status === 0 ? 'confirm your order' : 'hand the fabric to the craftsman'}` : `${o.craftsmanName} is working on it · next: ${Store.data.steps[o.status + 1]}`;
  const eta = new Date(new Date(o.createdAt).getTime() + 7 * 864e5).toISOString();
  page(`<section class="wrap page-pad"><a class="back" href="#/orders">${icon('back')} My orders</a>
    <div class="page-head" style="margin-top:12px"><div><h1 class="page-title">Track Your Order</h1><p class="muted">${o.id} · ${esc(s.name)} · placed ${fmtDate(o.createdAt, true)}</p></div>${statusChip(o)}</div>
    <div class="track"><div>
      <div class="card card-pad">${timelineHTML(o)}</div>
      <div class="card card-pad" style="margin-top:16px"><h3 style="font-size:15.5px;margin-bottom:10px">Messages</h3>${threadHTML(o.messages, 'customer', 'o-msg', `Ask ${esc(s.name)}${o.craftsmanName ? ` or ${esc(o.craftsmanName)}` : ''} anything about this order.`)}</div>
    </div><div>
      <div class="way">${truckSVG()}<div class="road"></div><b style="font-size:16px;display:block">${cancelled ? 'This order was cancelled' : o.status === last ? 'Delivered — enjoy!' : o.status >= 5 ? 'Your order is on its way!' : 'Your order is being prepared'}</b>
        ${!cancelled && o.status < last ? `<p class="muted" style="font-size:13px;margin-top:4px">Estimated delivery: ${fmtDate(eta)}</p>` : ''}${waiting ? `<p style="font-size:12.5px;color:var(--green);font-weight:700;margin-top:6px">${esc(waiting)}</p>` : ''}</div>
      <div class="card card-pad" style="margin-top:16px;display:flex;gap:12px;align-items:center">${crafts ? `<img src="${asset(crafts.photo)}" alt="" style="width:50px;height:50px;border-radius:50%;object-fit:cover">` : `<span class="bot-ic" style="width:50px;height:50px">${icon('sofa')}</span>`}
        <div class="grow"><small class="muted">Your craftsman</small><br><b>${crafts ? esc(crafts.name) : 'Not assigned yet'}</b><br>${crafts ? rating(crafts.rating, crafts.jobs) : `<small class="muted">${esc(s.name)} will assign one</small>`}</div>
        <a class="icon-btn" href="tel:${esc(s.phone.replace(/\s/g, ''))}" aria-label="Call store">${icon('phone')}</a></div>
      <div class="card card-pad" style="margin-top:16px"><h3 style="font-size:15.5px;margin-bottom:6px">Order details</h3>
        ${o.items.map((i) => `<div class="line-item"><div class="im">${itemThumb(i)}</div><div><b>${esc(i.name)}</b><div class="muted" style="font-size:12.5px">${i.kind === 'piece' ? `in ${esc(i.fabricName)} × ${i.qty}` : `${i.meters} m × ${egp(i.unitPrice)}`}</div></div><b class="num">${egp(i.total)}</b></div>`).join('')}
        <div class="kv"><span>Subtotal</span><b>${egp(o.subtotal)}</b></div><div class="kv"><span>Delivery Fee</span><b>${egp(o.delivery)}</b></div><div class="kv total"><span>Total</span><b>${egp(o.total)}</b></div>
        <p class="muted" style="font-size:12.5px;margin-top:8px">${o.payment.method === 'card' ? `Card •••• ${esc(o.payment.last4 || '')} (simulated)` : 'Cash on delivery'} · ${esc(o.address)}</p></div>
      ${!cancelled && o.status <= 1 ? `<button class="btn btn-ghost btn-block" style="margin-top:12px;color:var(--err)" data-act="cancel-order" data-id="${o.id}">Cancel order</button>` : ''}
      ${o.status === last && !o.reviewed ? `<button class="btn btn-block" style="margin-top:12px" data-act="review" data-url="/api/orders/${o.id}/review" data-name="${esc(s.name)}">${icon('star')}Rate your experience</button>` : ''}
      ${reviews.length ? `<div class="card card-pad" style="margin-top:12px"><b>Your review</b><div>${rating(reviews[0].rating)}</div><p style="font-size:14px;margin-top:4px">${esc(reviews[0].text)}</p></div>` : ''}
    </div></div></section>`);
  bindThread('o-msg', `/api/orders/${o.id}/messages`);
}, { auth: true });

/* ───────────── Customer booking detail */
Router.on('/booking/:id', async ({ id }) => {
  page(`<section class="wrap page-pad"><div class="sk" style="height:300px"></div></section>`);
  const { booking: b } = await API.get('/api/bookings/' + id);
  const recs = b.recommendations.map((x) => Store.fabric(x)).filter(Boolean);
  const pro = b.kind === 'designer' ? Store.designer(b.providerId) : Store.personById(b.providerId);
  page(`<section class="wrap page-pad" style="max-width:860px"><a class="back" href="#/profile/bookings">${icon('back')} My bookings</a>
    <div class="page-head" style="margin-top:12px"><div><h1 class="page-title">${b.kind === 'designer' ? 'Design consultation' : 'Quote request'}</h1><p class="muted">${esc(b.providerName)} · ${esc(b.date)}, ${esc(b.slot)}</p></div>${bookingChip(b.status)}</div>
    <div class="grid g2" style="align-items:start"><div class="card card-pad">
      <div class="row" style="margin-bottom:10px">${b.kind === 'designer' ? mono(b.providerName, pro?.color || '#1E4A3B', 48) : `<img src="${asset(pro?.photo)}" alt="" style="width:48px;height:48px;border-radius:12px;object-fit:cover">`}<div><b>${esc(b.providerName)}</b><div class="muted" style="font-size:13px">${esc(pro?.title || pro?.role || '')}</div></div></div>
      <div class="kv"><span>When</span><b>${esc(b.date)}, ${esc(b.slot)}</b></div><div class="kv"><span>${b.kind === 'designer' ? 'Session fee' : 'Quote from'}</span><b>${egp(b.price)}</b></div>${b.note ? `<div class="kv"><span>Your note</span><b>${esc(b.note)}</b></div>` : ''}
      ${['Requested', 'Accepted'].includes(b.status) ? `<button class="btn btn-ghost btn-block" style="margin-top:12px;color:var(--err)" data-act="booking-cancel" data-id="${b.id}">Cancel booking</button>` : ''}
      ${b.status === 'Completed' && !b.reviewed ? `<button class="btn btn-block" style="margin-top:12px" data-act="review" data-url="/api/bookings/${b.id}/review" data-name="${esc(b.providerName)}">${icon('star')}Rate ${esc(b.providerName.split(' ')[0])}</button>` : ''}</div>
    <div>${b.response || recs.length ? `<div class="card card-pad tint-blue" style="margin-bottom:16px"><b>Recommendations</b><p style="margin:6px 0 10px;font-size:14px">${esc(b.response)}</p><div class="grid g3">${recs.map((f, i) => Cards.tile(f, i)).join('')}</div></div>` : ''}
      <div class="card card-pad"><h3 style="font-size:15.5px;margin-bottom:10px">Messages</h3>${threadHTML(b.messages, 'customer', 'b-msg', `Send ${esc(b.providerName)} details or measurements.`)}</div></div></div></section>`);
  bindThread('b-msg', `/api/bookings/${b.id}/messages`);
  UI.observe();
}, { auth: true });

/* ───────────── Profile (mockup 11) */
function profileShell(active, content) {
  const u = Store.user;
  const items = [['', 'user', 'My Profile'], ['orders', 'receipt', 'My Orders'], ['bookings', 'calendar', 'My Bookings'], ['saved', 'heart', 'Saved Fabrics'], ['addresses', 'pin', 'Addresses'], ['notifications', 'bell', 'Notifications'], ['security', 'settings', 'Security']];
  page(`<section class="wrap page-pad"><div class="profile">
    <nav class="card side-menu" aria-label="Profile">${items.map(([k, ic, l]) => `<a href="${k === 'orders' ? '#/orders' : k === 'saved' ? '#/favorites' : k === 'notifications' ? '#/notifications' : '#/profile' + (k ? '/' + k : '')}" class="${active === k ? 'on' : ''}">${icon(ic)}${l}${k === 'notifications' && Store.unread ? `<span class="cnt">${Store.unread}</span>` : ''}</a>`).join('')}
      <button data-act="logout">${icon('logout')}Logout</button></nav>
    <div>${content}</div></div></section>`);
  return u;
}
Router.on('/profile', () => {
  const u = Store.user;
  profileShell('', `<div class="card card-pad"><div class="me-head"><span class="avatar">${initials(u.name)}</span><div class="grow"><h2 style="font-size:20px;font-weight:800">${esc(u.name)}</h2><p class="muted">${esc(u.email)}</p></div><button class="btn btn-ghost btn-sm" id="edit-btn">${icon('edit')}Edit Profile</button></div></div>
    <div class="card card-pad" style="margin-top:16px" id="info"><div class="between"><h3 style="font-size:15.5px">Personal Information</h3></div>
      <div class="kv"><span>Phone</span><b>${esc(u.phone || '—')}</b></div><div class="kv"><span>Location</span><b>${esc(u.location || '—')}</b></div><div class="kv"><span>Member since</span><b>${fmtDate(u.createdAt)}</b></div></div>`);
  $('#edit-btn').addEventListener('click', () => UI.modal(`<h2>Edit profile</h2><form id="pf" novalidate style="margin-top:14px">${field('name', 'Full name', { value: u.name })}${field('phone', 'Phone', { type: 'tel', value: u.phone || '' })}${field('location', 'Location', { value: u.location || '', placeholder: 'e.g. Cairo, Egypt' })}
    <div class="foot"><button type="button" class="btn btn-ghost" data-close>Cancel</button><button class="btn" type="submit">Save</button></div></form>`, {
    onMount: (ov, close) => $('#pf', ov).addEventListener('submit', async (e) => {
      e.preventDefault(); const f = e.target; const v = Form.validate(f, { name: (x) => [V.min(2, 'Please enter your name.')(x)], phone: (x) => [V.phone(x)] }); if (!v) return;
      await Form.submit($('button[type=submit]', f), async () => { try { const r = await API.put('/api/me', v); Store.user = r.user; UI.renderChrome(); close(); UI.toast('Profile saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
    }),
  }));
}, { auth: true });
Router.on('/profile/bookings', async () => {
  profileShell('bookings', `<h2 style="font-size:20px;font-weight:800;margin-bottom:14px">My Bookings</h2><div id="bl"><div class="sk" style="height:80px"></div></div>`);
  const { bookings } = await API.get('/api/bookings');
  $('#bl').innerHTML = bookings.length ? bookings.map((b) => `<a class="card card-hover order-row" href="#/booking/${b.id}" style="margin-bottom:10px"><span class="bot-ic" style="width:52px;height:52px;border-radius:12px;background:${b.kind === 'designer' ? 'var(--tint-blue)' : 'var(--tint-rose)'}">${icon(b.kind === 'designer' ? 'palette' : 'sofa')}</span>
    <div class="grow"><b>${esc(b.providerName)}</b><div class="muted" style="font-size:12.5px">${b.kind === 'designer' ? 'Consultation' : 'Quote request'} · ${esc(b.date)}, ${esc(b.slot)}</div>${b.note ? `<div class="ellipsis" style="font-size:12.5px">${esc(b.note)}</div>` : ''}</div><div class="end">${bookingChip(b.status)}<b>${egp(b.price)}</b></div></a>`).join('')
    : UI.empty('calendar', 'No bookings yet', 'Request a quote from a craftsman or book a designer consultation.', '<a class="btn" href="#/craftsmen">Find a craftsman</a>');
}, { auth: true });
Router.on('/profile/addresses', () => {
  const u = Store.user;
  profileShell('addresses', `<div class="between" style="margin-bottom:14px"><h2 style="font-size:20px;font-weight:800">Addresses</h2></div>
    ${(u.addresses || []).map((a, i) => `<div class="card card-pad row" style="margin-bottom:10px">${icon('pin').replace('<svg', '<svg width="20" height="20" style="color:var(--green)"')}<span class="grow">${esc(a)}</span><button class="icon-btn" data-del-addr="${i}" aria-label="Delete address">${icon('trash')}</button></div>`).join('') || '<p class="muted" style="margin-bottom:12px">No saved addresses yet.</p>'}
    <form class="card card-pad" id="af" novalidate>${field('address', 'Add a new address', { placeholder: 'Building, street, area, city' })}<button class="btn btn-sm">Save address</button></form>`);
  $('#af').addEventListener('submit', async (e) => { e.preventDefault(); const v = Form.validate(e.target, { address: (x) => [V.min(8, 'Please enter the full address.')(x)] }); if (!v) return; try { const r = await API.post('/api/me/addresses', v); Store.user = r.user; UI.toast('Address saved'); Router.render(); } catch (err) { UI.toast(err.message, 'err'); } });
  $$('[data-del-addr]').forEach((b) => b.addEventListener('click', async () => { const r = await API.del('/api/me/addresses/' + b.dataset.delAddr); Store.user = r.user; Router.render(); }));
}, { auth: true });
Router.on('/profile/security', () => {
  profileShell('security', `<form class="card card-pad" id="pw" novalidate style="max-width:520px"><h2 style="font-size:18px;font-weight:800;margin-bottom:14px">Change password</h2>
    ${field('current', 'Current password', { type: 'password', attrs: 'autocomplete="current-password"' })}${field('next', 'New password', { type: 'password', hint: '8+ characters with letters and numbers.', attrs: 'autocomplete="new-password"' })}<button class="btn">Update password</button></form>`);
  $('#pw').addEventListener('submit', async (e) => {
    e.preventDefault(); const f = e.target; const v = Form.validate(f, { current: (x) => [V.req('Enter your current password.')(x)], next: (x) => [[x.length >= 8 && /[A-Za-z]/.test(x) && /\d/.test(x), '8+ characters with letters and numbers.']] }); if (!v) return;
    await Form.submit($('button', f), async () => { try { await API.post('/api/me/password', v); f.reset(); UI.toast('Password updated'); } catch (err) { Form.setError(f, 'current', err.message); } });
  });
}, { auth: true });

/* ───────────── Notifications (mockup 14) — every role */
function noteIcon(t) {
  if (/review/i.test(t)) return ['star', 'var(--tint-beige)', 'var(--star)'];
  if (/message/i.test(t)) return ['chat', 'var(--tint-blue)', 'var(--info)'];
  if (/cancel/i.test(t)) return ['x', 'var(--err-bg)', 'var(--err)'];
  if (/deliver|complet/i.test(t)) return ['check', 'var(--ok-bg)', 'var(--ok)'];
  if (/quote|consult|booking|request/i.test(t)) return ['calendar', 'var(--tint-rose)', '#C0614A'];
  if (/welcome|offer/i.test(t)) return ['gift', 'var(--cognac-100)', 'var(--cognac-600)'];
  return ['bag', 'var(--green-50)', 'var(--green)'];
}
Router.on('/notifications', async () => {
  const biz = Store.isBiz();
  const content = `<div class="between" style="margin-bottom:12px"><h2 style="font-size:20px;font-weight:800">${icon('bell').replace('<svg', '<svg width="20" height="20" style="vertical-align:-3px"')} Notifications</h2><button class="btn btn-ghost btn-sm" id="read-all">${icon('check')}Mark all read</button></div><div class="card" style="padding:6px" id="nl"><div class="sk" style="height:60px;margin:8px"></div></div>`;
  if (biz) bizShell('notifications', 'Notifications', '', content); else profileShell('notifications', content);
  const { notifications } = await API.get('/api/notifications');
  $('#nl').innerHTML = notifications.length ? notifications.map((n) => { const [ic, bg, fg] = noteIcon(n.title); return `<a class="note ${n.read ? '' : 'unread'}" href="${esc(n.link || '#/')}" data-note="${n.id}"><span class="ic" style="background:${bg};color:${fg}">${icon(ic)}</span><div class="grow"><b>${esc(n.title)}</b><div style="font-size:13px;color:var(--ink-2)">${esc(n.body)}</div><small>${ago(n.at)}</small></div></a>`; }).join('')
    : UI.empty('bell', 'All quiet', 'Order updates, requests and messages will show up here.');
  $('#nl').addEventListener('click', (e) => { const a = e.target.closest('[data-note]'); if (a && a.classList.contains('unread')) { API.post('/api/notifications/read', { id: a.dataset.note }).then(() => { Store.unread = Math.max(0, Store.unread - 1); UI.updateBadges(); }); } });
  $('#read-all').addEventListener('click', async () => { await API.post('/api/notifications/read'); Store.unread = 0; UI.updateBadges(); $$('.note.unread').forEach((n) => n.classList.remove('unread')); UI.toast('All caught up'); });
}, { auth: true });

/* ───────────── Global actions */
const SLOTS = ['10:00 AM', '12:00 PM', '2:00 PM', '4:00 PM', '6:00 PM'];
/* ───────────── Share & QR code — the link comes from the server (PUBLIC_URL), never from a hard-coded address */
const PUBLIC_PAGES = /^#\/(|stores|store\/[^/]+|fabric\/[^/]+|piece\/[^/]+|furniture|craftsmen|designers|assistant|search)(\?.*)?$/;
function shareTargets(current) {
  const D = Store.data; const list = [];
  if (current && current !== '/') list.push([current, 'This page']);
  list.push(['/', 'Gadedly home'], ['/#/stores', 'All fabric stores']);
  D.stores.forEach((s) => list.push([`/#/store/${s.id}`, `Store · ${s.name}`]));
  list.push(['/#/craftsmen', 'Craftsmen'], ['/#/designers', 'Interior designers'], ['/#/assistant', 'Renovation Assistant']);
  return list.filter((x, i, a) => a.findIndex((y) => y[0] === x[0]) === i);
}
async function openQR(path) {
  const here = PUBLIC_PAGES.test(location.hash || '#/') ? '/' + (location.hash || '#/') : '/';
  let current = path || here; let base = { url: location.origin + '/', configured: false };
  try { base = await API.get('/api/app-url'); } catch { /* fall back to the browser's address */ }
  const qrSrc = (p, fmt, dl) => `/api/qr?path=${encodeURIComponent(p)}&format=${fmt}${dl ? '&download=1' : ''}`;
  const full = (p) => base.url.replace(/\/$/, '') + (p === '/' ? '/' : p);
  const local = /\/\/(localhost|127\.|0\.0\.0\.0|\[::1\])/.test(base.url);
  UI.modal(`<h2>${icon('qr').replace('<svg', '<svg width="22" height="22" style="vertical-align:-4px;margin-right:6px"')}Share & QR code</h2>
    <p class="muted">Scan with a phone camera to open the page, or download the code for posters and slides.</p>
    <div class="qr-box"><div class="qr-img"><img id="qr-img" alt="QR code" width="240" height="240"></div>
      <div class="grow" style="min-width:0">${field('qrpage', 'Page', { options: shareTargets(current), value: current })}
        <label class="field" style="display:block;margin-bottom:12px"><span style="font-size:13px;font-weight:700;display:block;margin-bottom:6px">Link</span>
          <span class="row" style="gap:6px"><input class="input grow" id="qr-link" readonly aria-label="Link"><button type="button" class="btn btn-ghost btn-sm" id="qr-copy">${icon('copy')}Copy</button></span></label>
        <div class="row" style="flex-wrap:wrap;gap:8px"><a class="btn btn-sm" id="qr-png" download>${icon('download')}PNG</a><a class="btn btn-ghost btn-sm" id="qr-svg" download>${icon('download')}SVG</a>
          <button type="button" class="btn btn-ghost btn-sm" id="qr-share" ${navigator.share ? '' : 'hidden'}>${icon('share')}Share</button></div></div></div>
    ${local ? `<div class="sim" style="margin-top:14px">${icon('info')}<span>This link points to <b>${esc(base.url)}</b>, which only works on this computer. Phones need the public address: set the <code>PUBLIC_URL</code> environment variable on the server (see docs).</span></div>` : ''}`, {
    wide: true,
    onMount: (ov) => {
      const draw = () => {
        const img = $('#qr-img', ov); img.style.opacity = .3; img.onload = () => { img.style.opacity = 1; };
        img.src = qrSrc(current, 'svg'); $('#qr-link', ov).value = full(current);
        $('#qr-png', ov).href = qrSrc(current, 'png', 1); $('#qr-svg', ov).href = qrSrc(current, 'svg', 1);
      };
      $('[name=qrpage]', ov).addEventListener('change', (e) => { current = e.target.value; draw(); });
      $('#qr-copy', ov).addEventListener('click', async () => {
        const inp = $('#qr-link', ov);
        try { await navigator.clipboard.writeText(inp.value); } catch { inp.select(); document.execCommand('copy'); }
        UI.toast('Link copied');
      });
      $('#qr-share', ov).addEventListener('click', async () => {
        const url = full(current); const title = $('[name=qrpage]', ov).selectedOptions[0].textContent;
        try {
          const blob = await (await fetch(qrSrc(current, 'png'))).blob();
          const file = new File([blob], 'gadedly-qr.png', { type: 'image/png' });
          if (navigator.canShare?.({ files: [file] })) await navigator.share({ title: `Gadedly · ${title}`, text: url, url, files: [file] });
          else await navigator.share({ title: `Gadedly · ${title}`, url });
        } catch (err) { if (err.name !== 'AbortError') UI.toast('Sharing isn’t available here — copy the link instead.', 'err'); }
      });
      draw();
    },
  });
}

const Actions = {
  qr(el) { openQR(el.dataset.path); },
  async fav(el) {
    if (!Store.user) return Router.go('#/login?next=' + encodeURIComponent(location.hash));
    if (Store.isBiz()) return UI.toast('Saving fabrics is for customer accounts.', 'err');
    try {
      const r = await API.post('/api/favorites/' + el.dataset.id); Store.favorites = r.favorites;
      $$(`[data-act="fav"][data-id="${el.dataset.id}"]`).forEach((b) => { b.classList.toggle('on', r.saved); b.setAttribute('aria-pressed', r.saved); if (r.saved) { b.classList.remove('pop'); void b.offsetWidth; b.classList.add('pop'); } });
      UI.updateBadges(); UI.toast(r.saved ? 'Saved to your fabrics' : 'Removed from saved', 'ok', r.saved ? { href: '#/favorites', label: 'View' } : null);
    } catch (e) { UI.toast(e.message, 'err'); }
  },
  async 'quick-add'(el) {
    if (!Store.user) return Router.go('#/login?next=' + encodeURIComponent(location.hash));
    const f = Store.fabric(el.dataset.id); el.disabled = true;
    await addFabricToCart(f, 1, el.closest('.tile')?.querySelector('.img'));
    el.disabled = false;
  },
  menu(el) {
    if ($('.menu')) return UI.closeMenus();
    const u = Store.user; const biz = Store.isBiz();
    const m = document.createElement('div'); m.className = 'menu';
    m.innerHTML = `<div class="who"><b style="display:block">${esc(u.name)}</b><small class="muted">${esc(u.email)} · ${{ owner: 'Store owner', craftsman: 'Craftsman', designer: 'Interior designer', admin: 'Administrator' }[u.role] || 'Customer'}</small></div>
      ${biz ? `<a href="#/biz">${icon('dashboard')}Dashboard</a><a href="#/notifications">${icon('bell')}Notifications</a>` : `<a href="#/profile">${icon('user')}My profile</a><a href="#/orders">${icon('receipt')}My orders</a><a href="#/profile/bookings">${icon('calendar')}My bookings</a><a href="#/favorites">${icon('heart')}Saved fabrics</a>`}
      <button data-act="logout">${icon('logout')}Sign out</button>`;
    el.parentElement.append(m);
  },
  search(el) { UI.openSearch(el); },
  async logout() {
    try { await API.post('/api/auth/logout'); } catch { /* local sign-out is enough */ }
    Store.signOutLocal(); UI.renderChrome(); UI.toast('Signed out'); Router.go('#/');
  },
  'pw-toggle'(el) { const i = el.previousElementSibling; const show = i.type === 'password'; i.type = show ? 'text' : 'password'; el.innerHTML = icon(show ? 'eyeoff' : 'eye'); },
  estimate() {
    const id = location.hash.split('/fabric/')[1]?.split('?')[0]; const f = Store.fabric(id); if (!f) return;
    UI.modal(`<h2>How much fabric do I need?</h2><p class="muted">Typical amounts for ${f.width} cm wide fabric — your craftsman confirms the exact cut.</p><div style="margin-top:12px">${ESTIMATES.map(([l, v]) => `<button class="radio-line" style="width:100%;background:#fff" data-est="${v}">${l}<span class="end muted" style="font-weight:600">${v} m · ${egp(v * f.price)}</span></button>`).join('')}</div>`, {
      onMount: (ov, close) => $$('[data-est]', ov).forEach((b) => b.addEventListener('click', () => { $('#meters').value = b.dataset.est; $('#meters').dispatchEvent(new Event('input')); close(); })),
    });
  },
  'pro-profile'(el) {
    const p = Store.personById(el.dataset.id); const s = Store.store(p.store);
    UI.modal(`<div class="row" style="align-items:flex-start;gap:16px"><img src="${asset(p.photo)}" alt="" style="width:96px;height:96px;border-radius:16px;object-fit:cover"><div><h2 style="padding:0">${esc(p.name)}</h2><div class="muted">${esc(p.role)} · ${p.years} years · ${esc(s?.name || '')}</div>${rating(p.rating, p.jobs)}</div></div>
      <p style="margin:14px 0;font-family:var(--serif);font-style:italic;font-size:16px">“${esc(p.quote)}”</p><div class="row" style="flex-wrap:wrap;gap:6px">${(p.skills || []).map((k) => `<span class="chip">${esc(k)}</span>`).join('')}</div>
      <div class="kv" style="margin-top:12px"><span>Price range</span><b>${egp(p.priceFrom)} – ${p.priceTo}</b></div><div class="kv"><span>Typical turnaround</span><b>${esc(p.duration)} days</b></div>
      <div class="foot"><a class="btn btn-ghost" href="#/store/${s?.id}" data-close>Works at ${esc(s?.name || '')}</a><button class="btn" data-act="book" data-kind="craftsman" data-id="${p.id}">Request Quote</button></div>`);
  },
  'designer-profile'(el) {
    const d = Store.designer(el.dataset.id);
    UI.modal(`<div class="row" style="gap:16px">${mono(d.name, d.color, 84)}<div><h2 style="padding:0">${esc(d.name)}</h2><div class="muted">${esc(d.title)} · ${d.years} years</div>${rating(d.rating, d.reviews)}</div></div>
      <p style="margin:14px 0">${esc(d.bio)}</p><div class="row" style="gap:6px">${d.styles.map((s) => `<span class="chip">${esc(s)}</span>`).join('')}</div>
      <div class="foot"><button class="btn" data-act="book" data-kind="designer" data-id="${d.id}">Book Consultation · ${egp(d.price)}</button></div>`);
  },
  book(el) {
    if (!Store.user) return Router.go('#/login?next=' + encodeURIComponent(location.hash));
    if (Store.role() !== 'customer') return UI.toast('Bookings are made from a customer account.', 'err');
    $$('.overlay').forEach((o) => o.remove());
    const kind = el.dataset.kind; const pro = kind === 'designer' ? Store.designer(el.dataset.id) : Store.personById(el.dataset.id);
    const days = Array.from({ length: 7 }, (_, i) => { const d = new Date(); d.setDate(d.getDate() + i + 1); return d; });
    const label = (d) => `${d.toLocaleDateString('en-GB', { weekday: 'short' })} ${d.getDate()}/${d.getMonth() + 1}`;
    UI.modal(`<h2>${kind === 'designer' ? 'Book a consultation' : 'Request a quote'}</h2><p class="muted">${esc(pro.name)} · ${esc(kind === 'designer' ? pro.title : pro.role)}</p>
      <form id="bk" novalidate style="margin-top:14px"><b style="font-size:13px">Day</b><div class="pills" style="margin:8px 0 14px">${days.map((d, i) => `<button type="button" class="pill ${i ? '' : 'on'}" data-day="${label(d)}">${label(d)}</button>`).join('')}</div>
      <b style="font-size:13px">Time</b><div class="pills" style="margin:8px 0 14px;flex-wrap:wrap">${SLOTS.map((s) => `<button type="button" class="pill" data-slot="${s}">${s}</button>`).join('')}</div>
      ${field('note', kind === 'designer' ? 'What do you need help with?' : 'What needs doing?', { textarea: true, placeholder: kind === 'designer' ? 'Room, style, budget…' : 'e.g. 3-seater sofa, torn fabric, sagging seat', attrs: 'rows="3"' })}
      <div class="kv total" style="font-size:15px"><span>${kind === 'designer' ? 'Session fee' : 'Visit & quote from'}</span><b>${egp(kind === 'designer' ? pro.price : pro.priceFrom)}</b></div>
      <p class="muted" style="font-size:12.5px">Nothing is charged now — ${kind === 'designer' ? 'pay after the session' : 'the craftsman confirms the final quote'}.</p>
      <div class="foot"><button type="button" class="btn btn-ghost" data-close>Cancel</button><button class="btn" type="submit">${kind === 'designer' ? 'Book Consultation' : 'Request Quote'}</button></div></form>`, {
      onMount: (ov, close) => {
        let day = label(days[0]); let slot = null;
        $$('[data-day]', ov).forEach((b) => b.addEventListener('click', () => { day = b.dataset.day; $$('[data-day]', ov).forEach((x) => x.classList.toggle('on', x === b)); }));
        $$('[data-slot]', ov).forEach((b) => b.addEventListener('click', () => { slot = b.dataset.slot; $$('[data-slot]', ov).forEach((x) => x.classList.toggle('on', x === b)); }));
        $('#bk', ov).addEventListener('submit', async (e) => {
          e.preventDefault(); if (!slot) return UI.toast('Please choose a time.', 'err');
          await Form.submit($('button[type=submit]', e.target), async () => {
            try { const r = await API.post('/api/bookings', { kind, providerId: pro.id, date: day, slot, note: e.target.note.value }); close(); UI.toast(`${kind === 'designer' ? 'Consultation' : 'Quote'} requested — ${pro.name.split(' ')[0]} has been notified`, 'ok', { href: '#/booking/' + r.booking.id, label: 'View' }); }
            catch (err) { UI.toast(err.message, 'err'); }
          });
        });
      },
    });
  },
  async 'cancel-order'(el) {
    if (!(await UI.confirm('Cancel this order?', 'Fabric is returned to stock and the store is notified. This cannot be undone.', { confirm: 'Cancel order', danger: true }))) return;
    try { await API.patch('/api/orders/' + el.dataset.id, { action: 'cancel' }); UI.toast('Order cancelled'); Router.render(); } catch (e) { UI.toast(e.message, 'err'); }
  },
  async 'booking-cancel'(el) {
    if (!(await UI.confirm('Cancel this booking?', 'The professional will be notified.', { confirm: 'Cancel booking', danger: true }))) return;
    try { await API.patch('/api/bookings/' + el.dataset.id, { action: 'cancel' }); UI.toast('Booking cancelled'); Router.render(); } catch (e) { UI.toast(e.message, 'err'); }
  },
  review(el) {
    let stars = 5;
    UI.modal(`<h2>Rate ${esc(el.dataset.name)}</h2><form id="rv" novalidate style="margin-top:12px"><div class="row" style="gap:4px;margin-bottom:12px" role="radiogroup" aria-label="Rating">${[1, 2, 3, 4, 5].map((n) => `<button type="button" class="icon-btn" data-star="${n}" aria-label="${n} stars" style="color:var(--star)">${starIcon.replace('<svg', '<svg width="28" height="28" fill="currentColor"')}</button>`).join('')}</div>
      ${field('text', 'Your review', { textarea: true, placeholder: 'Quality, craftsmanship, communication…' })}<div class="foot"><button type="button" class="btn btn-ghost" data-close>Cancel</button><button class="btn" type="submit">Publish review</button></div></form>`, {
      onMount: (ov, close) => {
        const paint = () => $$('[data-star]', ov).forEach((b) => { b.style.opacity = +b.dataset.star <= stars ? 1 : .25; });
        $$('[data-star]', ov).forEach((b) => b.addEventListener('click', () => { stars = +b.dataset.star; paint(); })); paint();
        $('#rv', ov).addEventListener('submit', async (e) => {
          e.preventDefault(); const v = Form.validate(e.target, { text: (x) => [V.min(4, 'Please write a few words.')(x)] }); if (!v) return;
          await Form.submit($('button[type=submit]', e.target), async () => { try { await API.post(el.dataset.url, { rating: stars, text: v.text }); close(); await Store.reloadCatalog(); UI.toast('Thanks! Your review is live.'); Router.render(); } catch (err) { Form.setError(e.target, 'text', err.message); } });
        });
      },
    });
  },
};
document.addEventListener('click', (e) => {
  const el = e.target.closest('[data-act]');
  if (el && Actions[el.dataset.act]) { e.preventDefault(); e.stopPropagation(); Actions[el.dataset.act](el, e); return; }
  if (!e.target.closest('.menu, .search-pop')) UI.closeMenus();
});
