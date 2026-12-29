<div align="center">

<img src="bidlive/assets/images/app_logo.png" width="84" alt="BidLive gavel">

# BidLive

**Live auctions on Android and the web**

Browse lots, follow a countdown and see the leading bid change across devices. Sellers can schedule auctions and respond to offers. A separate web console gives administrators a view of listings and accounts.

[![Open web demo](https://img.shields.io/badge/Open_web_demo-7241C9?style=for-the-badge&logo=flutter&logoColor=white)](https://bidlive-backend.onrender.com/demo.html)
[![Download Android APK](https://img.shields.io/badge/Download_APK-v1.1.0-316B45?style=for-the-badge&logo=android&logoColor=white)](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.1.0/BidLive-1.1.0-android.apk)
[![Release notes](https://img.shields.io/badge/Release_notes-24292F?style=for-the-badge&logo=github&logoColor=white)](https://github.com/RahiqueAli/bidlive-app/releases/tag/v1.1.0)

[Try BidLive](#try-bidlive) · [Features](#features) · [Architecture](#architecture) · [Local setup](#local-setup) · [API](#api) · [Build and deploy](#build-and-deploy) · [Testing](#testing)

</div>

## New in v1.1.0

- **Explore the marketplace** from the welcome screen. Browse rotating featured lots, filter by category and compare two or three auctions side by side. A floating navigation bar keeps bidding, selling and alerts within reach.
- **Practice privately** with the live catalog. Demo bids, listings and watchlists stay on your device. Sign in to publish a listing or place a public bid.
- **Follow public bids** in **Alerts → Bid activity**. Each entry shows the lot, amount, time and the bidder’s registered display name. Personal alerts stay separate.
- **Switch between USD and INR** across listings, bid forms, offers, wallet amounts and transaction history. Light and dark themes follow your saved preference.
- **Fund a wallet** through hosted Stripe Checkout when the server is configured. Only a verified live payment can increase a real balance.

## Try BidLive

1. Open the [web demo](https://bidlive-backend.onrender.com/demo.html) or install the [Android APK](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.1.0/BidLive-1.1.0-android.apk).
2. The welcome screen offers **Sign in**, **Create account** and **Try Instant Demo**. A saved session opens Home directly.
3. Browse categories using the icon tiles. Featured auctions rotate every six seconds. Swipe through lots or tap the glowing dot to pause or resume.
4. Select **Inspect Lot** to check the current price, bid count, time remaining and item description.
5. Use **Compare** to evaluate two or three live lots, including watchlist items. Toggle **Differences only** to hide matching details.
6. Open **My Bids** to review activity or **Profile** to find the watchlist, wallet and sign-out button.

### Local demo and online accounts

**Try Instant Demo** shows the real catalog and live bid history. Public reads are anonymous. A higher practice bid changes only your local view, and the detail page shows the live price separately. The purple banner identifies the local marketplace. Bids, seller listings, photos and watchlists are saved in the current app installation or browser profile. People sharing that installation or profile share its demo. Clearing app data or site storage removes it. Signing out keeps the demo available locally and never uploads it.

For a shared auction, sign in with a registered account. Create a listing with **+** and select a start time. Active lots appear for other signed-in users on web and Android. Sellers see their own items under **My Auctions**. The server broadcasts listing and bid changes over WebSockets. Demo accounts can preview amounts without depositing or withdrawing money. Real top-ups require server-verified Stripe Checkout payments.

The original v1.0.0 APK used a shared demo identity. Upgrade both clients and the backend together. The new server rejects legacy demo tokens and returns HTTP 410 for the old demo endpoint. Existing database history is preserved.

<details>
<summary>Earlier Android screenshots from v1.0.0</summary>

<p align="center">
  <img width="30%" alt="BidLive sign-in screen with Try Instant Demo" src="https://github.com/user-attachments/assets/bb230be3-215b-4a41-b999-943f60313df9">
  <img width="30%" alt="Android home feed with a featured vehicle auction and current bid" src="https://github.com/user-attachments/assets/190257f3-4008-4de6-89b4-20cfdabbc899">
  <img width="30%" alt="Auction detail showing the photo, bid amount and countdown" src="https://github.com/user-attachments/assets/9c4cb303-9589-4f8a-b39f-607da0497f2d">
</p>
</details>

### Android release

| Property | v1.1.0 |
| --- | --- |
| Package | `com.bidlive.bidlive` · version `1.1.0+2` |
| Android | Minimum API 24 (Android 7.0) · target API 36 |
| Architectures | `arm64-v8a`, `armeabi-v7a` and `x86_64` in one APK |
| Download | [BidLive-1.1.0-android.apk](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.1.0/BidLive-1.1.0-android.apk) · 65.97 MiB |
| Integrity | [SHA256SUMS.txt](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.1.0/SHA256SUMS.txt) · [source at v1.1.0](https://github.com/RahiqueAli/bidlive-app/tree/v1.1.0) |

The v1.1.0 APK was compiled in release mode with the same Android debug certificate as v1.0.0. The package name is unchanged and the version code increased from 1 to 2, so Android should accept an in-place upgrade from that release. Use this build for evaluation. Store distribution requires a dedicated release key. The iOS project is included in the source tree, but this release covers Android and web.

The SHA-256 for this APK is `ae15e947734fdc1b2db941454afa5ffe39a3024e86d534d4c63bff3a9d7300db`. Compare it with the output of the command for your platform.

```sh
# Linux
sha256sum BidLive-1.1.0-android.apk
# macOS
shasum -a 256 BidLive-1.1.0-android.apk
# Windows PowerShell
Get-FileHash .\BidLive-1.1.0-android.apk -Algorithm SHA256
```

## Features

| Area | What you can do |
| --- | --- |
| Discovery | Search titles and descriptions, filter by category, inspect a lot and follow auctions on your watchlist. |
| Bidding | View bid history, choose a suggested increment, set an auto-bid ceiling or use Buy It Now when enabled. |
| Seller tools | Set a starting price, optional reserve, buy-now price, start time and deadline. Manage listings, cancel or restart auctions and respond to offers. |
| Alerts | **My alerts** keeps outbid, ending-soon and winner notices private. **Bid activity** shows the latest 50 public bids with the item, amount, local time and registered display name. Tap an entry to inspect the lot. Demo bids stay on the device. |
| Currency | Switch USD and INR from a lot, Home or Profile. Prices, bid history, offers, quick bids and listing forms use the selection. The rate is fixed at ₹84 per USD. Inputs are converted to USD and rounded to cents for storage. |
| Profile | Sign in with email or use the demo account. Google Sign-In needs OAuth configuration. Choose a theme and USD or INR display preferences. |
| Wallet | Review verified funds and transaction history in INR or USD. Only a matching live Stripe payment credits a real wallet. |
| Administration | Inspect auction statistics, manage listings, update user roles and view verified balances from a separate browser console. |

## Architecture

The Flutter app and admin console both communicate with the **TypeScript server in [bidlive_backend](bidlive_backend/)**. Render hosts the demo. The server stores auction data in PostgreSQL and serves the compiled Flutter web app from `public/`.

```mermaid
flowchart LR
    A[Flutter Android] -->|REST| API[Express on Render]
    B[Flutter Web] -->|REST| API
    C[Admin console] -->|REST| API
    API -->|Checkout sessions| P[Stripe]
    P -->|Signed webhooks| API
    API -->|pg| DB[(Neon PostgreSQL)]
    API -->|WebSocket events| A
    API -->|WebSocket events| B
    API -->|WebSocket events| C
    S[Auction scheduler] -->|Every 30 seconds| DB
    S -->|Status updates| API
```

### Software and libraries

| Layer | Technology | Role |
| --- | --- | --- |
| Client | Flutter, Dart, Material, Flutter Animate, Google Fonts | Shared Android and web screens, animations and themes |
| State and navigation | Riverpod, GoRouter | Session state, auction streams, routing and sign-in redirects |
| Networking | Dio, web_socket_channel | JSON requests, bearer tokens, live events and reconnects |
| Device services | Flutter Secure Storage, Shared Preferences, Image Picker, Flutter Local Notifications | Session storage, display preferences, photo selection and local alerts |
| API | Node.js, TypeScript, Express, ws | HTTP routes, the WebSocket server and scheduled jobs |
| Identity | bcryptjs, jsonwebtoken, google-auth-library, Google Sign-In | Password hashing, signed sessions and Google identity checks |
| Database | PostgreSQL, Neon, node-postgres (`pg`), pgcrypto | Auction records, transactions, row locks and UUIDs |
| Payments | Stripe Node SDK, hosted Checkout, URL Launcher | Payment sessions, signed webhooks and server-side verification |
| Tests | Flutter Test, Node test runner, PGlite | Widget and repository checks plus isolated wallet settlement tests |
| Admin | HTML, CSS, JavaScript modules, Fetch, WebSocket | Browser-based moderation and account management |
| Build and hosting | Flutter CLI, Android SDK, Gradle Kotlin DSL, Render | APK packaging, Flutter Web builds and hosting |

### What happens when someone bids?

1. The [Flutter bid rules](bidlive/lib/core/utils/bid_rules.dart) suggest increments of 5, 25, 50, 100 or 250 depending on the current price. At 120,000 the next suggested bid is 120,250.
2. The client posts the amount to `/auctions/:id/bids`. The [server](bidlive_backend/src/index.ts) locks the auction row in a transaction, checks the deadline and seller, and requires an amount above the current bid.
3. The server records the bid and checks the highest eligible competing auto-bid. In this version it can add one counterbid of one unit above the incoming amount. This differs from the suggested increments in the Flutter interface.
4. After committing, the server broadcasts `bid_placed`. The [auction repository](bidlive/lib/data/repositories/auction_repository_impl.dart) refreshes the relevant data and Riverpod updates the screens.

The scheduler checks every 30 seconds for auctions to start or close. It also sends ending-soon alerts within the last 30 minutes. The countdown is displayed locally, so a status change may appear shortly after the timer reaches zero.

### Repository guide

| Path | Contents |
| --- | --- |
| [bidlive/lib](bidlive/lib/) | Flutter entry point, routing, services, domain models, repositories, providers and screens |
| [bidlive/test](bidlive/test/) | Flutter widget, demo isolation, public bid activity and wallet tests |
| [bidlive_backend/src](bidlive_backend/src/) | Express routes, WebSocket events, authentication and PostgreSQL connection pool |
| [bidlive_backend/test](bidlive_backend/test/) | Wallet verification and duplicate-credit tests |
| [bidlive_backend/schema.sql](bidlive_backend/schema.sql) | Base tables and indexes for users, auctions, bids, auto-bids, watchlists, notifications, comments, offers and transactions |
| [bidlive_backend/public](bidlive_backend/public/) | Generated Flutter Web files served by Express |
| [bidlive_admin](bidlive_admin/) | Standalone web console with its own API and WebSocket settings |
| [bidlive/functions](bidlive/functions/) | Earlier Firebase Cloud Functions implementation, including Firestore triggers, scheduled jobs and Stripe-related functions |
| [bidlive_scaffold](bidlive_scaffold/) | Original Flutter starter project |

Firebase packages, rules and Android configuration remain in the repository. The current Flutter repositories and admin console use the Render API. The Firebase functions have a separate data model and deployment process. The [migration script](bidlive_backend/scripts/migrate_firebase_to_neon.js) is for moving existing data and is unnecessary for a fresh installation.

## Local setup

Use the hosted demo for a quick walkthrough. For development, create a separate database so your test bids and listings stay local. The commands below use a POSIX shell. In PowerShell, use `Copy-Item` in place of `cp` and `$env:DATABASE_URL` in place of `$DATABASE_URL`.

### 1. Get the source and tools

```sh
git clone https://github.com/RahiqueAli/bidlive-app.git
cd bidlive-app
flutter doctor -v
node --version
npm --version
```

The Android client was built with Flutter 3.41.9 and Dart 3.11.5. The [lockfile](bidlive/pubspec.lock) requires Dart 3.11 or newer within Dart 3. Use Android Studio with SDK 36 and a JDK compatible with the project's Java 17 target for Android builds. The server checks used Node.js 24. For a self-hosted database, install PostgreSQL with `psql` and the `pgcrypto` extension available, or provision a development database on Neon.

### 2. Start the API

```sh
cd bidlive_backend
npm ci
cp .env.example .env
```

Edit `bidlive_backend/.env`. Keep private values on the server and out of Git.

| Variable | Purpose |
| --- | --- |
| `DATABASE_URL` | PostgreSQL connection string for your development database. Use a hostname of `localhost` for the server's local non-TLS configuration. |
| `JWT_SECRET` | A private, randomly generated signing secret. Set a unique value in each environment. |
| `PORT` | HTTP and WebSocket port. Defaults to `3000`. |
| `PUBLIC_API_URL` | Origin sent to Flutter Web. Set `http://localhost:3000` for local HTTP or your HTTPS origin when deployed. Omit the trailing slash. |
| `GOOGLE_CLIENT_ID` | OAuth client ID for Google identity verification when using your own Google project. |
| `STRIPE_SECRET_KEY` | Server only. Live Stripe key for hosted Checkout. Leave unset to disable payments. |
| `STRIPE_WEBHOOK_SECRET` | Server only. Signing secret for the live webhook endpoint. |

#### Wallet verification

The old simulated balances remain in `users.wallet_balance` for reconciliation. New and existing accounts start with zero in `verified_balance`. Only the verified balance can be spent. Older clients cannot top up through `/wallet/top-up`, and manual balance edits and withdrawals are disabled. Deploy the backend and its schema changes before distributing the updated client.

Use an HTTPS `PUBLIC_API_URL` and a private `JWT_SECRET`. Configure [Stripe Checkout fulfillment](https://docs.stripe.com/checkout/fulfillment) with the live webhook `/wallet/stripe/webhook` for `checkout.session.completed` and `checkout.session.async_payment_succeeded`. Keep secret keys out of Flutter assets. Check that the account supports the intended wallet use and charge currencies before enabling payments.

Checkout accepts USD 1–10,000 or the INR equivalent at ₹84 per dollar. The review shows the exact charge after rounding to a US cent. Opening checkout or returning to the app does not credit funds. The webhook and authenticated status check retrieve the session from Stripe, match the user, currency and amount against the stored order, and record a live paid session once. Refresh the wallet after returning from checkout. If a payment is pending, check its status before attempting another payment.

Run `npm run test:wallet` in `bidlive_backend` for isolated verification tests. They use synthetic session data and an in-memory database. No real card is charged. Refund handling, disputes and seller payouts are outside this implementation.

#### Initialize the database

Initialize the empty database with [schema.sql](bidlive_backend/schema.sql). The server's startup adjustments assume that the base tables already exist. The following `psql` command reads the connection string from the shell, so set `DATABASE_URL` in that terminal as well as in the server file.

```sh
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f schema.sql
npm run build
npm start
```

For development, `npm run dev` runs TypeScript directly. Open [localhost:3000/health](http://localhost:3000/health) and check for `{"ok":true,"db":"connected"}`. Open [localhost:3000/demo.html](http://localhost:3000/demo.html) to use the bundled web build. A new database starts with no lots.

### 3. Run Flutter from source

From the repository root, open a second terminal.

```sh
cd bidlive
cp .env.example .env
flutter pub get
flutter devices
```

The example points at the shared Render demo. For local development, edit `bidlive/.env` before launching. Flutter bundles this file with the app, so use only public values.

| Target | `API_BASE_URL` | `WS_URL` |
| --- | --- | --- |
| Local Flutter Web | `http://localhost:3000` | `ws://localhost:3000` |
| Android emulator with a local server | `http://10.0.2.2:3000` | `ws://10.0.2.2:3000` |
| Hosted demo | `https://bidlive-backend.onrender.com` | `wss://bidlive-backend.onrender.com` |

Use a reachable HTTPS and WSS endpoint for a physical phone or if the Android environment blocks cleartext HTTP. Keep `STRIPE_PUBLISHABLE_KEY` empty for this walkthrough. Restart Flutter after changing the file.

```sh
flutter run -d chrome
# Or use the Android device ID shown by flutter devices
flutter run -d DEVICE_ID
```

When Express serves the compiled web client, it supplies `/assets/.env` at runtime using `PUBLIC_API_URL`. It derives the WebSocket scheme from that origin. A standalone Flutter build reads the packaged client settings.

### 4. Run the admin console

Change `API_BASE_URL` and `WS_URL` in [bidlive_admin/app.js](bidlive_admin/app.js) to your development server before managing test data. From the repository root, serve the static files with Python 3.

```sh
python -m http.server 8080 --bind 127.0.0.1 --directory bidlive_admin
```

Open [localhost:8080](http://localhost:8080) and sign in with an account provisioned with the `admin` role in your own development database. Ordinary registrations receive the `user` role. Sign in again after role changes to refresh the session.

## API

HTTP routes start at the server origin. The [Dio client](bidlive/lib/core/services/api_client.dart) sends `Authorization: Bearer <token>` for signed-in requests. The [server](bidlive_backend/src/auth.ts) issues seven-day JWTs. Full request and response handling lives in [src/index.ts](bidlive_backend/src/index.ts).

| Area | Representative routes |
| --- | --- |
| Health and sessions | `GET /health` · `POST /auth/register` · `POST /auth/login` · `POST /auth/google` · `GET /auth/me` |
| Discovery | `GET /auctions?status=live` · `GET /auctions/:id` · `GET /auctions/:id/bids` |
| Listings | `POST /auctions` · `PATCH /auctions/:id` · `POST /auctions/:id/cancel` · `POST /auctions/:id/restart` |
| Bidding | `POST /auctions/:id/bids` · `POST /auctions/:id/auto-bid` · `POST /auctions/:id/buy-now` |
| Conversations | `GET` or `POST` on `/auctions/:id/comments` and `/auctions/:id/offers` |
| Public activity | `GET /bid-activity` returns the latest 50 public bids with display names |
| Personal activity | `GET /watchlist` · `GET /users/me/bid-auctions` · `GET /notifications` · `GET /transactions` |
| Wallet | `POST /wallet/checkout` · `GET /wallet/checkout/:id` · `POST /wallet/stripe/webhook` · `GET /transactions` |
| Admin | `GET /admin/users` · `PATCH /admin/users/:id/role` |

Combine `status`, `category`, `seller_id` and `q` to filter the feed. For example, this read-only request searches live listings for a watch.

```sh
curl 'http://localhost:3000/auctions?status=live&q=watch'
```

The [WebSocket client](bidlive/lib/core/services/ws_service.dart) connects at the same host and port. Messages contain `event` and `payload`. The server emits `connected`, `auction_created`, `auction_updated`, `auction_deleted`, `auction_ended`, `bid_placed`, `comment_added`, `offer_created` and `offer_updated`. After a disconnect the client schedules a reconnect after five seconds.

## Build and deploy

Run these commands from `bidlive/` after creating the client configuration.

```sh
flutter build apk --release
flutter build web --release --no-web-resources-cdn
```

- **Android** produces `build/app/outputs/flutter-apk/app-release.apk`. Review [Gradle signing](bidlive/android/app/build.gradle.kts) and configure a dedicated release key before store distribution.
- **Web** produces `build/web/`. Copy its contents except `assets/.env` into `bidlive_backend/public/` when updating the bundled web client. Keep private server configuration outside that directory.
- **Render** uses `bidlive_backend` as the service root. Use `npm ci --include=dev && npm run build` as the build command, `npm start` as the start command and `/health` as the health check path. Apply the SQL schema to the target database first.
- **Live updates** use an in-process scheduler and a list of connected sockets. Keep one server instance for the demo. Multiple instances would need coordinated jobs and shared event delivery.

## Testing

```sh
# From the repository root
node --check bidlive_admin/app.js
cd bidlive_backend
npm run test:wallet
cd ../bidlive
flutter analyze
flutter test --concurrency=1
# Optional read-only check against the hosted catalog
flutter test test/live_demo_readonly_test.dart --dart-define=BIDLIVE_READONLY_URL=https://bidlive-backend.onrender.com
```

### Release checks for v1.1.0

| Check | Coverage |
| --- | --- |
| Flutter | 15 tests covering navigation, themes, auction cards, comparison, demo isolation, public activity and the wallet. The optional live check reads the catalog and places a practice bid locally. |
| Backend | TypeScript compilation and three isolated wallet tests using PGlite. Test sessions cover unpaid or mismatched payments and duplicate settlement. |
| Admin | JavaScript syntax check with Node.js. |
| Builds | Flutter Web release bundled with Express and universal Android release APK. The APK signature, package name, version and supported architectures were verified with Android SDK Build Tools. |

To manually test live updates, use two different accounts on a development database. Create a lot with one account, place a higher bid from the other and check that the first session updates without a page refresh. Test isolation with `flutter test test/local_market_test.dart`. Bid in a demo, switch to a real account and check that the sample bid and listing are absent. Reopen the demo on the original installation to see its saved activity.

### Known limitations

- The app uses a fixed display rate of ₹84 per USD. The rate does not track foreign exchange markets.
- The client suggests tiered bid increments. The server accepts bids above the current price and can counter by a single unit. Check reserve-price behavior before running auctions with binding sales.
- Listing photos are stored as data URLs with a 2 MB combined input limit per listing. Browser storage quotas apply to demo data. Move online photos to object storage before scaling up the catalog.
- Password reset email is disabled in the current [authentication repository](bidlive/lib/data/repositories/auth_repository_impl.dart).
- Live wallet funding requires Stripe configuration. Withdrawals and seller payouts remain disabled. Real payments, Google sign-in, physical devices and iOS were outside the release checks.

## Author

**[Abdur Rahique Ali](https://github.com/RahiqueAli)**

B.Tech CSE, Institute of Engineering and Management, New Town
