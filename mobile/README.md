# Gadedly — Flutter + Firebase mobile app

E-commerce app for fabric and made-to-order furniture from Cairo’s finest fabric houses.
It uses **Firebase Authentication** and **Cloud Firestore** (both free on the Spark plan — no billing needed).

## Four apps in one

The account you sign in with decides which app opens.

| Demo account | Email · password | Opens |
|---|---|---|
| Customer | `customer@gadedly.com` · `demo1234` | Shopping app (mockups 1–11, 15) |
| Fabric Store (Raytex) | `raytex@gadedly.com` · `store1234` | Store dashboard (mockup 12) |
| Craftsman (Karim Adel) | `karim@gadedly.com` · `craft1234` | Craftsman dashboard (mockup 13) |
| Interior Designer (Nour El Din) | `designer@gadedly.com` · `design1234` | Designer dashboard (mockup 14) |

On the login screen, tap any of them under **Demo accounts**. The first tap creates the account in Firebase Authentication and links it to its store, craftsman or designer, so there's nothing to set up by hand.

### Try the full flow
1. **Customer:** add a Raytex fabric to the cart → checkout → *Track my order* (it says “Waiting for Raytex to confirm”).
2. **Raytex:** the order appears under *Orders › New* with a notification → **Confirm order** → pick **Karim** as the craftsman → **Fabric cut · hand to Karim**.
3. **Karim:** sees the job and notification → *Start work* → *Mark in progress* → *Ready for delivery* → *Mark delivered*.
4. **Customer:** the timeline updates live at every step, with a notification each time → *Rate your experience* → the review shows on Raytex's page and Raytex gets notified.
5. **Bookings:** as the customer, book Karim (Home › Book a Craftsman) or Nour (Home › Interior Designers). The provider gets a notification and can **Accept / Decline / Complete**. Nour can also **send recommendations** with picked fabrics, which the customer sees in *Profile › My Bookings*. Both sides can message each other on every order and booking.

### What each business app does
- **Fabric Store:** Total Views (counted from real store-page visits), orders, revenue, orders that need action. Confirm or decline orders, assign a craftsman, hand over fabric. Add, edit and delete fabrics (photo picked from the swatch library). Analytics (orders per day, top products). Edit store info and offers. Notifications and messages.
- **Craftsman:** completed and active jobs, recent requests, jobs list, move orders from pickup to delivered, accept / decline / complete visit requests, calendar, messages, earnings, portfolio and pricing (updates the public craftsman list).
- **Interior Designer:** consultations (requested / upcoming / completed), accept / decline / complete, recommendations with fabric picks, calendar, messages, earnings, portfolio, bio and pricing.

## Customer screens

| Mockup | Screen | File |
|---|---|---|
| 1 Splash | Welcome, Get Started / Log In / demo accounts | `screens/auth_screens.dart` |
| 2 Home | Banner, feature tiles, categories, featured fabrics, furniture | `screens/home_screen.dart` |
| 3–4 Stores | Store list with filters; store catalogue with Follow, tabs, quick-add | `screens/stores_screen.dart` |
| 5 Fabric Details | Gallery, swatches, specs, estimator, Add to Cart | `screens/product_screen.dart` |
| 6 Assistant | Guided, rule-based renovation chat | `screens/assistant_screen.dart` |
| 7–8 Craftsmen / Designers | Profiles + booking | `screens/craftsmen_screen.dart`, `designers_screen.dart` |
| 9 Checkout | Cart → Address → Payment → Confirm | `screens/cart_screen.dart` |
| 10 Tracking | Live timeline, “waiting for…”, map, craftsman, messages, cancel, review | `screens/orders_screen.dart` |
| 11 Profile | Orders, bookings (with recommendations & chat), saved, reviews, addresses, payment, help, settings | `screens/profile_screen.dart` |
| 15 Notifications | Tap to open the order or booking | `screens/notifications_screen.dart` |

Business apps: `screens/business/store_app.dart`, `craftsman_app.dart`, `designer_app.dart`, shared parts in `biz_common.dart`.

## Course checklist

| Requirement | Where |
|---|---|
| Sign up / login / logout + validation | `auth_screens.dart`, logout in Profile |
| Home with products, categories | Home |
| Product details | `product_screen.dart` |
| Search & filter | `search_screen.dart` |
| Favourites | Heart on every product → Profile › Saved Items |
| Cart: add / remove / update quantity, total | `cart_screen.dart` |
| User profile | `profile_screen.dart` |
| Place orders + order history | Checkout transaction → Orders tab |
| Firebase Auth + Cloud Firestore | `services/firebase_services.dart` (Storage isn't used, so the project stays on the free plan) |

## Firestore structure

```
products/ stores/ people/ designers/ meta/catalog   shared catalogue (seeded once by the app)
orders/{id}         customerId, customerName, storeIds[], craftsmanId, status, history[], messages[], items, totals
bookings/{id}       customerId, providerId, kind (craftsman|designer), status, recommendations[], messages[]
notifications/{id}  to = user:<uid> | store:<id> | craftsman:<id> | designer:<id>
reviews/{id}        verified store reviews
users/{uid}         name, email, role, linkedId, favorites[], following[], addresses[], defaultPayment
users/{uid}/cart/{productId}
```

## Try it on your phone (no Flutter needed)
GitHub Actions builds this app on every push to `main` (see `.github/workflows/site.yml`, which runs the setup steps below automatically):
- **Web version:** https://linamubarak-cpu.github.io/Gadedly/mobile/
- **Android APK:** https://github.com/linamubarak-cpu/Gadedly/releases/download/mobile-latest/gadedly.apk

## Setup — already connected to Firebase project `gadedly-2db3c`

`lib/firebase_options.dart` already has your Android and iOS keys, so you **don't** need `flutterfire configure`.
You need Flutter **3.24 or newer**.

1. **Create the platform folders** (in this `mobile/` folder). The package name must be `com.company.gadedly` to match Firebase:
   ```bash
   flutter create . --org com.company --project-name gadedly --platforms android,ios
   flutter pub get
   ```
2. **Copy the Firebase config files** from `firebase_config/`:
   - `google-services.json` → `android/app/google-services.json`
   - `GoogleService-Info.plist` → `ios/Runner/GoogleService-Info.plist` (in Xcode: drag it into Runner, tick "Copy items if needed")
3. **Android:** in `android/app/build.gradle` (or `build.gradle.kts`) set `minSdk = 23`.
   **iOS:** in `ios/Podfile` set `platform :ios, '13.0'`.
4. **In the Firebase console** (project gadedly-2db3c):
   - Authentication → Get started → Sign-in method → enable **Email/Password**
   - Firestore Database → Create database → then Rules tab → paste `firestore.rules` → Publish
     (**Paste the new file again even if you published rules before.** This version adds shared `orders`, `bookings` and `notifications`.)
   - That's it — **no Storage and no billing plan needed.**
5. **Run:** `flutter run -d chrome` (or an Android device), then tap a demo account or create your own. The first signed-in launch uploads the catalogue to Firestore (`products`, `stores`, `people`, `designers`). If you ran the earlier version, the app upgrades the catalogue automatically to version 2.

Tests: `flutter test`

## Demo notes
- Card payments are **simulated** and clearly labelled — only the format is checked, nothing is charged.
- Order status is moved forward by the store and craftsman accounts — sign in as each demo account to walk an order through.
- Product images ship inside the app as assets; Firestore stores each product's image path. `AppImage` also accepts `https://` links, so an image can be swapped for any hosted URL just by editing the `image` field in Firestore.
- Roles are stored on the user's own profile so the demo works without a server. A real launch would set roles with Firebase Admin / custom claims and tighten the order and booking rules.
- Orders placed with older versions of the app were stored per user and don't appear in this version. Place a new order to try tracking.
