/* Gadedly — boot + splash (mockup 1) */
'use strict';
(async function boot() {
  let firstVisit = false;
  try { firstVisit = !localStorage.getItem('gadedly.seen') && !location.hash.slice(2); } catch { /* storage blocked */ }
  $('#main').innerHTML = `<div class="splash">${['f01','f05','f13','f09'].map((f) => `<span class="sw" style="background-image:url(/assets/fabrics/${f}.jpg)"></span>`).join('')}<img src="/assets/brand/gadedly.png" alt="Gadedly" class="splash-logo"><p>Renovate · Customize · Redesign</p>${firstVisit ? '' : '<span class="splash-dots"><i></i><i></i><i></i></span>'}</div>`;
  document.body.classList.add('in-splash');
  try { await Store.boot(); }
  catch (e) { document.body.classList.remove('in-splash'); $('#main').innerHTML = UI.errorState(e.message); return; }
  UI.renderChrome();
  setInterval(async () => { if (!Store.user || document.hidden) return; try { const me = await API.get('/api/me'); Store.unread = me.unread; UI.updateBadges(); } catch { /* offline: try later */ } }, 30000);
  const start = () => { document.body.classList.remove('in-splash'); try { localStorage.setItem('gadedly.seen', '1'); } catch { /* ignore */ } Router.render(); };
  addEventListener('hashchange', () => { if (document.body.classList.contains('in-splash')) start(); else Router.render(); });
  if (firstVisit) {
    $('.splash').insertAdjacentHTML('beforeend', `<button class="btn btn-pill" id="get-started" style="height:50px;padding:0 34px;margin-top:26px">Get Started ${icon('arrow')}</button>`);
    $('#get-started').addEventListener('click', start);
  } else start();
})();
