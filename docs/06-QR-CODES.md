# 6 · QR Code & Share Links

Users can generate a QR code for the site or for a specific public page. They can scan it, download it as PNG or SVG, copy the link, or share it with the phone's share sheet.

## 6.1 Where to find it

| Entry point | Who | Default page |
|---|---|---|
| Store page → **Share** button (next to *Call store*) | everyone | that store |
| Fabric page → **QR** icon (next to the heart) | everyone | that fabric |
| Footer → *Share Gadedly · QR code* | everyone | the current page if it is public, otherwise home |
| Dashboard → **Settings → Share your page** | store owner / craftsman / designer | own store page / Craftsmen page / Designers page |
| Admin → **Data & Excel → QR code & public link** | admin | home. Also shows which public URL is in use and where it comes from |

The modal has a **Page** selector: this page, home, all stores, each store, craftsmen, designers, assistant. It also has the full **Link** with a **Copy** button, plus **PNG**, **SVG** and **Share** buttons. Share appears only where the browser supports the Web Share API, and shares the PNG image too where file sharing is supported. When the link points to `localhost`, the modal explains that phones cannot open it and that `PUBLIC_URL` must be set.

## 6.2 How the URL is chosen (never hard-coded)

```mermaid
flowchart TD
  A[Request for a link] --> B{PUBLIC_URL set?}
  B -- yes --> U1[use PUBLIC_URL]
  B -- no --> C{RENDER_EXTERNAL_URL set?}
  C -- yes --> U2[use RENDER_EXTERNAL_URL]
  C -- no --> D["use the request's own address<br/>X-Forwarded-Proto/Host or Host<br/>(validated hostname, else localhost:PORT)"]
  U1 & U2 & D --> E["link = base + page path<br/>e.g. https://gadedly.onrender.com/#/store/raytex"]
```

- Configure it with the `PUBLIC_URL` environment variable (see [Technical Guide § 4.3](04-TECHNICAL-GUIDE.md#43-configuration-environment-variables)). An invalid value stops the server at start-up with a clear message.
- Only pages **of this site** can be encoded. `path` must start with `/` or `#`. Values beginning with `//`, absolute URLs, `javascript:`, spaces or `<>"`, and paths over 300 characters are rejected with `400`. This means the endpoint cannot be used to make QR codes that point to other websites.

## 6.3 API

```
GET /api/app-url
→ { "url": "https://gadedly.onrender.com/", "configured": true }

GET /api/qr?path=<page>&format=png|svg&scale=<4-24>&download=1
```

| Parameter | Default | Meaning |
|---|---|---|
| `path` | `/` | Page of the site: `/`, `#/store/raytex`, `/#/fabric/f01`… |
| `format` | `png` | `png` (RGB) or `svg` (vector, best for print) |
| `scale` | `10` | PNG pixels per module (4–24). A typical store link is 29 modules plus a 4-module quiet zone on each side, so 37 × 10 = 370 px |
| `download` | — | `1` sends `Content-Disposition: attachment` |

The response headers include `X-QR-Link` (the encoded URL) and a filename such as `gadedly-qr-store-raytex.png`. No sign-in is required, because only public links of this site can be encoded.

## 6.4 Implementation

| File | Role |
|---|---|
| `web/lib/qr.js` | `encodeQR(text, level='M')` builds a QR code according to ISO/IEC 18004: byte mode (UTF-8), versions 1–40 chosen automatically, Reed–Solomon error correction, all 8 masks scored with the standard penalty rules. `qrToSvg()` and `qrToPng()` produce the images (PNG uses Node's `zlib` and its own CRC-32). Brand colour `#1E4A3B` on white, quiet zone 4 modules. No npm dependencies, matching `lib/xlsx.js` |
| `web/server.js` | `PUBLIC_URL` parsing at start-up, `appBaseUrl(req)`, `appLink(req, path)`, routes `GET /api/app-url` and `GET /api/qr` |
| `web/public/js/account.js` | `openQR(path)` modal, `shareTargets()`, `Actions.qr` (opened by any `data-act="qr" data-path="…"` element) |
| `web/public/js/pages.js`, `biz.js`, `admin.js`, `ui.js` | Entry-point buttons |
| `web/public/styles.css` | `.qr-box`, `.qr-img` |
| `web/public/js/main.js` | Fix included with this feature: a hash change while the first-visit splash is showing now dismisses the splash |

Error-correction level **M** (about 15% recovery) keeps codes small for URLs while tolerating print damage. Dark-green-on-white keeps high contrast for camera scanners.

## 6.5 Verification

- `npm test` checks: size = 4·version + 17, the three finder patterns, timing patterns, the dark module, BCH-valid format bits repeated in both copies, determinism, UTF-8 input, too-long input, PNG signature/dimensions/decompressed size, SVG viewBox/colour/escaping, and the endpoints (`PUBLIC_URL` honoured, attachment headers, SVG content type, rejection of `//evil.com`, `https://evil.com`, `javascript:` and paths with spaces, scale out of range).
- `npm run test:e2e-qr` drives the real UI in Chromium on desktop and mobile. It checks the modal, the link, the PNG and SVG downloads, copy to clipboard, the page selector, the footer fallback, and the owner and admin entry points.
- During development, a set of 400 generated test codes was decoded with OpenCV's ArUco-based QR decoder: all four error-correction levels, inputs from 14 to 420 characters including Arabic text, rendered at 8 and 12 px per module. The PNGs downloaded through the UI (localhost and `PUBLIC_URL`) were decoded the same way. Every code decoded to its exact input. (OpenCV's classic `QRCodeDetector` misses roughly 5–10% of valid codes at a similar rate for every mask, which points to that detector rather than the codes.)
- **Recommended manual check before printing:** scan the downloaded PNG with an iPhone and an Android camera app.
