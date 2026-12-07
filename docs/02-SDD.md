# 2 · Software Design Document (SDD)

## 2.1 System context

```mermaid
flowchart LR
  subgraph Users
    C[Customer]:::u
    S[Store owner]:::u
    K[Craftsman]:::u
    D[Designer]:::u
    A[Admin]:::u
  end
  subgraph Web["Website (web/)"]
    SPA["Browser SPA<br/>vanilla JS · HTML · CSS"]
    API["Node.js HTTP server<br/>REST API + static files"]
    DB[("data/db.json<br/>+ data/uploads/")]
    SPA -- "fetch /api/* (JSON, Bearer token)" --> API
    API --> DB
  end
  subgraph Mobile["Mobile app (mobile/)"]
    APP["Flutter app<br/>Android · iOS · Web"]
  end
  subgraph Firebase["Firebase project gadedly-2db3c"]
    AUTH[Authentication<br/>email/password]
    FS[(Cloud Firestore)]
  end
  C & S & K & D & A --> SPA
  C & S & K & D --> APP
  APP --> AUTH
  APP --> FS
  API -. "export" .-> X[[Excel .xlsx]]
  API -. "PNG / SVG" .-> Q[[QR codes]]
  classDef u fill:#E6EFEA,stroke:#1E4A3B,color:#1C2420
```

The website and the app are **two separate systems** with separate data stores. Nothing synchronises them.

## 2.2 Technology stack

### Website
| Layer | Technology | Notes |
|---|---|---|
| Runtime | **Node.js ≥ 18** (tested on 22) | Built-in modules only: `http`, `fs`, `path`, `crypto`, `zlib` |
| Server | Custom router on `http.createServer` | `route(method, '/api/x/:id', handler)` → regex match |
| Data | JSON document file `data/db.json` | Loaded into memory at start; `DB.save()` rewrites atomically |
| Excel export | `lib/xlsx.js` | Hand-written OOXML zip (deflate + CRC-32) |
| QR codes | `lib/qr.js` | Hand-written QR encoder (byte mode, ECC M, v1–40) + PNG/SVG writers |
| Frontend | **Vanilla JavaScript** SPA, **HTML5**, **CSS3**, inline **SVG** | No framework or bundler; 8 classic `<script>` files sharing global scope |
| Routing | Hash router (`#/store/raytex`) | `Router.on(pattern, handler, { auth, roles, dash })` |
| Browser APIs | `fetch`, View Transitions, IntersectionObserver, Clipboard, Web Share, `localStorage` (token + splash flag) | Each guarded or optional |
| Fonts | Google Fonts: Fraunces (serif), Manrope (sans) | Loaded from CDN; falls back to system fonts offline |
| Tests | `node:test` unit tests; API smoke script; Playwright E2E | `web/tests/` |
| Hosting | Any Node host. `render.yaml` blueprint for Render | See [Technical Guide § 4.7](04-TECHNICAL-GUIDE.md#47-deployment) |

### Mobile app
| Layer | Technology |
|---|---|
| Language / UI | **Dart ≥ 3.3**, **Flutter ≥ 3.24**, Material Design |
| State | `provider` (`SessionProvider`, `CatalogProvider`) |
| Backend | `firebase_core`, `firebase_auth`, `cloud_firestore` |
| Fonts | `google_fonts` |
| Tests | `flutter_test` (`test/models_test.dart`), `flutter_lints` |
| Config | `pubspec.yaml`, `lib/firebase_options.dart`, `firebase_config/google-services.json`, `GoogleService-Info.plist`, `firestore.rules` |

## 2.3 Website architecture

```mermaid
flowchart TB
  subgraph Browser
    direction TB
    IDX[index.html] --> CORE[core.js<br/>API client · Store state · Router · UI helpers · Form/validation · icons]
    CORE --> UIJS[ui.js<br/>chrome · cards · furniture SVG · charts · search]
    UIJS --> PAGES[pages.js<br/>public pages]
    UIJS --> ACC[account.js<br/>auth · assistant · checkout · tracking · profile · notifications · global Actions · Share & QR]
    UIJS --> BIZ[biz.js<br/>store · craftsman · designer dashboards · shared order/booking screens]
    BIZ --> ADM[admin.js<br/>admin console]
    PAGES & ACC & BIZ & ADM --> MAIN[main.js<br/>boot · splash · hashchange · 30 s unread poll]
  end
  subgraph Server["server.js"]
    direction TB
    R[Router + ctx<br/>params · query · user · body] --> H[Route handlers]
    H --> AUTHZ[authUser · requireUser · canSeeOrder/Booking]
    H --> PRICE[priceItem · recalcRating]
    H --> NOTIF[notify* helpers]
    H --> LIBS[lib/qr.js · lib/xlsx.js]
    H --> DBL[lib/db.js<br/>load · save · reset · seed · hash]
    STATIC[serveStatic<br/>public/ · uploads/ · SPA fallback]
  end
  Browser -- "/api/*" --> R
  Browser -- "other paths" --> STATIC
  DBL --> FILE[(data/db.json)]
```

### 2.3.1 Request pipeline (`server.js`)
1. A path that does not start with `/api/` goes to `serveStatic`. Files come from `public/` or `data/uploads/`. Unknown extension-less paths fall back to `index.html`. HTML/CSS/JS are sent with `Cache-Control: no-cache`, everything else with `max-age=3600`.
2. Otherwise the first matching `{method, regex}` route is chosen; no match returns 404 JSON.
3. A `?token=` query parameter is copied into `Authorization: Bearer` so that file downloads work (Excel export).
4. `ctx = { req, params, query, user: authUser(req), body() }`.
5. The handler returns either a JSON-serialisable object (sent as `200 application/json`, `no-store`) or `{ __raw: Buffer, headers }` for files.
6. A thrown `HttpError(status, message)` becomes `{ "error": message }` with that status. Any other error returns 500 and is logged.

### 2.3.2 Frontend conventions
- `API.get/post/put/patch/del` wrap `fetch`, add the bearer token and throw `Error(message)` with `.status`.
- `Store` holds `data` (from `/api/bootstrap`), `user`, `cart`, `favorites` and `unread`, with lookups such as `Store.fabric(id)` and `Store.store(id)`.
- Pages render into `#main` with template strings. All interpolated text goes through `esc()`.
- **Global actions:** any element with `data-act="name"` triggers `Actions[name](el)` through one delegated click listener in `account.js`. Examples: `fav`, `quick-add`, `book`, `review`, `qr`, `fabric-form`, `logout`.
- Forms use `Form.validate(form, rules)` with validators `V.req/min/email/phone/num`, `Form.setError` and `Form.submit(btn, fn)` (loading state).
- Dashboards render through `bizShell(active, title, sub, content, actions)`. Route option `{ dash: true }` hides the footer and tab bar.

## 2.4 Website database design

`data/db.json` is one JSON document (schema `version: 2`). It is created from `data/seed.json` plus generated demo history the first time the server starts, or after a reset.

```mermaid
erDiagram
  STORE ||--o{ FABRIC : sells
  STORE ||--o{ FURNITURE : makes
  STORE ||--o{ PERSON : employs
  FURNITURE }o--|| FABRIC : "default fabric"
  USER }o--o| STORE : "owner storeId"
  USER }o--o| PERSON : "craftsman personId"
  USER }o--o| DESIGNER : "designer designerId"
  USER ||--o{ ORDER : places
  STORE ||--o{ ORDER : receives
  PERSON |o--o{ ORDER : "assigned craftsmanId"
  ORDER ||--|{ ORDER_ITEM : contains
  ORDER_ITEM }o--|| FABRIC : fabricId
  ORDER_ITEM }o--o| FURNITURE : pieceId
  ORDER ||--o{ MESSAGE : messages
  ORDER ||--|{ HISTORY : history
  USER ||--o{ BOOKING : requests
  BOOKING }o--|| PERSON : "provider (kind=craftsman)"
  BOOKING }o--|| DESIGNER : "provider (kind=designer)"
  BOOKING }o--o{ FABRIC : recommendations
  BOOKING ||--o{ MESSAGE : messages
  USER ||--o{ REVIEW : writes
  REVIEW }o--|| STORE : "targetType=store"
  REVIEW }o--|| PERSON : "targetType=craftsman"
  REVIEW }o--|| DESIGNER : "targetType=designer"
  USER ||--o{ NOTIFICATION : receives
  USER ||--o| CART : has
  USER ||--o| FAVORITES : has
  USER ||--o{ SESSION : "bearer tokens"

  STORE { string id PK "raytex" string name string tagline string area string address string phone string hours number since number rating number reviews number views bool verified bool freeDelivery string offer string logo }
  FABRIC { string id PK "f01" string store FK string name number price "EGP per m" string type string palette string description string category string color string composition number width number rubs number stock "m" string image bool active number rating }
  FURNITURE { string id PK string store FK string name string shape string fabric FK number meters number labor number days }
  PERSON { string id PK "p1" string store FK string name string role number rating number jobs array skills number priceFrom number priceTo string duration string photo }
  DESIGNER { string id PK "d1" string name string title array styles number price number rating number reviews string bio string color }
  USER { string id PK "u_…" string name string email UK string role "customer|owner|craftsman|designer|admin" string salt string hash string phone string location array addresses string storeId FK string personId FK string designerId FK }
  ORDER { string id PK "GD-1032" string userId FK string storeId FK string kind "fabric|piece" number subtotal number delivery number total number commission mixed status "0-6 or cancelled" string craftsmanId FK string address string phone object payment bool reviewed }
  ORDER_ITEM { string kind "fabric|piece" string fabricId FK string pieceId FK number meters number qty number unitPrice number labor number total }
  BOOKING { string id PK "b_…" string kind "craftsman|designer" string providerId FK string customerId FK string date string slot string note number price string status string response }
  REVIEW { string id PK string targetType string targetId FK string userId FK number rating string text string orderId FK string bookingId FK }
  NOTIFICATION { string id PK string userId FK string title string body string link "#/order/GD-1032" bool read }
  MESSAGE { string from "customer|provider" string name string role string text }
  HISTORY { mixed status string at string by string note }
  SESSION { string token PK string userId FK string exp }
```

### 2.4.1 Top-level keys of `db.json`

| Key | Type | Content |
|---|---|---|
| `version` | number | Schema version (2). Older files are backed up and re-seeded |
| `settings` | object | `deliveryFee` 50, `pieceDeliveryFee` 350, `platformFee` 0.08 (+ seed settings) |
| `stores`, `people`, `designers`, `fabrics`, `furniture`, `testimonials` | arrays | Catalogue. Fabrics carry `active` (soft delete sets `active:false`, `removedAt`) |
| `users` | array | Accounts (password stored as `salt` + `hash`, never returned by the API) |
| `sessions` | object | `token → { userId, exp }` |
| `favorites` | object | `userId → [fabricId…]` |
| `carts` | object | `userId → [{kind:'fabric', fabricId, meters} \| {kind:'piece', pieceId, fabricId, qty}]` |
| `orders` | array | Newest first. `history[]` = `{status, at, by?, note?}`. `messages[]` |
| `bookings` | array | Status `Requested · Accepted · Declined · Completed · Cancelled` |
| `reviews` | array | `targetType` `store\|craftsman\|designer`, `verified:true` |
| `notifications` | array | Newest first, capped at 2,000 entries overall |
| `orderSeq` | number | Last order number used |
| `samples` | array | Unused (left over from an earlier version) |

### 2.4.2 Seed data (`web/data/seed.json`)
5 stores · 5 craftsmen (`p1`–`p5`, one per store) · 3 designers · 25 fabrics (`f01`–`f25`, 5 per store) · 15 furniture pieces (3 per store) · 3 testimonials · settings. The seeder (`lib/db.js → seedDatabase()`) adds:

- **Demo users** for every role.
- **Delivered orders** spread over the last 30 days, generated with a fixed-seed random generator, so every reset gives the same history.
- **Live orders** at different statuses, plus one cancelled order.
- **Five bookings.**
- **Store view counters.**
- **A welcome notification.**

## 2.5 Mobile app design

```mermaid
flowchart TB
  MAIN[main.dart<br/>Firebase.initializeApp] --> PROV[MultiProvider]
  PROV --> SP[SessionProvider<br/>auth state · profile · cart · totals]
  PROV --> CP[CatalogProvider<br/>products · stores · people · designers streams]
  SP & CP --> GATE{AuthGate}
  GATE -- signed out --> AUTH[auth_screens.dart<br/>splash · login · register · demo]
  GATE -- customer --> SHELL[shell.dart<br/>Home · Stores · Assistant · Orders · Profile]
  GATE -- store --> STORE[business/store_app.dart]
  GATE -- craftsman --> CRAFT[business/craftsman_app.dart]
  GATE -- designer --> DES[business/designer_app.dart]
  SP & CP --> SVC[services/firebase_services.dart<br/>AuthService · DbService]
  SVC --> FA[(Firebase Auth)]
  SVC --> FS[(Firestore)]
```

**Firestore collections** (from `DbService`):

| Path | Fields (main) | Written by |
|---|---|---|
| `products/{id}` | name, price, category, isFabric, stock, image (asset path or https URL), storeId… | Seeder; store dashboard |
| `stores/{id}`, `people/{id}`, `designers/{id}` | public profiles; `stores.views` | Seeder; business dashboards |
| `meta/catalog` | `version` (2) | Seeder |
| `orders/{id}` | customerId, customerName, storeIds[], items[], subtotal, delivery, platformFee, total, status (0–6, −1 = cancelled), history[], craftsmanId, messages[], address, phone, payment, reviewed | Customer (create); store/craftsman (update) |
| `bookings/{id}` | customerId, providerId, kind, date, slot, note, status, response, recommendations[], messages[] | Customer; provider |
| `notifications/{id}` | `to` = `user:<uid>` \| `store:<id>` \| `craftsman:<id>` \| `designer:<id>`, title, body, type, ref, read | Any signed-in user |
| `reviews/{id}` | userId, storeId, orderId, rating, text | Customer |
| `users/{uid}` (+ `cart/{productId}`) | name, email, role, linkedId, favorites[], following[], addresses[], defaultPayment | The user only |

The seeder (`DbService.seedIfNeeded`) uploads `assets/data/seed.json` the first time a signed-in user opens the app, and again whenever `meta/catalog.version` is below 2. Images ship as app assets, so Firebase Storage is not used.

## 2.6 Website REST API

All bodies are JSON. Authenticated endpoints need `Authorization: Bearer <token>`. Errors return `{ "error": "message" }` with status 400/401/403/404/409/413/500.

### Public
| Method & path | Purpose | Response |
|---|---|---|
| GET `/api/health` | Liveness | `{ ok: true }` |
| GET `/api/bootstrap` | Whole public catalogue | `{ stores, people, designers, fabrics (active), furniture, testimonials, settings, steps }` |
| POST `/api/stores/:id/view` | Count a store-page view | `{ ok }` |
| GET `/api/reviews?type=&id=` | Up to 50 reviews | `{ reviews }` |
| GET `/api/app-url` | Public base URL used for links/QR | `{ url, configured }` (`configured` = `PUBLIC_URL`/`RENDER_EXTERNAL_URL` set) |
| GET `/api/qr?path=&format=png\|svg&scale=4-24&download=1` | QR image for a page of this site | `image/png` or `image/svg+xml`; headers `X-QR-Link`, `Content-Disposition` |

### Auth & profile
| Method & path | Body | Notes |
|---|---|---|
| POST `/api/auth/register` | `{ name, email, password }` | 409 if the email exists. Returns `{ token, user }` |
| POST `/api/auth/login` | `{ email, password }` | `{ token, user }` |
| POST `/api/auth/logout` | — | Deletes the session |
| GET `/api/me` | — | `{ user, favorites, cart, unread }` |
| PUT `/api/me` | `{ name, phone, location }` | |
| POST `/api/me/password` | `{ current, next }` | |
| POST `/api/me/addresses` / DELETE `/api/me/addresses/:i` | `{ address }` | Max 8 saved |
| POST `/api/favorites/:fabricId` | — | Toggles. `{ saved, favorites }` |
| PUT `/api/cart` | `{ items: [...] }` (≤ 50) | Every line is validated and priced |

### Orders (customer, owner, craftsman, admin)
| Method & path | Who | Body / behaviour |
|---|---|---|
| POST `/api/orders` | customer, admin | `{ address, phone, notes?, method: 'card'\|'cod', card?, saveAddress? }`. Uses the server-side cart. Returns `{ orders: [...] }` (one per store) |
| GET `/api/orders` | any signed-in | Only orders the user may see (`canSeeOrder`) |
| GET `/api/orders/:id` | same | `{ order, reviews }` |
| PATCH `/api/orders/:id` | see state machine | `{ action: 'assign', personId }` · `{ action: 'advance' }` · `{ action: 'cancel', note? }` |
| POST `/api/orders/:id/messages` | participants | `{ text }` (≤ 600) |
| POST `/api/orders/:id/review` | the customer | `{ rating 1-5, text 4-600 }`. Only after Delivered, once |

### Bookings
| Method & path | Who | Body / behaviour |
|---|---|---|
| POST `/api/bookings` | customer | `{ kind: 'craftsman'\|'designer', providerId, date, slot, note? }` |
| GET `/api/bookings` / GET `/api/bookings/:id` | participants, admin | |
| PATCH `/api/bookings/:id` | provider/admin; customer for `cancel` | `{ action: 'accept', price? }` · `decline` · `complete` · `cancel` · `{ action: 'recommend', response, recommendations: [fabricId] }` |
| POST `/api/bookings/:id/messages` | participants | `{ text }` |
| POST `/api/bookings/:id/review` | the customer | After Completed, once |

### Notifications
| Method & path | Notes |
|---|---|
| GET `/api/notifications` | Latest 80 for the user |
| POST `/api/notifications/read` | `{ id }` marks one; empty body marks all |

### Catalogue management
| Method & path | Who | Notes |
|---|---|---|
| POST `/api/fabrics` | owner (own store), admin (`store` required) | name, price, type, palette, description (≥ 15), category, color, composition, use, stock, and `image` (library path) **or** `imageData` (data URL) |
| PUT `/api/fabrics/:id` | owner (own), admin | Same fields |
| DELETE `/api/fabrics/:id` | owner (own), admin | Soft delete. 409 if it is a furniture piece's default fabric. Removed from all carts |
| PUT `/api/stores/:id` | owner (own), admin | tagline, subtitle, about, phone, hours, address, offer, freeDelivery, `verified` (admin) |
| PUT `/api/people/:id` | craftsman (own), admin | quote, role, skills (CSV), priceFrom, priceTo, duration |
| PUT `/api/designers/:id` | designer (own), admin | bio, title, styles (CSV), price |

### Admin
| Method & path | Notes |
|---|---|
| GET `/api/admin/users` · PATCH `/api/admin/users/:id` `{ role, link }` · DELETE `/api/admin/users/:id` | Cannot change or delete self. `link` = storeId / personId / designerId |
| PATCH `/api/admin/verify` `{ type: store\|craftsman\|designer, id, verified }` | |
| GET `/api/admin/reviews` · DELETE `/api/admin/reviews/:id` | Deleting recalculates the rating |
| GET `/api/admin/stats` | gmv, commission, orders, active, cancelled, users, customers, bookings, fabrics, reviews, byStore[] |
| POST `/api/admin/reset` | Re-seeds the database (all sessions are lost) |
| GET `/api/export.xlsx?token=` | Owner: Stores/Fabrics/Orders for their store. Admin: plus Craftsmen, Designers, Bookings, Reviews, Users |

## 2.7 Integrations

| Integration | Used by | How |
|---|---|---|
| Firebase Authentication (email/password) | App | `firebase_auth`. Demo accounts are created on first tap |
| Cloud Firestore | App | `cloud_firestore` streams and transactions. Rules in `mobile/firestore.rules` |
| Google Fonts CDN | Web, App | `<link>` in `index.html`; `google_fonts` package |
| Render (hosting) | Web | `render.yaml`. `RENDER_EXTERNAL_URL` is read automatically for QR links |
| Payment gateway | — | **None.** Payments are simulated |

## 2.8 Key technical decisions

| Decision | Reason | Trade-off |
|---|---|---|
| Zero-dependency Node server | The brief asked for a simple local database with an Excel export and no "weird" setup. Nothing to install, nothing to break | Hand-written router, Excel and QR modules to maintain. No ORM or migrations |
| JSON file database | Readable, portable, exportable; fits demo scale | Whole-file rewrite on each save; one process only; lost on ephemeral hosts |
| Server is the source of truth for prices, stock, permissions | Prevents tampering from the browser | — |
| One order per store (web) | Each store confirms and ships its own items | The app models this differently (one order, `storeIds[]`) |
| Hash routing | Works with any static fallback and no server routes | URLs contain `#/` |
| No Firebase Storage (app) | Owner requirement (cost) | Product photos are bundled assets or external URLs |
| Rule-based assistant | Predictable, free, offline | Not conversational AI. It is labelled as such |
| Server-generated QR codes | Links built from the server's configured public URL, never a hard-coded address. Same PNG/SVG for every client. No browser library needed | One extra endpoint |
