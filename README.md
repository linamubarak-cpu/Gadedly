# Gadedly — Renew · Reimagine · Relax

Furniture renovation marketplace for Egypt: fabric houses (Raytex, Texmar, Shatta, El Gabry, Elkhawaga), their staff, fabrics and furniture pieces.

| Folder / file | What it is | How to run |
|---|---|---|
| `web/` | Website — Node.js server + REST API + local database | `cd web && node server.js` → http://localhost:3000 |
| `mobile/` | Flutter e-commerce app — Firebase Auth + Cloud Firestore (free plan) | see `mobile/README.md` |
| `gadedly-database.xlsx` | The full catalogue as an Excel workbook | open in Excel / Google Sheets |
| `docs/` | **Full documentation & technical handover**: SRS, SDD, workflows, technical guide, handover, QR codes | start at [`docs/README.md`](docs/README.md) |
| `render.yaml` | One-click deploy of the website on Render | see `docs/04-TECHNICAL-GUIDE.md` § 4.7 |

Both apps share the same brand, design tokens (forest green, cognac, cream; Fraunces + Manrope), stores, staff, fabrics and furniture.
Payments are simulated everywhere and labelled as such.

## Online (GitHub Pages, free, no time limit)
Every push to `main` that changes `web/` or `mobile/` republishes both apps (`.github/workflows/site.yml`):

| What | Address |
|---|---|
| **Website** | https://linamubarak-cpu.github.io/Gadedly/ |
| **Mobile app** (web version, opens in any phone browser) | https://linamubarak-cpu.github.io/Gadedly/mobile/ |
| **Mobile app for Android** (APK, signed with a test key, so Android warns before installing) | https://github.com/linamubarak-cpu/Gadedly/releases/download/mobile-latest/gadedly.apk |

On GitHub Pages the website's server runs inside each visitor's browser, so every visitor gets their own copy of the demo data (kept between visits). Share links and QR codes point at the live address, ready to print. Details: `web/README.md` → *GitHub Pages version*.

One-time setup by a repo admin: **Settings → Pages → Build and deployment → Source: GitHub Actions**, then run the workflow from the **Actions** tab.
