// Unit tests for lib/qr.js and the /api/qr + /api/app-url endpoints.  Run: npm test
'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('os');
const path = require('path');
const zlib = require('zlib');
const { encodeQR, qrToSvg, qrToPng } = require('../../lib/qr');

const finderOk = (m, x0, y0) => {
  for (let y = 0; y < 7; y++) for (let x = 0; x < 7; x++) {
    const ring = Math.max(Math.abs(x - 3), Math.abs(y - 3));
    if (m[y0 + y][x0 + x] !== (ring !== 2)) return false;
  }
  return true;
};

test('size grows with the data and matches 4·version + 17', () => {
  const short = encodeQR('https://gadedly.onrender.com/');
  const long = encodeQR('https://gadedly.onrender.com/#/' + 'x'.repeat(300));
  assert.equal(short.size, short.version * 4 + 17);
  assert.ok(long.version > short.version);
  assert.equal(long.modules.length, long.size);
});

test('finder patterns sit in three corners and timing patterns alternate', () => {
  const { modules: m, size } = encodeQR('https://gadedly.onrender.com/#/store/raytex');
  assert.ok(finderOk(m, 0, 0) && finderOk(m, size - 7, 0) && finderOk(m, 0, size - 7));
  for (let i = 8; i < size - 8; i++) { assert.equal(m[6][i], i % 2 === 0); assert.equal(m[i][6], i % 2 === 0); }
  assert.equal(m[size - 8][8], true, 'dark module');
});

test('format information is valid BCH and repeated in both copies', () => {
  const { modules: m, size, mask } = encodeQR('hello');
  let a = 0; let b = 0;
  const ra = [[8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [8, 7], [8, 8], [7, 8], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8]];
  ra.forEach(([x, y], i) => { if (m[y][x]) a |= 1 << i; });
  for (let i = 0; i < 8; i++) if (m[8][size - 1 - i]) b |= 1 << i;
  for (let i = 8; i < 15; i++) if (m[size - 15 + i][8]) b |= 1 << i;
  assert.equal(a, b);
  const data = (a ^ 0x5412) >>> 10;
  assert.equal(data >>> 3, 0, 'level M'); assert.equal(data & 7, mask);
});

test('encoding is deterministic and handles UTF-8', () => {
  assert.deepEqual(encodeQR('مرحبا ✓').modules, encodeQR('مرحبا ✓').modules);
  assert.throws(() => encodeQR('x'.repeat(3000)), /too long/);
});

test('PNG output is a valid image of the expected size', () => {
  const qr = encodeQR('https://gadedly.onrender.com/');
  const png = qrToPng(qr, { scale: 5, border: 4 });
  assert.deepEqual([...png.subarray(0, 8)], [137, 80, 78, 71, 13, 10, 26, 10]);
  const px = (qr.size + 8) * 5;
  assert.equal(png.readUInt32BE(16), px); assert.equal(png.readUInt32BE(20), px);
  const idatLen = png.readUInt32BE(33); const raw = zlib.inflateSync(png.subarray(41, 41 + idatLen));
  assert.equal(raw.length, (px * 3 + 1) * px);
});

test('SVG output has a quiet zone, colours and an accessible title', () => {
  const svg = qrToSvg(encodeQR('https://a.b/'), { title: 'https://a.b/?x=<1>' });
  assert.match(svg, /^<\?xml/); assert.match(svg, /viewBox="0 0 29 29"/);
  assert.match(svg, /fill="#1E4A3B"/); assert.match(svg, /&lt;1&gt;/);
});

test('API: links use PUBLIC_URL and reject other sites', async (t) => {
  process.env.PUBLIC_URL = 'https://gadedly.example.com/';
  process.env.GADEDLY_DATA_DIR = path.join(os.tmpdir(), 'gadedly-test-' + process.pid);
  const { server } = require('../../server');
  await new Promise((r) => server.listen(0, r));
  t.after(() => { server.close(); require('fs').rmSync(process.env.GADEDLY_DATA_DIR, { recursive: true, force: true }); });
  const base = `http://127.0.0.1:${server.address().port}`;
  const app = await (await fetch(base + '/api/app-url')).json();
  assert.deepEqual(app, { url: 'https://gadedly.example.com/', configured: true });
  const r = await fetch(base + '/api/qr?path=' + encodeURIComponent('#/store/raytex') + '&download=1');
  assert.equal(r.status, 200); assert.equal(r.headers.get('content-type'), 'image/png');
  assert.equal(r.headers.get('x-qr-link'), 'https://gadedly.example.com/#/store/raytex');
  assert.match(r.headers.get('content-disposition'), /attachment; filename="gadedly-qr-store-raytex\.png"/);
  const svg = await fetch(base + '/api/qr?format=svg');
  assert.equal(svg.headers.get('content-type'), 'image/svg+xml; charset=utf-8');
  for (const bad of ['//evil.com', 'https://evil.com', 'javascript:alert(1)', '/a b']) {
    assert.equal((await fetch(base + '/api/qr?path=' + encodeURIComponent(bad))).status, 400, bad);
  }
  assert.equal((await fetch(base + '/api/qr?scale=99')).status, 400);
});
