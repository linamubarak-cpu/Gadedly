# Gadedly — website (Node.js)

The Gadedly marketplace website, served by a small Node.js server. **No npm install needed**: it uses only Node's built-in modules.

## Run it
```bash
cd web
node server.js        # or: npm start
```
Open **http://localhost:3000**. The first start creates `data/db.json` from `data/seed.json`, with demo orders, bookings and reviews already in place so every dashboard has data.

## Demo accounts (one-click buttons on the Sign-in page)
| Interface | Email | Password |
|---|---|---|
| Customer | customer@gadedly.com | demo1234 |
| Fabric store owner | raytex@gadedly.com (also texmar, shatta, elgabry, elkhawaga @gadedly.com) | store1234 |
| Craftsman | karim@gadedly.com (also hassan, sherif, omar, mahmoud) | craft1234 |
| Interior designer | designer@gadedly.com (also sara, omar.tarek) | design1234 |
| Administrator | admin@gadedly.com | admin1234 |

Business accounts are sent straight to their own dashboard at `#/biz` after signing in.

## Screens
**Customer side:** splash (first visit) → home → fabric stores (with filters) → store catalogue (category chips, furniture, store info, reviews) → fabric details (colours, stock, meters, Add to Cart, Description / Reviews / Store Info tabs) → Renovation Assistant → recommended craftsmen (request a quote) → interior designers (book a consultation) → order summary & payment (credit card or cash on delivery) → track your order (timeline, delivery card, messages, cancel, review) → profile (orders, bookings, saved fabrics, addresses, notifications, security).

**Fabric store owner:** dashboard (Total Products, Total Views, Total Orders, 30-day revenue, sales chart for 7/30/90 days, top fabrics) · My Store · Products (add, edit, remove, photo upload) · Orders (confirm or decline → assign craftsman → hand over fabric, chat with customer) · Analytics · Reviews · Settings (Excel export).

**Craftsman:** dashboard (Total Orders, Rating, Happy Clients, Recent Orders, earnings and upcoming visits) · My Services (accept or decline quote requests, set the quote, mark completed) · Orders (move assigned jobs through to delivery) · Portfolio and pricing · Reviews · Settings.

**Interior designer:** dashboard (consultations, rating, clients, income chart) · Consultations (accept, decline, complete, send written advice and recommended fabrics) · Portfolio · Reviews · Settings.

**Admin:** overview (sales, commission, orders, users, revenue by store) · Users (change role, link to a store or profile, delete) · Stores (verify, edit) · Craftsmen and Designers (verify, edit) · all Orders and Bookings (any action) · all Fabrics · Reviews moderation · Data & Excel (export, reset).

**Notifications** are shared by every role: new order requests, reviews, order updates, client messages.

## Share links & QR codes
Store pages, fabric pages, the footer, every business **Settings** page and **Admin → Data & Excel** open a *Share & QR code* window: pick a page, then download PNG/SVG, copy the link or share it.
QR codes always use the site's public address. Set it in production:
```bash
PUBLIC_URL=https://your-domain.com node server.js
```
(On Render, `RENDER_EXTERNAL_URL` is used automatically.) Details: `../docs/06-QR-CODES.md`.

## Environment variables
| Variable | Default | Purpose |
|---|---|---|
| `PORT` | 3000 | HTTP port |
| `PUBLIC_URL` | — | Public address used in share links and QR codes |
| `GADEDLY_DATA_DIR` | `data/` | Where `db.json` and uploads live |

## Tests
`npm test` (unit, Node 22+) · `npm run test:api` · `npm run test:e2e` · `npm run test:e2e-qr` — the last three need the server running on a fresh database (see `../docs/04-TECHNICAL-GUIDE.md` § 4.5).

## Order flow
Order placed → **store** confirms → store assigns a craftsman and hands over the fabric → **craftsman** moves it through Started work, In progress, Ready for delivery, Delivered → customer reviews the store and craftsman. Customers can cancel until the fabric is handed over.

## Data
- Everything is stored in one local file: `data/db.json`. Uploaded photos go to `data/uploads/`.
- **Excel:** Admin → Data & Excel (whole database), or Store owner → Settings (own store).
- Reset to the demo data: `npm run reset`, or Admin → Data & Excel → Reset.
- Passwords are hashed (PBKDF2), sessions use tokens, and prices, stock and permissions are re-checked on the server.
- Card payments are simulated: card details are only format-checked, never stored or charged.

## Files
```
server.js          HTTP server + REST API
lib/db.js          JSON database (atomic writes, demo seeding)
lib/xlsx.js        dependency-free Excel writer
lib/qr.js          dependency-free QR code generator (PNG + SVG)
public/js/core.js     API client, state, router, forms
public/js/ui.js       cards, chrome, furniture renderer, charts
public/js/pages.js    public pages (home, stores, catalogue, fabric, craftsmen, designers)
public/js/account.js  auth, assistant, checkout, tracking, profile, notifications
public/js/biz.js      store owner, craftsman and designer dashboards
public/js/admin.js    admin console
data/seed.json     the catalogue (edit to change stores and fabrics)
tests/             unit, API and browser tests
../docs/           full documentation & handover
```
