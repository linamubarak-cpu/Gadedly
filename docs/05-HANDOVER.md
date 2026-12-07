# 5 · Handover

## 5.1 Implementation status (December 2026)

| Area | Website | Mobile app |
|---|---|---|
| Public catalogue: stores, store catalogue, fabric details, furniture configurator, search, craftsmen, designers | ✅ Complete | ✅ Complete |
| Renovation Assistant (rule-based) | ✅ | ✅ |
| Accounts: register, login, logout, profile, addresses | ✅ (+ change password) | ✅ (+ password-reset email) |
| Cart, checkout (simulated card / COD), order split per store | ✅ | ✅ (single order, `storeIds[]`) |
| 7-step order tracking, messages, cancel, review | ✅ | ✅ |
| Bookings: craftsman quotes, designer consultations, recommendations | ✅ | ✅ |
| Notifications for every role | ✅ (30 s polling) | ✅ (live streams) |
| Store owner dashboard | ✅ | ✅ |
| Craftsman dashboard | ✅ | ✅ |
| Interior designer dashboard | ✅ | ✅ |
| Admin console | ✅ | — not built |
| Excel export | ✅ (admin: whole DB; owner: own store) | — |
| Share links & QR codes | ✅ | — |
| Automated tests | Unit (QR), API smoke, two Playwright E2E suites, **all passing** | `flutter test` model tests |
| Deployment config | `render.yaml` | Firebase project configured; store builds not produced |

**Last verified:** `npm test` (7/7 pass), `npm run test:api` (full multi-role flow), `npm run test:e2e` (0 errors across customer, owner, craftsman, designer, admin and mobile viewport), `npm run test:e2e-qr` (0 errors, run both with and without `PUBLIC_URL`).

## 5.2 Feature inventory (quick reference)

- **Customer (web)**:
  - Splash on first visit.
  - Home, Stores with filters, Store catalogue (chips, Furniture, Store Info, Reviews, Share), Fabric details (colours, stock, estimator, sofa/armchair preview, tabs, QR), Furniture configurator, Search.
  - Assistant, Craftsmen (sort, Request Quote), Designers (Book Consultation).
  - Order Summary & Payment, Thank-you page, My Orders, Track Your Order, Booking detail.
  - Profile (My Profile, My Orders, My Bookings, Saved Fabrics, Addresses, Notifications, Security, Logout), Notifications.
- **Store owner:** Dashboard, My Store, Products CRUD, Orders (+ detail: confirm/decline/assign/hand over/messages), Analytics, Reviews, Notifications, Settings (account, password, store QR, Excel).
- **Craftsman:** Dashboard (KPIs, Recent Orders, earnings, upcoming visits), My Services, Orders (advance jobs), Portfolio, Reviews, Notifications, Settings (QR).
- **Designer:** Dashboard (KPIs, income chart, upcoming), Consultations (+ recommend fabrics), Portfolio, Reviews, Notifications, Settings (QR).
- **Admin:** Overview, Users, Stores, Craftsmen, Designers, Orders, Bookings, Fabrics, Reviews, Notifications, Data & Excel (export, reset, public URL, QR).

## 5.3 Known issues & limitations

Severity: 🔴 must address before real launch · 🟠 important · 🟡 minor.

### Architecture & data
| # | Sev | Issue | Detail |
|---|---|---|---|
| 1 | 🔴 | **Website and app do not share data** | Web uses `web/data/db.json`; the app uses Firestore. Orders placed in one never appear in the other |
| 2 | 🟠 | **Business rules differ between clients** | Platform fee: web records 8% `commission` deducted from the store and does not charge the customer, while the app adds an 8% `platformFee` to the customer's total. Multi-store carts: web creates one order per store, the app one order with `storeIds[]`. Cancelled status: web `'cancelled'`, app `-1` |
| 3 | 🔴 | JSON file database | Whole document rewritten on every save. Single process only. No concurrency control between instances. Fine for demos, not for production load |
| 4 | 🔴 | Ephemeral hosting | On Render's free tier, `db.json` and `uploads/` are wiped on every restart, sleep or redeploy, so data returns to the demo seed |
| 5 | 🟡 | Leftover fields | `db.samples` (unused), `testimonials` (served by `/api/bootstrap` but not shown by the current UI), `Store.compare` / `localStorage['gadedly.compare']` (no compare UI) |
| 6 | 🟡 | No catalogue creation UI | Stores, craftsmen, designers and furniture pieces can be edited but not created or deleted from the UI. They come from `seed.json`. The admin cannot create user accounts directly (users register, then the admin changes their role) |

### Security
| # | Sev | Issue | Detail |
|---|---|---|---|
| 7 | 🔴 | **Payments are simulated** | No gateway. Card numbers are only format-checked, never stored (only the last 4 digits are kept) |
| 8 | 🔴 | **Firestore rules are permissive** (app) | Any signed-in user can write the catalogue, update any order or booking, and create notifications. Roles live in the user's own profile document, so the client can change them. The app README already flags this |
| 9 | 🟠 | No login rate limiting / lockout | Brute-force protection is absent on `/api/auth/login` |
| 10 | 🟠 | Token in query string for Excel download | `/api/export.xlsx?token=` can end up in browser history or proxy logs. A short-lived download token would be safer |
| 11 | 🟠 | No password reset / email verification on web | "Forgot password" does not exist on the website |
| 12 | 🟡 | Sessions never pruned | Expired sessions are deleted only when they are next used. Admin reset clears all sessions |
| 13 | 🟡 | QR link fallback | Without `PUBLIC_URL`/`RENDER_EXTERNAL_URL`, the base URL is taken from the request's (validated) `Host` header. Set `PUBLIC_URL` in production |

### Product / UX
| # | Sev | Issue | Detail |
|---|---|---|---|
| 14 | 🟡 | Store views are not de-duplicated | Every store-page open counts as a view |
| 15 | 🟡 | Estimated delivery date is fixed | It is always order date + 7 days |
| 16 | 🟡 | Modal stays open on hash change | A modal open while the route changes (e.g. browser Back) is not closed automatically |
| 17 | 🟡 | Footer business links | "Store owner / Craftsman / Designer / Admin login" all lead to the same sign-in page (by design: one login, role decides the dashboard) |
| 18 | 🟡 | English only, EGP only | No Arabic / RTL |
| 19 | 🟡 | Mobile: only one demo account per business role | Other stores and craftsmen need their account's `role` + `linkedId` set in Firestore manually (there is no admin app) |
| 20 | 🟡 | Google Fonts from CDN | Offline or blocked networks fall back to system fonts |
| 21 | 🟡 | No CI | Tests are run manually (see Technical Guide § 4.5) |

## 5.4 Recommendations for future development

**Phase 1: make it production-safe**
1. **Pick one backend** for both clients (resolves #1 and #2). Two options:
   - Have the Flutter app call the website's REST API.
   - Move the website onto Firestore/Firebase Auth with Cloud Functions enforcing the order rules.

   Then align the fee model and the multi-store order model in one place.
2. **Replace the JSON file** with a real database (PostgreSQL or SQLite on a persistent disk). The `DB.get()/save()` layer is the only module that touches storage, which keeps the migration contained.
3. **Integrate a payment gateway** suitable for Egypt (for example Paymob or Fawry), with webhooks marking orders as paid.
4. **Harden auth:**
   - Login rate limiting.
   - Password reset by email.
   - Short-lived signed download links.
   - Session cleanup job.
   - For the app: Firebase custom claims for roles and strict Firestore rules (only the store or the assigned craftsman may change an order's status, and only the next step).
5. **Persistent uploads:** object storage (S3/R2) or a persistent disk.

**Phase 2: product**
6. Admin UI to create stores, craftsmen, designers, furniture pieces and accounts.
7. Email/SMS/push notifications (the in-app notification records already exist; add delivery channels).
8. Arabic localisation with RTL layout.
9. Real delivery tracking and ETAs per store. De-duplicated view analytics.
10. Admin app screens in Flutter if mobile administration is needed. QR/share in the app via a package such as `share_plus`, reusing `/api/qr` once the backends are unified.

**Phase 3: engineering**
11. CI (GitHub Actions): `npm test` on every push; API + E2E suites against a started server; `flutter test`.
12. Remove the leftovers listed in #5. Consider bundling and minifying the frontend if it grows.

## 5.5 Handover checklist

- [ ] Clone the repo and run `cd web && node server.js`. Sign in with each demo account.
- [ ] Run `npm test`, then `npm run test:api` and `npm run test:e2e` against a fresh DB.
- [ ] Deploy to Render (or another host) and set `PUBLIC_URL`. Generate a QR code and scan it with a phone.
- [ ] Mobile: get access to Firebase project `gadedly-2db3c` (owner must add you). Run `flutter test` and `flutter run`.
- [ ] Read [05 § 5.3](#53-known-issues--limitations) before any public launch.

Credentials in this repository are **demo-only** (seeded passwords, Firebase client keys that are public by design). Change or remove the demo accounts before going live.
