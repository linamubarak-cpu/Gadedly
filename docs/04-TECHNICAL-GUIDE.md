# 4 · Technical Guide

## 4.1 Repository layout

```
gadedly/
├── README.md                 project overview
├── render.yaml               Render config (deploys web/)
├── Dockerfile                container for Back4app / any Docker host
├── gadedly-database.xlsx     catalogue as an Excel workbook (reference copy)
├── docs/                     ← this documentation
├── web/                      WEBSITE
│   ├── server.js             HTTP server, REST API, static files, QR endpoints
│   ├── package.json          npm scripts (no dependencies)
│   ├── lib/
│   │   ├── db.js             JSON database: load/save/reset/seed, password hashing
│   │   ├── xlsx.js           Excel (.xlsx) writer
│   │   └── qr.js             QR code encoder + PNG/SVG writers
│   ├── data/
│   │   ├── seed.json         catalogue source (stores, people, designers, fabrics, furniture)
│   │   ├── db.json           live database (generated, git-ignored)
│   │   └── uploads/          uploaded fabric photos (generated, git-ignored)
│   ├── public/               index.html, styles.css, js/*.js, assets/ (brand, fabrics, people, stores)
│   └── tests/                unit/qr.test.js, api.test.js, e2e.js, e2e-qr.js
└── mobile/                   FLUTTER APP
    ├── pubspec.yaml
    ├── lib/                  main.dart, firebase_options.dart, models/, providers/, services/, screens/, widgets/, theme/
    ├── assets/               data/seed.json, images/
    ├── firebase_config/      google-services.json, GoogleService-Info.plist
    ├── firestore.rules
    └── test/models_test.dart
```

## 4.2 Website: installation & running

**Requirements:** Node.js 18 or newer (22 LTS recommended). No `npm install` is needed to run the server.

```bash
cd web
node server.js            # or: npm start
# → Gadedly is running →  http://localhost:3000
```

On the first start, the server creates `data/db.json` from `data/seed.json` and generated demo history. The console lists every demo account and the public URL used for QR codes.

### Demo accounts
| Role | Email | Password |
|---|---|---|
| Customer | customer@gadedly.com | demo1234 |
| Store owner | raytex@ · texmar@ · shatta@ · elgabry@ · elkhawaga@gadedly.com | store1234 |
| Craftsman | karim@ · hassan@ · sherif@ · omar@ · mahmoud@gadedly.com | craft1234 |
| Interior designer | designer@ · sara@ · omar.tarek@gadedly.com | design1234 |
| Admin | admin@gadedly.com | admin1234 |

## 4.3 Configuration (environment variables)

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | `3000` | HTTP port. Hosts such as Render set it automatically |
| `PUBLIC_URL` | *(unset)* | Public address of the site, e.g. `https://gadedly.onrender.com`. Used for **share links and QR codes**. Must start with `http://` or `https://`; otherwise the server refuses to start. A trailing `/` is removed |
| `RENDER_EXTERNAL_URL` | *(set by Render)* | Used when `PUBLIC_URL` is not set |
| `GADEDLY_DATA_DIR` | `web/data` | Folder for `db.json` and `uploads/`. Point it at a persistent disk in production |

If neither URL variable is set, links are built from the address of each request (`Host` / `X-Forwarded-Host` / `X-Forwarded-Proto`). That is fine locally. Set `PUBLIC_URL` in production so every QR code has the same correct address.

Example:
```bash
PUBLIC_URL=https://gadedly.example.com PORT=8080 GADEDLY_DATA_DIR=/var/lib/gadedly node server.js
```

Business constants live in the database `settings` object, seeded in `lib/db.js → seedDatabase()`: `deliveryFee` 50, `pieceDeliveryFee` 350, `platformFee` 0.08. The session lifetime (30 days) is `SESSION_DAYS` in `server.js`.

## 4.4 Database setup & maintenance

- **Nothing to install.** The database is `data/db.json`. It is created automatically and re-created if deleted.
- **Reset to demo data:** run `npm run reset` (deletes `db.json`, and the next start re-seeds), or use Admin → Data & Excel → Reset database.
- **Change the catalogue:** edit `data/seed.json` (stores, people, designers, fabrics, furniture), then reset. Add any new images under `public/assets/…` and reference them relative to `assets/`, e.g. `fabrics/f26.jpg`.
- **Backups:** copy `data/db.json` and `data/uploads/`. Unreadable files are renamed `db.json.broken-<time>`, and files from an older schema are renamed `db.json.v1-backup-<time>`, before re-seeding.
- **Export:** Admin → Data & Excel → *Download gadedly.xlsx*, or `GET /api/export.xlsx?token=<admin token>`.
- **Schema changes:** bump `version` in `seedDatabase()` and handle the upgrade in `load()`. Today `load()` re-seeds any file whose version is below 2.

## 4.5 Testing

| Command (run in `web/`) | What it does | Needs |
|---|---|---|
| `npm test` | Unit tests (`node:test`): QR encoder structure, format bits, PNG/SVG output, `/api/qr` + `/api/app-url` including `PUBLIC_URL` and link validation. Starts its own server on a random port with a temporary data dir | Node 22+ (glob support in `node --test`) |
| `npm run test:api` | API smoke test across all five roles: order flow, permissions, bookings, recommendations, notifications, stats, Excel | Server running on a **fresh** DB; `BASE` (default `http://localhost:3000`) |
| `npm run test:e2e` | Playwright browser test: every customer page, all dashboards, full order flow, mobile viewport, console-error check. Saves screenshots to `tests/screenshots/` | Server on a fresh DB; `npm i -D playwright && npx playwright install chromium` (or `CHROME_PATH=/path/to/chrome`) |
| `npm run test:e2e-qr` | Playwright test for Share & QR: modal, downloads, copy, page switching, footer fallback, owner and admin entry points, mobile layout | Same. Set `EXPECT=<PUBLIC_URL>` if the server was started with one |

Fresh database for the API/E2E tests:
```bash
npm run reset && PORT=3000 node server.js &      # terminal 1
npm run test:api && npm run test:e2e             # terminal 2
```

**Mobile:** `cd mobile && flutter test` (model and formatting tests).

## 4.6 Mobile app: setup & running

Requirements: Flutter 3.24+ (Dart 3.3+), Android SDK or Xcode, and access to Firebase project `gadedly-2db3c`.

1. Generate the platform folders. The package name must match Firebase:
   ```bash
   cd mobile
   flutter create . --org com.company --project-name gadedly --platforms android,ios
   flutter pub get
   ```
2. Copy `firebase_config/google-services.json` to `android/app/`, and `GoogleService-Info.plist` to `ios/Runner/` (add it in Xcode).
3. Set Android `minSdk = 23` and iOS `platform :ios, '13.0'`.
4. In the Firebase console:
   - Enable **Authentication → Email/Password**.
   - Create **Firestore**, then paste `firestore.rules` and publish.
   - No Storage or billing is needed.
5. Run `flutter run -d chrome`, or pick a device.
6. Tap a demo account. The first sign-in uploads the catalogue to Firestore.

The Android, iOS and web keys are already in `lib/firebase_options.dart`. To point the app at another Firebase project, run `flutterfire configure` or replace that file and the two config files.

## 4.7 Deployment

### Website and mobile app on GitHub Pages (free, no time limit, no server)
`.github/workflows/site.yml` publishes on every push to `main` that touches `web/` or `mobile/`:
- **Website:** `https://<owner>.github.io/<repo>/`. GitHub Pages cannot run Node, so `web/pages/build.js` packs `server.js` and `lib/` into a service worker that runs in each visitor's browser, with data kept in that browser (see `web/README.md` → *GitHub Pages version*). Every visitor has a separate copy of the demo data. For shared data between users, use one of the server hosts below.
- **Mobile app, web version:** `https://<owner>.github.io/<repo>/mobile/` (Flutter web build, same Firebase project).
- **Mobile app, Android:** the `mobile-latest` release has `gadedly.apk`.
- One-time setup by a repo admin: **Settings → Pages → Build and deployment → Source: GitHub Actions**. Pull requests only build and run the unit tests.

### Website on Back4app Containers (free, no credit card)
The repository root contains a `Dockerfile` (Node 22 Alpine, port 8080, health check `/api/health`) and a `.dockerignore`.
1. Sign up at back4app.com. It asks for no card. Open **Containers** (also called "Web Deployment").
2. **Connect GitHub** and give it access to the Gadedly repository. Choose the repository and keep the root directory as the repo root, where the `Dockerfile` is. Press **Deploy**.
3. When the build finishes, the app gets a public `https://…b4a.run` address. Open it to check it works.
4. *(Recommended)* Under **Settings → Environment variables**, add `PUBLIC_URL` with that address, then redeploy so every QR code uses it. Without it, links are taken from the request, which also works behind Back4app's proxy.
5. Free-tier limits: small container (about 256 MB RAM, 0.25 shared CPU). The filesystem is not persistent, so data returns to the demo seed after a restart or redeploy.

The same `Dockerfile` works on any Docker host: `docker build -t gadedly . && docker run -p 8080:8080 -e PUBLIC_URL=https://your-domain gadedly`.

### Website on Render (free tier)
> Render asks for a card when deploying a **Blueprint** (`render.yaml`), and on some accounts or regions for any service. If that happens, use Back4app above.

1. Push the repository to GitHub.
2. On render.com, choose **New → Web Service** (not Blueprint), pick the repo, then set Root Directory `web`, Build `echo ok`, Start `node server.js`, Instance type **Free**.
3. *(Optional)* Add the environment variable `PUBLIC_URL` = your final URL, which you need if you attach a custom domain. Without it, Render's `RENDER_EXTERNAL_URL` is used automatically.
4. Free-tier behaviour:
   - The service sleeps after 15 minutes without traffic and takes about a minute to wake up.
   - The filesystem is **ephemeral**: `db.json` and uploads reset to demo data on every restart or redeploy.
   - For persistent data, use a paid instance with a disk and set `GADEDLY_DATA_DIR` to the disk path.

### Any other host (VPS, Docker, Railway, Fly.io…)
- Run `node server.js` behind a reverse proxy (nginx, Caddy) that terminates HTTPS. Forward `Host` and `X-Forwarded-Proto`, or simply set `PUBLIC_URL`.
- Keep `GADEDLY_DATA_DIR` on persistent storage and back it up.
- Run **one instance only**. The JSON database is not safe for several processes writing at once.

### Mobile
Build release binaries with `flutter build apk` / `flutter build ipa` / `flutter build web`. Before a public launch, tighten `firestore.rules` (see Handover).

## 4.8 Adding features: conventions

- **New API endpoint:**
  - Add `route('METHOD', '/api/path/:id', (ctx) => { … })` in `server.js`.
  - Validate input with `str()` / `num()`.
  - Authorise with `requireUser(ctx, ...roles)`.
  - Throw with `fail(status, message)`.
  - Mutate `DB.get()`, then call `DB.save()`.
  - Return a plain object.
- **New page:** add `Router.on('/path/:id', (params, query) => …, { auth, roles, dash })` in the matching file. Render with `page(html)`, or `bizShell(...)` for a dashboard. Escape all data with `esc()`.
- **New button behaviour:** add `Actions['my-action'] = (el) => …` and use `data-act="my-action"` in the markup.
- **Script loading:** files are classic scripts that share global scope, so add new files to `index.html` **before** `main.js`. Bump the `?v=` number on every script and stylesheet tag when deploying changes, so browsers fetch the new files.
- **Styles:** use the CSS custom properties in `styles.css` (`--green`, `--cognac`, `--bg`, `--border`, `--ink`…) and the existing component classes (`.btn`, `.card`, `.panel`, `.kpi`, `.table`, `.chip`, `.field`).
