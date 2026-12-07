# 1 · Software Requirements Specification (SRS)

> Gadedly — *Renew · Reimagine · Relax*. Status of this document: describes the system **as implemented** in this repository (December 2026). Where the website and the mobile app behave differently, both are stated.

## 1.1 Overview

Gadedly is a furniture-renovation marketplace for Egypt. It connects four groups of people:

- **Customers**, who want to reupholster, repair or restyle furniture.
- **Fabric stores**, which sell upholstery fabric by the meter and make or renew furniture pieces.
- **Craftsmen**, who collect the fabric and do the upholstery work.
- **Interior designers**, who give paid consultations.

The catalogue is seeded with five real Cairo fabric houses: Raytex, Texmar Fabrics, Shatta Fabrics & Curtains, El Gabry Fabrics & Curtains and Elkhawaga Fabric & Curtains. Together they have 25 fabrics, 15 furniture pieces, 5 craftsmen and 3 interior designers.

The product has two independent clients:

| Client | Technology | Backend | Roles supported |
|---|---|---|---|
| **Website** (`web/`) | Node.js server + vanilla-JS single-page app | Own REST API + local JSON database | Customer, Store owner, Craftsman, Designer, **Admin** |
| **Mobile app** (`mobile/`) | Flutter (Dart) | Firebase Authentication + Cloud Firestore | Customer, Store, Craftsman, Designer (no admin) |

> **Important:** the two clients do **not** share data. The website stores everything in `web/data/db.json`; the app stores everything in Firestore project `gadedly-2db3c`. They share the brand, design and seed catalogue only (see [Handover § Known issues](05-HANDOVER.md#53-known-issues--limitations)).

## 1.2 Objectives

1. Let a customer find fabric, see it on furniture, buy it by the meter or order a finished piece, and track the order to delivery.
2. Make the people behind each piece visible (store staff, craftsmen, designers) and bookable.
3. Give every business role its own dashboard to run its part of the order: the store confirms and hands over, the craftsman works and delivers, and the designer consults.
4. Give an administrator full control over users, catalogue verification, orders, bookings, reviews and data (website).
5. Keep running costs at zero:
   - The website needs no external services or npm packages, and its data can be exported to Excel.
   - The app runs on Firebase's free Spark plan, with **no Firebase Storage**.

## 1.3 Scope

**In scope (implemented)**

- Catalogue browsing: stores, fabrics, furniture pieces, craftsmen, designers, plus search and filters.
- Fabric-by-the-meter and furniture-piece ordering, with server-side price and stock checks.
- A simulated checkout (card number only format-checked, or cash on delivery).
- A 7-step order lifecycle with role-based transitions, messaging, cancellation and reviews.
- Craftsman quote visits and designer consultations ("bookings"), with designer fabric recommendations.
- In-app notifications for every role.
- Business dashboards: KPIs, charts, product CRUD, store or profile editing.
- An admin console (website): users and roles, verification, moderation, Excel export, data reset.
- A rule-based Renovation Assistant: guided chat that suggests fabrics, a cost estimate and a craftsman. It is **not** an AI model.
- Share links and QR codes for public pages (website).

**Out of scope / not implemented**

- Real payment processing, invoices and refunds.
- Real delivery logistics and maps (the mobile app shows a static illustration).
- Email/SMS/push notifications. Notifications are in-app only.
- Multi-language UI. The UI is English only, with prices in EGP.
- Creating new stores, craftsmen, designers or furniture pieces from the UI. These come from `seed.json` (see Handover).

## 1.4 User roles

| Role | Website account | Mobile account | Linked record | What they can do |
|---|---|---|---|---|
| Guest | — | — | — | Browse catalogue, use assistant, share/QR public pages |
| Customer | `customer@gadedly.com` / `demo1234` | same | — | Cart, checkout, track and cancel orders, message, review, book craftsmen and designers, save fabrics, manage profile and addresses |
| Store owner | `raytex@gadedly.com` / `store1234` (+ texmar, shatta, elgabry, elkhawaga) | `raytex@…` only | `storeId` | Store dashboard, products CRUD, confirm/decline/assign/hand over orders, edit store, analytics, reviews, Excel export (own store) |
| Craftsman | `karim@gadedly.com` / `craft1234` (+ hassan, sherif, omar, mahmoud) | `karim@…` only | `personId` (`p1`–`p5`) | Accept/decline/complete quote visits, move assigned orders from "Fabric picked up" to "Delivered", edit portfolio and pricing |
| Interior designer | `designer@gadedly.com` / `design1234` (+ sara, omar.tarek) | `designer@…` only | `designerId` (`d1`–`d3`) | Accept/decline/complete consultations, send written advice and recommended fabrics, edit profile |
| Admin | `admin@gadedly.com` / `admin1234` | — | — | Everything on the website (see FR-ADM) |

## 1.5 Functional requirements

IDs are referenced from the workflows and the handover. ✅ means implemented on that client, and — means not available there.

### Catalogue & discovery
| ID | Requirement | Web | App |
|---|---|---|---|
| FR-CAT-1 | List fabric stores with rating, area, offers. Filter by rating, free delivery, offer, area | ✅ | ✅ |
| FR-CAT-2 | Store catalogue: fabric grid with category chips, furniture tab, store info and team, reviews. Count store-page views | ✅ | ✅ |
| FR-CAT-3 | Fabric details: price/m, rating, colours (sibling fabrics), stock, meter stepper, "how much do I need" estimator, preview on sofa/armchair, specs, store info, reviews | ✅ | ✅ |
| FR-CAT-4 | Furniture configurator: choose any fabric of the piece's store; price = labour + fabric × meters | ✅ | ✅ (pieces are listed as products) |
| FR-CAT-5 | Search fabrics by text with category filter and sort | ✅ | ✅ |
| FR-CAT-6 | Save fabrics (favourites), per account | ✅ | ✅ |
| FR-CAT-7 | Craftsmen list sortable by recommended/price/rating/time. Designers list. Profile modals | ✅ | ✅ |
| FR-CAT-8 | Renovation Assistant: piece → goal → style → budget, then suggests 3 fabrics, a meter estimate, a cost range and a craftsman | ✅ | ✅ |
| FR-CAT-9 | Share link and QR code (PNG/SVG download, copy, native share) for public pages, using the configured public URL | ✅ | — |

### Accounts
| ID | Requirement | Web | App |
|---|---|---|---|
| FR-ACC-1 | Register (name, email, password ≥ 8 with letters and digits), login, logout | ✅ | ✅ (Firebase Auth rules) |
| FR-ACC-2 | One-tap demo accounts for every role | ✅ (5) | ✅ (4, created on first tap) |
| FR-ACC-3 | Profile: name, phone, location. Saved addresses. Change password | ✅ | ✅ (name, phone, addresses; password *reset* email instead of change) |
| FR-ACC-4 | Role-based landing: business roles open their dashboard | ✅ | ✅ |

### Cart, checkout, orders
| ID | Requirement | Web | App |
|---|---|---|---|
| FR-ORD-1 | Cart of fabric lines (meters, step 0.5) and piece lines (qty 1–20), stored per account | ✅ | ✅ |
| FR-ORD-2 | Checkout with address (saved or new), phone, notes, payment card (16 digits, simulated) or COD | ✅ | ✅ |
| FR-ORD-3 | Server or transaction re-prices every line, checks stock and decrements fabric stock | ✅ | ✅ |
| FR-ORD-4 | Delivery fee EGP 50 per store (EGP 350 if the store's lines include a furniture piece) | ✅ | ✅ |
| FR-ORD-5 | Platform fee 8%. **Web:** recorded as `commission` taken from the store; customer total = subtotal + delivery. **App:** added to the customer's total | ✅ | ✅ |
| FR-ORD-6 | Multi-store carts. **Web:** split into one order per store. **App:** one order with `storeIds[]` | ✅ | ✅ |
| FR-ORD-7 | 7-step tracking timeline: Order placed → Order confirmed → Fabric picked up → Craftsman started work → In progress → Ready for delivery → Delivered | ✅ | ✅ |
| FR-ORD-8 | Role-based transitions (see [Workflows § 3.3](03-WORKFLOWS.md#33-order-lifecycle-state-machine)) | ✅ | ✅ |
| FR-ORD-9 | Customer may cancel while status ≤ 1. Store may decline while status ≤ 1. Admin may cancel any undelivered order. Fabric stock is restored | ✅ | ✅ (no admin) |
| FR-ORD-10 | Order messages between customer and store/craftsman | ✅ | ✅ |
| FR-ORD-11 | One review per delivered order. On web it rates both the store and the assigned craftsman | ✅ | ✅ (store review) |

### Bookings
| ID | Requirement | Web | App |
|---|---|---|---|
| FR-BKG-1 | Customer requests a craftsman quote visit or a designer consultation (day, time slot, note) | ✅ | ✅ |
| FR-BKG-2 | Provider accepts (craftsman may set a quote price), declines or completes. Customer or provider may cancel while Requested/Accepted | ✅ | ✅ |
| FR-BKG-3 | Designer sends written recommendations plus up to 8 fabrics. Customer sees them on the booking | ✅ | ✅ |
| FR-BKG-4 | Booking messages. One review after Completed | ✅ | ✅ |

### Notifications
| ID | Requirement | Web | App |
|---|---|---|---|
| FR-NOT-1 | In-app notifications on every order/booking event, message and review, deep-linked to the item | ✅ | ✅ |
| FR-NOT-2 | Unread badge. Mark one or all as read. Web polls every 30 s; app uses live Firestore streams | ✅ | ✅ |

### Business dashboards
| ID | Requirement | Web | App |
|---|---|---|---|
| FR-BIZ-1 | Store: KPIs (Total Products, Total Views, Total Orders, 30-day revenue), Sales Overview chart (7/30/90 days), top fabrics, recent orders | ✅ | ✅ |
| FR-BIZ-2 | Store: products CRUD (photo from library or upload on web; library only on app), edit store info/offer/free delivery, analytics, reviews | ✅ | ✅ |
| FR-BIZ-3 | Craftsman: KPIs (Total Orders, Rating, Happy Clients, needs action), Recent Orders, services (bookings), jobs, portfolio & pricing, reviews | ✅ | ✅ |
| FR-BIZ-4 | Designer: KPIs, income chart, consultations, recommendations, portfolio, reviews | ✅ | ✅ |
| FR-BIZ-5 | Business users can get a QR code for their store/profile page (Settings) | ✅ | — |

### Administration (website only)
| ID | Requirement |
|---|---|
| FR-ADM-1 | Overview: GMV, commission, orders, active orders, users, bookings, live fabrics. Platform sales chart, revenue by store, latest orders/bookings |
| FR-ADM-2 | Users: filter by role, search, change role and link it to a store/craftsman/designer record, delete. Cannot change or delete self |
| FR-ADM-3 | Verify/unverify stores, craftsmen, designers. Edit their public details |
| FR-ADM-4 | See and act on all orders and bookings. Manage all fabrics (any store) |
| FR-ADM-5 | Delete reviews. The rating is recalculated |
| FR-ADM-6 | Export the whole database to Excel. Reset to demo data. See the public URL used for QR codes and generate codes |

## 1.6 Non-functional requirements

| ID | Category | Requirement (as implemented) |
|---|---|---|
| NFR-1 | Cost & dependencies | Website: zero npm runtime dependencies (Node built-ins only). App: Firebase Spark plan, no Storage |
| NFR-2 | Security | PBKDF2-SHA256 password hashing (120,000 iterations, random 16-byte salt). Random 32-byte bearer tokens valid 30 days. Server-side authorisation on every endpoint. Prices, stock and permissions never trusted from the client. Request body ≤ 8 MB. Uploads limited to PNG/JPG/WEBP ≤ 4 MB. Static file path-traversal guard |
| NFR-3 | Data integrity | Atomic file writes (write to `.tmp`, then rename). Unreadable or old database files are moved aside, then re-seeded. Firestore transaction for app checkout |
| NFR-4 | Usability | Responsive layout (desktop sidebar dashboards; mobile tab bar at ≤ 900 px). Inline form validation with clear messages. Toasts. Empty and error states |
| NFR-5 | Accessibility | Semantic buttons and links, ARIA labels on icon buttons, `aria-live` chat log, focusable controls. `prefers-reduced-motion` disables decorative animation |
| NFR-6 | Performance | Single-file JSON DB held in memory; each write rewrites the file. Static assets cached 1 h; HTML/CSS/JS revalidated on every load (`no-cache`) with versioned script URLs |
| NFR-7 | Portability | Runs anywhere Node ≥ 18 runs. Port via `PORT`. Public URL via `PUBLIC_URL`. Data directory via `GADEDLY_DATA_DIR` |
| NFR-8 | Transparency | Simulated payments are labelled in the UI, the footer and the API error text. The assistant is labelled "rule-based … not an AI chatbot" |

## 1.7 Business rules

| Rule | Value / behaviour | Where |
|---|---|---|
| Delivery fee | EGP 50 per store order; EGP 350 if it contains a furniture piece | `db.settings`, `server.js` POST /api/orders; app `providers.dart` |
| Platform fee | 8% of subtotal (`settings.platformFee = 0.08`) | see FR-ORD-5 |
| Fabric quantity | 0.5 – 200 m per line, step 0.5, must not exceed stock | `priceItem()` |
| Piece quantity | 1 – 20 | `priceItem()` |
| Order IDs | `GD-<sequence>`, sequence continues from the seeded history | `db.orderSeq` |
| Who moves an order | Store: steps 0→1→2 (needs an assigned craftsman before 1→2). Assigned craftsman: 2→6. Admin: any | PATCH /api/orders/:id |
| Ratings | Blend of the listing's original rating/count with verified Gadedly reviews | `recalcRating()` |
| Booking price | Designer: their session price. Craftsman: `priceFrom` unless a quote is set on accept | POST/PATCH /api/bookings |
| Recommendations | Designers only, 5–1500 characters, up to 8 existing fabric IDs | PATCH /api/bookings/:id |
