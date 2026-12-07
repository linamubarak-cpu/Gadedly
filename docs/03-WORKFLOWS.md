# 3 · System Workflows

All flows below describe the **website** unless marked *(app)*. The app follows the same business process on Firestore. Differences are noted.

## 3.1 Customer journey (end to end)

```mermaid
flowchart LR
  A([Open site]) --> B{First visit?}
  B -- yes --> SP[Splash · Get Started] --> H
  B -- no --> H[Home]
  H --> ST[Fabric Stores<br/>filters] --> SC[Store catalogue<br/>chips · furniture · info · reviews]
  H --> SR[Search]
  H --> AS[Renovation Assistant]
  SC --> FD[Fabric details]
  SR --> FD
  AS --> FD
  FD --> PC[Furniture configurator]
  FD -- Add to cart --> L{Signed in?}
  PC -- Add to cart --> L
  L -- no --> LG[Login / Register] --> FD
  L -- yes --> CT[Order Summary & Payment]
  CT -- Pay Now / Place Order --> TY[Thank you<br/>one order per store]
  TY --> TR[Track Your Order<br/>timeline · messages]
  TR -- Delivered --> RV[Rate store + craftsman]
  H --> CR[Craftsmen] -- Request Quote --> BK[Booking modal]
  H --> DS[Designers] -- Book Consultation --> BK
  BK --> BD[My Bookings → booking detail<br/>recommendations · messages · review]
  FD & SC -. Share .-> QR[Share & QR code]
```

## 3.2 Checkout sequence

```mermaid
sequenceDiagram
  autonumber
  actor C as Customer (browser)
  participant SPA as SPA (account.js)
  participant API as server.js
  participant DB as db.json
  C->>SPA: Add 2 m of fabric
  SPA->>API: PUT /api/cart {items}
  API->>API: priceItem() each line (active? stock? 0.5–200 m)
  API->>DB: carts[userId] = items
  API-->>SPA: {cart}
  C->>SPA: Pay Now (address, phone, card/COD)
  SPA->>SPA: Form.validate (16-digit card, MM/YY not expired, CVC)
  SPA->>API: POST /api/orders {address, phone, method, card}
  API->>API: re-price server cart, check total stock per fabric
  loop each store in cart
    API->>DB: create order GD-n (status 0, delivery 50/350, commission 8%)
    API->>DB: decrement fabric stock
    API->>DB: notify store owners + customer
  end
  API->>DB: clear cart · save()
  API-->>SPA: {orders:[…]}
  SPA-->>C: Thank-you page → Track your order
```

*(app)* `DbService.placeOrder` does the same inside a **Firestore transaction**: it reads each product, checks stock, writes one order with `storeIds[]`, adds an 8% `platformFee` to the total, decrements stock and deletes the cart documents. It then sends notifications to `user:<uid>` and each `store:<id>`.

## 3.3 Order lifecycle (state machine)

```mermaid
stateDiagram-v2
  direction LR
  [*] --> S0: customer places order
  S0: 0 · Order placed
  S1: 1 · Order confirmed
  S2: 2 · Fabric picked up
  S3: 3 · Craftsman started work
  S4: 4 · In progress
  S5: 5 · Ready for delivery
  S6: 6 · Delivered
  X: Cancelled
  S0 --> S1: store confirms (advance)
  S1 --> S2: store hands over fabric (requires assigned craftsman)
  S2 --> S3: craftsman
  S3 --> S4: craftsman
  S4 --> S5: craftsman
  S5 --> S6: craftsman
  S0 --> X: customer cancels / store declines
  S1 --> X: customer cancels / store cancels
  S2 --> X: admin only
  S3 --> X: admin only
  S4 --> X: admin only
  S5 --> X: admin only
  S6 --> [*]: customer reviews (once)
```

**Assign craftsman** (`action: 'assign'`) is allowed for the store or admin while the status is ≤ 1, and can be changed until hand-over. Admin may perform any transition.

| Action | Allowed for | Server checks (error message) | Notifications |
|---|---|---|---|
| `advance` 0→1, 1→2 | owner of the order's store, admin | "The store moves this step." · "Assign a craftsman before handing over the fabric." | customer; at 2 → assigned craftsman |
| `advance` 2→6 | assigned craftsman, admin | "The assigned craftsman moves this step." · "This order is already delivered." | customer; at 6 → store owners |
| `assign` | owner, admin; status ≤ 1 | "The craftsman already has the fabric." | craftsman, customer |
| `cancel` | customer (≤ 1), owner (≤ 1), admin (< 6) | "Orders can only be cancelled before work starts…" · craftsmen can never cancel | the other side(s). Fabric stock is restored |

Every transition appends `{status, at, by}` to `order.history`. The tracking timeline shows a date for each step reached, "In progress" for the current step and an estimated delivery date (order date + 7 days).

## 3.4 Booking lifecycle

```mermaid
stateDiagram-v2
  direction LR
  [*] --> Requested: customer books (day · slot · note)
  Requested --> Accepted: provider accepts (craftsman may set quote)
  Requested --> Declined: provider declines
  Requested --> Cancelled: customer or provider cancels
  Accepted --> Completed: provider completes
  Accepted --> Cancelled: customer or provider cancels
  Accepted --> Accepted: designer sends recommendations
  Completed --> Completed: designer updates recommendations
  Completed --> [*]: customer reviews (once)
  Declined --> [*]
  Cancelled --> [*]
```

## 3.5 Multi-role order collaboration

```mermaid
sequenceDiagram
  autonumber
  actor Cu as Customer
  actor Ow as Store owner
  actor Cr as Craftsman
  participant S as Server
  Cu->>S: POST /api/orders
  S-->>Ow: 🔔 New order GD-n
  Ow->>S: PATCH advance (confirm)
  S-->>Cu: 🔔 Order confirmed
  Ow->>S: PATCH assign {personId}
  S-->>Cr: 🔔 New job assigned
  S-->>Cu: 🔔 Craftsman assigned
  Ow->>S: PATCH advance (hand over)
  S-->>Cr: 🔔 Fabric ready
  loop steps 3 → 6
    Cr->>S: PATCH advance
    S-->>Cu: 🔔 status update
  end
  S-->>Ow: 🔔 Delivered
  Cu->>S: POST review
  S-->>Ow: 🔔 New review
  S-->>Cr: 🔔 New review
  Cu-)S: POST messages (any time)
  S--)Ow: 🔔 message → store (→ craftsman instead once status ≥ 2)
```

## 3.6 Business processes per role

**Store owner** (`#/biz`)
1. The dashboard shows KPIs and a banner when new orders wait for confirmation.
2. Orders → open an order → **Confirm** or **Decline**.
3. Choose a craftsman (own team listed first) → **Assign**.
4. **Hand over fabric** (enabled only after a craftsman is assigned).
5. Products: add, edit or remove fabrics. Pick a library photo or upload one; upload is web only.
6. My Store: edit the public details. Settings: account, password, Excel export, store QR code.

**Craftsman**
1. My Services: quote requests → accept (optionally with a quote price) or decline → complete after the visit.
2. Orders: jobs assigned by stores → move each from step 2 to Delivered.
3. Portfolio: title, motto, skills, price range and turnaround (shown on the public Craftsmen page).

**Interior designer**
1. Consultations → accept or decline → write advice and pick up to 8 fabrics → **Send** → complete.
2. Portfolio: title, bio, styles, session price.

**Admin** (website)
1. Overview → spot activity.
2. Users: change role and link (for example, turn a customer into the owner of Texmar).
3. Stores/Craftsmen/Designers: verify toggles, edit.
4. Orders/Bookings: open any item and act on it.
5. Fabrics: CRUD for any store.
6. Reviews: delete.
7. Data & Excel: export, reset, view the public URL, generate QR codes.

## 3.7 Data flow

```mermaid
flowchart LR
  subgraph Client
    LS[(localStorage<br/>gadedly.token · gadedly.seen)]
    ST[Store state<br/>data · user · cart · favorites · unread]
  end
  subgraph Server
    MEM[(In-memory db object)]
    FILE[(data/db.json)]
    UP[(data/uploads/*)]
  end
  BOOT[GET /api/bootstrap] --> ST
  ME[GET /api/me] --> ST
  LS -- Bearer token --> ME
  ST -- mutations: PUT/POST/PATCH/DELETE --> MEM
  MEM -- "DB.save() atomic rename" --> FILE
  IMG[imageData data-URL] --> UP
  MEM -- "GET /api/export.xlsx" --> XLSX[[Excel]]
  POLL[every 30 s: GET /api/me → unread] --> ST
```

- **Boot** (`main.js`): splash → `Store.boot()` (`/api/bootstrap`, plus `/api/me` when a token is stored) → render chrome → route.
- **Catalogue changes** made by business users call `Store.reloadCatalog()`, which re-fetches `/api/bootstrap`, so changes appear immediately.
- *(app)* All reads are live Firestore `snapshots()` streams. There is no polling: changes made by one role appear on the other devices in real time.

## 3.8 Share & QR code flow

```mermaid
sequenceDiagram
  autonumber
  actor U as User
  participant SPA as Share & QR modal (account.js openQR)
  participant API as server.js
  U->>SPA: click Share / QR (store page, fabric page, footer, Settings, Admin › Data)
  SPA->>API: GET /api/app-url
  API-->>SPA: {url: PUBLIC_URL or request origin, configured}
  SPA->>API: GET /api/qr?path=/#/store/raytex&format=svg
  API->>API: appLink(): validate path → base + path → encodeQR(level M) → SVG
  API-->>SPA: image/svg+xml (X-QR-Link header)
  U->>SPA: Download PNG / SVG · Copy link · Share
  SPA->>API: GET /api/qr?…&format=png&download=1
  API-->>U: gadedly-qr-store-raytex.png (attachment)
```

Full details: [06 · QR codes](06-QR-CODES.md).
