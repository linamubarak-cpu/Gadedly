/* Gadedly on GitHub Pages: runs the website's Node server (server.js + lib/) inside this service worker.
   build.js puts shims.js, the catalogue (SEED_JSON) and the server's files (MODULES) above this code.

   - Requests to api/… and uploads/… go to the server's own request handler.
   - Its files (db.json, uploaded photos) live in IndexedDB, so each browser keeps its own data across visits.
   - Opening the site's address serves app.html (the normal website) once this worker is in control;
     index.html is only a loader that installs this worker on the first visit. */

const { Buffer, crypto: cryptoShim, zlib: zlibShim, path: pathShim } = NodeShims;
const SCOPE = new URL(self.registration.scope);          // e.g. https://user.github.io/Gadedly/
const BASE = SCOPE.pathname;                               // e.g. /Gadedly/
const APP_ROOT = '/app';                                   // where the server's files sit in the virtual disk
const SEED_FILE = APP_ROOT + '/data/seed.json';
const ENV = {
  PUBLIC_URL: SCOPE.href.replace(/\/+$/, ''),              // QR codes and share links point at this site
  GADEDLY_PBKDF2_ROUNDS: '2000',                           // data never leaves this browser, so fewer rounds keep phones fast
};

// ── a small virtual disk for the server's fs calls, saved to IndexedDB
const files = new Map();
const dirty = new Set();
const enoent = (p) => Object.assign(new Error(`ENOENT: no such file or directory, '${p}'`), { code: 'ENOENT' });
const fsShim = {
  mkdirSync() {},
  existsSync: (p) => files.has(p),
  readFileSync(p, opts) {
    if (!files.has(p)) throw enoent(p);
    const v = files.get(p), encoding = typeof opts === 'string' ? opts : opts && opts.encoding;
    if (encoding) return typeof v === 'string' ? v : v.toString(encoding);
    return typeof v === 'string' ? Buffer.from(v) : v;
  },
  writeFileSync(p, data) { files.set(p, typeof data === 'string' ? data : Buffer.from(data)); dirty.add(p); },
  renameSync(from, to) { if (!files.has(from)) throw enoent(from); files.set(to, files.get(from)); files.delete(from); dirty.add(from); dirty.add(to); },
  rmSync(p) { files.delete(p); dirty.add(p); },
  stat(p, cb) { setTimeout(() => (files.has(p) ? cb(null, { isFile: () => true, size: files.get(p).length }) : cb(enoent(p))), 0); },
  createReadStream(p) { return { pipe(res) { res.end(fsShim.readFileSync(p)); return res; } }; },
};

const IDB_NAME = 'gadedly-site', IDB_STORE = 'files';
let idbPromise = null;
const idb = () => idbPromise || (idbPromise = new Promise((resolve, reject) => {
  const r = indexedDB.open(IDB_NAME, 1);
  r.onupgradeneeded = () => r.result.createObjectStore(IDB_STORE);
  r.onsuccess = () => resolve(r.result);
  r.onerror = () => { idbPromise = null; reject(r.error); };
}));
async function loadFiles() {
  const db = await idb();
  await new Promise((resolve, reject) => {
    const req = db.transaction(IDB_STORE, 'readonly').objectStore(IDB_STORE).openCursor();
    req.onsuccess = () => {
      const c = req.result;
      if (!c) return resolve();
      files.set(c.key, typeof c.value === 'string' ? c.value : Buffer.from(c.value));
      c.continue();
    };
    req.onerror = () => reject(req.error);
  });
}
async function flush() {
  if (!dirty.size) return;
  const paths = [...dirty]; dirty.clear();
  const db = await idb();
  await new Promise((resolve, reject) => {
    const tx = db.transaction(IDB_STORE, 'readwrite'), st = tx.objectStore(IDB_STORE);
    for (const p of paths) {
      if (p === SEED_FILE) continue;
      if (files.has(p)) { const v = files.get(p); st.put(typeof v === 'string' ? v : new Uint8Array(v), p); } else st.delete(p);
    }
    tx.oncomplete = resolve; tx.onerror = () => reject(tx.error); tx.onabort = () => reject(tx.error);
  });
}
let saving = Promise.resolve();
const persist = () => (saving = saving.then(flush, flush));

// ── CommonJS loader for the server's files
const httpShim = { createServer: (handler) => ({ handler, listen() {}, close() {} }) };
const BUILTINS = { http: httpShim, fs: fsShim, path: pathShim, crypto: cryptoShim, zlib: zlibShim };
const process = { env: ENV, exit(code) { throw new Error(`The server stopped (exit code ${code}).`); } };
const moduleCache = {};
function makeRequire(dir) {
  const req = (name) => {
    if (BUILTINS[name]) return BUILTINS[name];
    let full = pathShim.join(dir, name);
    if (!MODULES[full] && MODULES[full + '.js']) full += '.js';
    if (moduleCache[full]) return moduleCache[full].exports;
    if (!MODULES[full]) throw new Error(`Cannot find module '${name}' from ${dir}`);
    const module = { exports: {} };
    moduleCache[full] = module;
    MODULES[full].call(module.exports, module.exports, makeRequire(pathShim.dirname(full)), module, full, pathShim.dirname(full));
    return module.exports;
  };
  req.main = undefined;   // so the server's `require.main === module` check is false and it never calls listen()
  return req;
}

// ── start the server once per worker instance
let started = null;
function start() {
  return started || (started = (async () => {
    await loadFiles();
    files.set(SEED_FILE, SEED_JSON);
    const { server } = makeRequire(APP_ROOT)('./server.js');   // loads db.json, or seeds the demo data on the first visit
    await persist();
    return server.handler;
  })().catch((e) => { started = null; throw e; }));
}

/** Runs one request through server.js's handler with Node-style req/res objects. */
async function serve(request, pathAndQuery) {
  try {
    const handler = await start();
    const body = request.method === 'GET' || request.method === 'HEAD' ? null : Buffer.from(await request.arrayBuffer());
    const response = await new Promise((resolve) => {
      const listeners = {};
      let scheduled = false;
      const req = {
        method: request.method, url: pathAndQuery, headers: Object.fromEntries(request.headers), socket: { encrypted: true },
        on(event, fn) {
          (listeners[event] = listeners[event] || []).push(fn);
          if (!scheduled) {
            scheduled = true;
            Promise.resolve().then(() => {
              if (body && body.length) (listeners.data || []).forEach((f) => f(body));
              (listeners.end || []).forEach((f) => f());
            });
          }
          return req;
        },
        destroy() {},
      };
      let status = 200, headers = {};
      const res = {
        writeHead(s, h) { status = s; headers = h || {}; return res; },
        setHeader(k, v) { headers[k] = v; },
        end(payload) { resolve(new Response(status === 204 || status === 304 ? null : payload == null ? '' : payload, { status, headers })); },
      };
      handler(req, res);
    });
    await persist();
    return response;
  } catch (e) {
    console.error('[gadedly]', e);
    return new Response(JSON.stringify({ error: 'The website hit an unexpected error. Please reload the page.' }), { status: 500, headers: { 'Content-Type': 'application/json' } });
  }
}

self.addEventListener('install', (event) => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', (event) => event.waitUntil(Promise.all([self.clients.claim(), start().catch(() => {})])));
// The loader page asks for control when it was opened with a hard reload (which skips this worker).
self.addEventListener('message', (event) => { if (event.data === 'claim') event.waitUntil(self.clients.claim()); });

self.addEventListener('fetch', (event) => {
  const url = new URL(event.request.url);
  if (url.origin !== self.location.origin) return;
  const inBase = url.pathname.startsWith(BASE);
  const rel = inBase ? url.pathname.slice(BASE.length - 1) : url.pathname;   // path as the Node server sees it
  if (rel.startsWith('/api/') || rel.startsWith('/uploads/')) {
    event.respondWith(serve(event.request, rel + url.search));
  } else if (event.request.mode === 'navigate' && inBase && (rel === '/' || rel === '/index.html')) {
    event.respondWith(fetch(BASE + 'app.html', { cache: 'no-cache' }));
  }
});
