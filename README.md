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

## Mobile app online
Every push to `main` that changes `mobile/` rebuilds the Flutter app on GitHub Actions (`.github/workflows/mobile.yml`):
- **Open in a phone browser:** https://linamubarak-cpu.github.io/Gadedly/ (use the browser's *Add to Home Screen* to keep it like an app)
- **Android APK:** https://github.com/linamubarak-cpu/Gadedly/releases/download/mobile-latest/gadedly.apk (signed with a test key, so Android warns before installing)

One-time setup by a repo admin: **Settings → Pages → Build and deployment → Source: GitHub Actions**, then re-run the workflow from the **Actions** tab.
