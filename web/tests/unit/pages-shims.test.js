// The GitHub Pages build runs the server in the browser with web/pages/shims.js in place of Node's built-ins.
// These tests check the shims give the same results as Node.
'use strict';
const test = require('node:test');
const assert = require('node:assert');
const nodeCrypto = require('crypto');
const zlib = require('zlib');
const S = require('../../pages/shims.js');

test('sha256 matches Node', () => {
  for (const len of [0, 1, 55, 56, 63, 64, 65, 119, 120, 1000]) {
    const data = nodeCrypto.randomBytes(len);
    assert.strictEqual(S.sha256(new Uint8Array(data)).toString('hex'), nodeCrypto.createHash('sha256').update(data).digest('hex'), `length ${len}`);
  }
});

test('pbkdf2Sync matches Node (short and long passwords, several rounds)', () => {
  const cases = [['demo1234', 'abc', 1, 32], ['demo1234', nodeCrypto.randomBytes(16).toString('hex'), 2000, 32], ['x'.repeat(100), 'salt', 3, 64], ['', 's', 5, 20]];
  for (const [pw, salt, rounds, len] of cases) {
    assert.strictEqual(S.crypto.pbkdf2Sync(pw, salt, rounds, len, 'sha256').toString('hex'), nodeCrypto.pbkdf2Sync(pw, salt, rounds, len, 'sha256').toString('hex'), `${rounds} rounds`);
  }
});

test('Buffer conversions match Node', () => {
  const text = 'Gadedly — قماش ✓';
  assert.deepStrictEqual([...S.Buffer.from(text)], [...Buffer.from(text)]);
  assert.strictEqual(S.Buffer.from(text).toString('utf8'), text);
  const raw = nodeCrypto.randomBytes(300);
  assert.strictEqual(S.Buffer.from(raw.toString('base64'), 'base64').toString('hex'), raw.toString('hex'));
  assert.strictEqual(S.Buffer.from(raw.toString('hex'), 'hex').toString('base64'), raw.toString('base64'));
  const b = S.Buffer.alloc(12); b.writeUInt32BE(0xdeadbeef, 0); b.writeUInt32LE(0x01020304, 4); b.writeUInt16LE(0xabcd, 8);
  assert.strictEqual(b.toString('hex'), '' + 'deadbeef' + '04030201' + 'cdab' + '0000');
  assert.ok(S.Buffer.isBuffer(S.Buffer.concat([b, S.Buffer.from('x')])));
});

test('zlib output inflates back to the input with Node', () => {
  for (const len of [0, 10, 65535, 65536, 200000]) {
    const data = nodeCrypto.randomBytes(len);
    assert.ok(zlib.inflateSync(S.zlib.deflateSync(new Uint8Array(data))).equals(data), `deflateSync ${len}`);
    assert.ok(zlib.inflateRawSync(S.zlib.deflateRawSync(new Uint8Array(data))).equals(data), `deflateRawSync ${len}`);
  }
});

test('path behaves like path.posix', () => {
  const p = require('path').posix;
  for (const args of [['/app/lib', '..', 'data'], ['/app', 'data/uploads'], ['/app/data/uploads', 'x.jpg']]) assert.strictEqual(S.path.join(...args), p.join(...args));
  for (const x of ['/a/b/../c/./d', '/uploads/../../etc', 'a/../../b']) assert.strictEqual(S.path.normalize(x), p.normalize(x));
  assert.strictEqual(S.path.basename('/uploads/img_1.jpg'), 'img_1.jpg');
  assert.strictEqual(S.path.extname('/uploads/img_1.jpg'), '.jpg');
  assert.strictEqual(S.path.dirname('/app/lib/db.js'), '/app/lib');
});
