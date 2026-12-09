/* Browser versions of the Node built-ins that server.js and lib/ use: Buffer, crypto, zlib, path.
   Only the parts the server calls are implemented. build.js puts this file into the service worker;
   tests/unit/pages-shims.test.js checks it against Node's own modules. */
'use strict';
const NodeShims = (() => {
  const enc = new TextEncoder(), dec = new TextDecoder();

  // ── Buffer
  class Buffer extends Uint8Array {
    static from(v, encoding) {
      if (typeof v === 'string') {
        if (encoding === 'hex') {
          const b = new Buffer(v.length >> 1);
          for (let i = 0; i < b.length; i++) b[i] = parseInt(v.substr(i * 2, 2), 16);
          return b;
        }
        if (encoding === 'base64') return Buffer.from(atob(v), 'latin1');
        if (encoding === 'ascii' || encoding === 'latin1' || encoding === 'binary') {
          const b = new Buffer(v.length);
          for (let i = 0; i < v.length; i++) b[i] = v.charCodeAt(i) & 255;
          return b;
        }
        const u = enc.encode(v);
        return new Buffer(u.buffer, u.byteOffset, u.length);
      }
      if (v instanceof ArrayBuffer) return new Buffer(v);
      const b = new Buffer(v.length);
      b.set(v);
      return b;
    }
    static alloc(n) { return new Buffer(n); }
    static isBuffer(v) { return v instanceof Buffer; }
    static concat(list) {
      const out = new Buffer(list.reduce((n, b) => n + b.length, 0));
      let o = 0;
      for (const b of list) { out.set(b, o); o += b.length; }
      return out;
    }
    toString(encoding) {
      if (encoding === 'hex') { let s = ''; for (let i = 0; i < this.length; i++) s += (this[i] < 16 ? '0' : '') + this[i].toString(16); return s; }
      if (encoding === 'base64' || encoding === 'latin1' || encoding === 'ascii' || encoding === 'binary') {
        let s = '';
        for (let i = 0; i < this.length; i += 0x8000) s += String.fromCharCode.apply(null, this.subarray(i, i + 0x8000));
        return encoding === 'base64' ? btoa(s) : s;
      }
      return dec.decode(this);
    }
    view() { return new DataView(this.buffer, this.byteOffset, this.length); }
    writeUInt32BE(v, o = 0) { this.view().setUint32(o, v >>> 0, false); return o + 4; }
    writeUInt32LE(v, o = 0) { this.view().setUint32(o, v >>> 0, true); return o + 4; }
    writeUInt16BE(v, o = 0) { this.view().setUint16(o, v & 0xffff, false); return o + 2; }
    writeUInt16LE(v, o = 0) { this.view().setUint16(o, v & 0xffff, true); return o + 2; }
  }
  const bytes = (v) => (typeof v === 'string' ? Buffer.from(v) : v);

  // ── SHA-256, HMAC and PBKDF2 (synchronous, because the server's code is synchronous)
  const K = new Uint32Array([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2]);
  const IV = new Uint32Array([0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]);
  const W = new Uint32Array(64);
  /** One SHA-256 block: updates state H (8 words) with message M (16 words). */
  function compress(H, M) {
    for (let i = 0; i < 16; i++) W[i] = M[i];
    for (let i = 16; i < 64; i++) {
      const x = W[i - 15], y = W[i - 2];
      W[i] = W[i - 16] + (((x >>> 7) | (x << 25)) ^ ((x >>> 18) | (x << 14)) ^ (x >>> 3)) + W[i - 7] + (((y >>> 17) | (y << 15)) ^ ((y >>> 19) | (y << 13)) ^ (y >>> 10));
    }
    let a = H[0], b = H[1], c = H[2], d = H[3], e = H[4], f = H[5], g = H[6], h = H[7];
    for (let i = 0; i < 64; i++) {
      const t1 = (h + (((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7))) + ((e & f) ^ (~e & g)) + K[i] + W[i]) | 0;
      const t2 = ((((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10))) + ((a & b) ^ (a & c) ^ (b & c))) | 0;
      h = g; g = f; f = e; e = (d + t1) | 0; d = c; c = b; b = a; a = (t1 + t2) | 0;
    }
    H[0] += a; H[1] += b; H[2] += c; H[3] += d; H[4] += e; H[5] += f; H[6] += g; H[7] += h;
  }
  /** Hashes msg, continuing from `state` after `prefixLen` bytes (a multiple of 64) were already hashed. */
  function digest(state, prefixLen, msg) {
    const H = Uint32Array.from(state);
    const padLen = (msg.length + 9 + 63) & ~63;
    const buf = new Uint8Array(padLen);
    buf.set(msg); buf[msg.length] = 0x80;
    const dv = new DataView(buf.buffer);
    const bits = (prefixLen + msg.length) * 8;
    dv.setUint32(padLen - 8, Math.floor(bits / 0x100000000)); dv.setUint32(padLen - 4, bits >>> 0);
    const M = new Uint32Array(16);
    for (let off = 0; off < padLen; off += 64) {
      for (let i = 0; i < 16; i++) M[i] = dv.getUint32(off + i * 4);
      compress(H, M);
    }
    return H;
  }
  const wordsToBytes = (w) => { const b = new Buffer(w.length * 4); for (let i = 0; i < w.length; i++) b.writeUInt32BE(w[i], i * 4); return b; };
  const sha256 = (msg) => wordsToBytes(digest(IV, 0, bytes(msg)));
  /** SHA-256 state after one block of key XOR pad: the starting point of HMAC's inner and outer hashes. */
  function blockState(padByte, key) {
    const p = new Uint8Array(64).fill(padByte);
    for (let i = 0; i < key.length; i++) p[i] ^= key[i];
    const dv = new DataView(p.buffer); const M = new Uint32Array(16);
    for (let i = 0; i < 16; i++) M[i] = dv.getUint32(i * 4);
    const H = Uint32Array.from(IV); compress(H, M); return H;
  }
  function hmacState(key) {
    if (key.length > 64) key = sha256(key);
    return { inner: blockState(0x36, key), outer: blockState(0x5c, key) };
  }
  const hmacWords = (st, msg) => digest(st.outer, 64, wordsToBytes(digest(st.inner, 64, msg)));
  function pbkdf2Sha256(password, salt, rounds, keylen) {
    const st = hmacState(bytes(password)); salt = bytes(salt);
    const out = new Buffer(keylen);
    const M = new Uint32Array(16), H = new Uint32Array(8), T = new Uint32Array(8);
    for (let block = 1, pos = 0; pos < keylen; block++, pos += 32) {
      const s = new Uint8Array(salt.length + 4); s.set(salt); new DataView(s.buffer).setUint32(salt.length, block);
      let U = hmacWords(st, s); T.set(U);
      for (let r = 1; r < rounds; r++) {
        // HMAC of a 32-byte message: one block for the inner hash, one for the outer
        M.set(U); M[8] = 0x80000000; M.fill(0, 9, 15); M[15] = (64 + 32) * 8;
        H.set(st.inner); compress(H, M);
        M.set(H); H.set(st.outer); compress(H, M);
        U = H; for (let k = 0; k < 8; k++) T[k] ^= H[k];
      }
      out.set(wordsToBytes(T).subarray(0, Math.min(32, keylen - pos)), pos);
    }
    return out;
  }
  const crypto = {
    randomBytes(n) { const b = new Buffer(n); globalThis.crypto.getRandomValues(b); return b; },
    pbkdf2Sync(password, salt, rounds, keylen, algo) {
      if (algo !== 'sha256') throw new Error('Only sha256 is available in the browser build.');
      return pbkdf2Sha256(password, salt, rounds, keylen);
    },
    timingSafeEqual(a, b) {
      if (a.length !== b.length) throw new RangeError('Input buffers must have the same byte length');
      let d = 0; for (let i = 0; i < a.length; i++) d |= a[i] ^ b[i]; return d === 0;
    },
    createHash(algo) {
      if (algo !== 'sha256') throw new Error('Only sha256 is available in the browser build.');
      const parts = [];
      return { update(v) { parts.push(bytes(v)); return this; }, digest(e) { const h = sha256(Buffer.concat(parts)); return e ? h.toString(e) : h; } };
    },
  };

  // ── zlib: valid deflate streams made of uncompressed ("stored") blocks
  function deflateRaw(data) {
    data = bytes(data);
    const n = data.length, blocks = Math.max(1, Math.ceil(n / 65535));
    const out = new Buffer(n + blocks * 5);
    let o = 0;
    for (let i = 0; i < blocks; i++) {
      const start = i * 65535, len = Math.min(65535, n - start);
      out[o++] = i === blocks - 1 ? 1 : 0;
      out[o++] = len & 255; out[o++] = len >>> 8; out[o++] = ~len & 255; out[o++] = (~len >>> 8) & 255;
      out.set(data.subarray(start, start + len), o); o += len;
    }
    return out;
  }
  function adler32(d) {
    let a = 1, b = 0;
    for (let i = 0; i < d.length; i++) { a += d[i]; if (a >= 65521) a -= 65521; b += a; if (b >= 65521) b -= 65521; }
    return ((b << 16) | a) >>> 0;
  }
  const zlib = {
    deflateRawSync: (d) => deflateRaw(d),
    deflateSync(d) {
      d = bytes(d);
      const raw = deflateRaw(d), out = new Buffer(raw.length + 6);
      out[0] = 0x78; out[1] = 0x01; out.set(raw, 2); out.writeUInt32BE(adler32(d), raw.length + 2);
      return out;
    },
  };

  // ── path (POSIX)
  const path = {
    sep: '/',
    normalize(p) {
      const abs = p.startsWith('/'), out = [];
      for (const s of p.split('/')) {
        if (!s || s === '.') continue;
        if (s === '..') { if (out.length && out[out.length - 1] !== '..') out.pop(); else if (!abs) out.push('..'); } else out.push(s);
      }
      return (abs ? '/' : '') + out.join('/') || (abs ? '/' : '.');
    },
    join: (...parts) => path.normalize(parts.filter((x) => x !== '').join('/')),
    resolve: (...parts) => path.normalize(parts.reduce((acc, p) => (p.startsWith('/') ? p : acc + '/' + p), '/')),
    basename: (p) => p.replace(/\/+$/, '').split('/').pop(),
    dirname: (p) => { const s = p.replace(/\/+$/, ''); const i = s.lastIndexOf('/'); return i > 0 ? s.slice(0, i) : i === 0 ? '/' : '.'; },
    extname: (p) => { const b = path.basename(p); const i = b.lastIndexOf('.'); return i > 0 ? b.slice(i) : ''; },
  };

  return { Buffer, crypto, zlib, path, sha256 };
})();
if (typeof module !== 'undefined' && module.exports) module.exports = NodeShims;
