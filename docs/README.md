# Gadedly: Documentation & Technical Handover

Everything a developer needs to understand, run, maintain and continue Gadedly: a furniture-renovation marketplace with a **Node.js website** (`web/`) and a **Flutter + Firebase mobile app** (`mobile/`).

| # | Document | Read it for |
|---|---|---|
| 1 | [Software Requirements Specification](01-SRS.md) | What the system does: overview, objectives, scope, roles, functional & non-functional requirements, business rules |
| 2 | [Software Design Document](02-SDD.md) | How it is built: architecture, tech stack, frontend/backend structure, database design & ERD, full REST API, integrations, decisions |
| 3 | [System Workflows](03-WORKFLOWS.md) | How things flow: user journeys, checkout sequence, order & booking state machines, multi-role collaboration, data flow |
| 4 | [Technical Guide](04-TECHNICAL-GUIDE.md) | How to work on it: install, configure (env vars), database, run, test, deploy, coding conventions |
| 5 | [Handover](05-HANDOVER.md) | Where it stands: status, feature inventory, known issues, limitations, recommendations, checklist |
| 6 | [QR Codes & Share Links](06-QR-CODES.md) | The QR feature: usage, configuration, API, implementation, verification |

## 60-second start

```bash
cd web
node server.js                 # http://localhost:3000  (Node 18+, no npm install)
# sign in with customer@gadedly.com / demo1234, raytex@gadedly.com / store1234,
# karim@gadedly.com / craft1234, designer@gadedly.com / design1234, admin@gadedly.com / admin1234
npm test                       # unit tests (Node 22+)
```

Production: set `PUBLIC_URL=https://your-domain` so share links and QR codes point at the public site.

## Diagrams

Diagrams are written in **Mermaid**, which GitHub renders inline. Rendered copies are in [`diagrams/`](diagrams/) for viewers without Mermaid support:

| Diagram | File |
|---|---|
| System context | `diagrams/system-context.svg` |
| Website architecture | `diagrams/web-architecture.svg` |
| Database ERD (website) | `diagrams/erd.svg` |
| Mobile app structure | `diagrams/mobile-architecture.svg` |
| Customer journey | `diagrams/customer-journey.svg` |
| Checkout sequence | `diagrams/checkout-sequence.svg` |
| Order state machine | `diagrams/order-states.svg` |
| Booking state machine | `diagrams/booking-states.svg` |
| Multi-role order collaboration | `diagrams/order-collaboration.svg` |
| Data flow | `diagrams/data-flow.svg` |
| QR / share flow | `diagrams/qr-sequence.svg`, `diagrams/qr-url-resolution.svg` |

## PDF versions & Overleaf

- **Ready-made PDFs:** [`pdf/`](pdf/): the full handbook plus one PDF per document.
- **LaTeX source:** [`latex/`](latex/) is an Overleaf-ready project. Zip the folder, then in Overleaf choose **New Project → Upload Project**. It compiles with the default **pdfLaTeX** compiler.
  - `main.tex` builds the full handbook.
  - `srs.tex`, `sdd.tex`, `workflows.tex`, `technical-guide.tex`, `handover.tex` and `qr-codes.tex` each build a single document. Pick one under **Menu → Main document**.
  - `preamble.tex` holds the shared styling (colours, fonts, headers, title page).
  - The chapters and diagram PDFs were generated from these Markdown files. If you edit the Markdown, regenerate them, or edit `latex/chapters/*.tex` directly.
