<div align="center">

<img src="bidlive/assets/images/app_logo.png" width="84" alt="BidLive gavel">

# BidLive

**Live auctions on Android and the web**

Browse lots, follow a countdown and see the leading bid change across devices. Sellers can schedule auctions and respond to offers. A separate web console gives administrators a view of listings and accounts.

[![Open web demo](https://img.shields.io/badge/Open_web_demo-7241C9?style=for-the-badge&logo=flutter&logoColor=white)](https://bidlive-backend.onrender.com/demo.html)
[![Download Android APK](https://img.shields.io/badge/Download_APK-v1.0.0-316B45?style=for-the-badge&logo=android&logoColor=white)](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.0.0/BidLive-1.0.0-android.apk)
[![Release notes](https://img.shields.io/badge/Release_notes-24292F?style=for-the-badge&logo=github&logoColor=white)](https://github.com/RahiqueAli/bidlive-app/releases/tag/v1.0.0)

[Try BidLive](#try-bidlive) · [Features](#features) · [Architecture](#architecture) · [Local setup](#local-setup) · [API](#api) · [Build and deploy](#build-and-deploy) · [Testing](#testing)

</div>

## Try BidLive

1. Open the [web demo](https://bidlive-backend.onrender.com/demo.html) or install the [Android demo APK](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.0.0/BidLive-1.0.0-android.apk).
2. Choose **Try Instant Demo**. The home page shows a featured lot, auction counts, search and category filters.
3. Select **Inspect Lot** to check the current price, bid count, time remaining and item description.
4. Open **My Bids** to review activity or **Profile** to find the watchlist, wallet and sign-out button.

> **Shared demo** · Everyone using Instant Demo signs into the same bidder account. Changes can be visible to other visitors. Use sample data only. Wallet credits and withdrawals are simulated.

<p align="center">
  <img width="30%" alt="BidLive sign-in screen with Try Instant Demo" src="https://github.com/user-attachments/assets/bb230be3-215b-4a41-b999-943f60313df9">
  <img width="30%" alt="Android home feed with a featured vehicle auction and current bid" src="https://github.com/user-attachments/assets/190257f3-4008-4de6-89b4-20cfdabbc899">
  <img width="30%" alt="Auction detail showing the photo, bid amount and countdown" src="https://github.com/user-attachments/assets/9c4cb303-9589-4f8a-b39f-607da0497f2d">
</p>

### Android release

| Property | v1.0.0 |
| --- | --- |
| Package | `com.bidlive.bidlive` · version `1.0.0+1` |
| Android | Minimum API 24 (Android 7.0) · target API 36 |
| Architectures | `arm64-v8a`, `armeabi-v7a` and `x86_64` in one APK |
| Download | [BidLive-1.0.0-android.apk](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.0.0/BidLive-1.0.0-android.apk) · 63.58 MiB |
| Integrity | [SHA256SUMS.txt](https://github.com/RahiqueAli/bidlive-app/releases/download/v1.0.0/SHA256SUMS.txt) · [source at v1.0.0](https://github.com/RahiqueAli/bidlive-app/tree/v1.0.0) |

The APK was compiled in release mode with the Android debug certificate. Use it for evaluation. A build signed with a different key may require a fresh installation. The iOS project is included in the source tree, but this release covers Android and web.

To check your download, compare the SHA-256 value in the linked checksum file with the output of one of these commands.

```sh
# Linux
sha256sum BidLive-1.0.0-android.apk
# macOS
shasum -a 256 BidLive-1.0.0-android.apk
# Windows PowerShell
Get-FileHash .\BidLive-1.0.0-android.apk -Algorithm SHA256
```

## Features

| Area | What you can do |
| --- | --- |
| Discovery | Search titles and descriptions, filter by category, inspect a lot and follow auctions on your watchlist. |
| Bidding | View bid history, choose a suggested increment, set an auto-bid ceiling or use Buy It Now when enabled. |
| Seller tools | Set a starting price, optional reserve, buy-now price, start time and deadline. Manage listings, cancel or restart auctions and respond to offers. |
| Activity | Follow bids, read comments, track offers and review outbid, ending-soon and winner notifications. |
| Profile | Sign in with email or use the demo account. Google Sign-In needs OAuth configuration. Choose a theme and USD or INR display preferences. |
| Wallet | Review the demo balance and transaction history. The Express routes record balance changes and purchases without processing card payments. |
| Administration | Inspect auction statistics, manage listings, update user roles and adjust demo balances from a separate browser console. |

## Architecture

The Flutter app and admin console both communicate with the **TypeScript server in [bidlive_backend](bidlive_backend/)**. Render hosts the demo. The server stores auction data in PostgreSQL and serves the compiled Flutter web app from `public/`.

```mermaid
flowchart LR
    A[Flutter Android] -->|REST| API[Express on Render]
    B[Flutter Web] -->|REST| API
    C[Admin console] -->|REST| API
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
| [bidlive/test](bidlive/test/) | Flutter widget smoke test |
| [bidlive_backend/src](bidlive_backend/src/) | Express routes, WebSocket events, authentication and PostgreSQL connection pool |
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

The Android demo was built with Flutter 3.41.9 and Dart 3.11.5. The [lockfile](bidlive/pubspec.lock) requires Dart 3.11 or newer within Dart 3. Use Android Studio with SDK 36 and a JDK compatible with the project's Java 17 target for Android builds. The server checks used Node.js 24. For a self-hosted database, install PostgreSQL with `psql` and the `pgcrypto` extension available, or provision a development database on Neon.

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
| `STRIPE_PUBLISHABLE_KEY` | Optional public client setting. Leave empty for the demo wallet. |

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
| Health and sessions | `GET /health` · `POST /auth/register` · `POST /auth/login` · `POST /auth/google` · `POST /auth/demo` · `GET /auth/me` |
| Discovery | `GET /auctions?status=live` · `GET /auctions/:id` · `GET /auctions/:id/bids` |
| Listings | `POST /auctions` · `PATCH /auctions/:id` · `POST /auctions/:id/cancel` · `POST /auctions/:id/restart` |
| Bidding | `POST /auctions/:id/bids` · `POST /auctions/:id/auto-bid` · `POST /auctions/:id/buy-now` |
| Conversations | `GET` or `POST` on `/auctions/:id/comments` and `/auctions/:id/offers` |
| Personal activity | `GET /watchlist` · `GET /users/me/bid-auctions` · `GET /notifications` · `GET /transactions` |
| Demo wallet | `POST /wallet/top-up` · `POST /wallet/withdraw` |
| Admin | `GET /admin/users` · `PATCH /admin/users/:id/role` · `PATCH /admin/users/:id/balance` |

Combine `status`, `category`, `seller_id` and `q` to filter the feed. For example, this read-only request searches live listings for a watch.

```sh
curl 'http://localhost:3000/auctions?status=live&q=watch'
```

The [WebSocket client](bidlive/lib/core/services/ws_service.dart) connects at the same host and port. Messages contain `event` and `payload`. The server emits `connected`, `auction_created`, `auction_updated`, `auction_deleted`, `auction_ended`, `bid_placed`, `comment_added`, `offer_created` and `offer_updated`. After a disconnect the client schedules a reconnect after five seconds.

## Build and deploy

Run these commands from `bidlive/` after creating the client configuration.

```sh
flutter build apk --release
flutter build web --release
```

- **Android** produces `build/app/outputs/flutter-apk/app-release.apk`. Review [Gradle signing](bidlive/android/app/build.gradle.kts) and configure a dedicated release key before store distribution.
- **Web** produces `build/web/`. Copy its contents into `bidlive_backend/public/` when updating the bundled web client. Keep private server configuration outside that directory.
- **Render** uses `bidlive_backend` as the service root. Use `npm ci --include=dev && npm run build` as the build command, `npm start` as the start command and `/health` as the health check path. Apply the SQL schema to the target database first.
- **Live updates** use an in-process scheduler and a list of connected sockets. Keep one server instance for the demo. Multiple instances would need coordinated jobs and shared event delivery.

## Testing

```sh
# From the repository root
node --check bidlive_admin/app.js
cd bidlive_backend
npx tsc --noEmit
cd ../bidlive
flutter analyze
flutter test
```

### What was checked for v1.0.0

| Check | Result |
| --- | --- |
| Web demo and Android emulator | Instant Demo opened the feed with 22 live lots at test time. Inspect Lot loaded the featured item, price and countdown on both platforms. |
| Android artifact | Verified APK signature, version, supported architectures and the SHA-256 of the public download. |
| Backend and admin | TypeScript compilation checks and JavaScript syntax checks passed. |
| Isolated API walkthrough | 24 HTTP checks passed against an in-memory PostgreSQL database using PGlite. They covered registration, login, watchlists, bidding, auto-bidding, outbid alerts, comments, offers, demo wallet records, Buy Now and access checks. WebSocket events were also observed. |
| Flutter checks | The signed-out widget test reported a 43-pixel overflow in the sign-up prompt. Static analysis also reported issues. |

The API walkthrough was a separate release check. The repository's Flutter test command runs the checked-in widget tests. To manually test live updates, use two different accounts on a development database. Create a lot with one account, place a higher bid from the other and check that the first session updates without a page refresh. Two Instant Demo sessions share the same identity.

### Known limitations

- Some controls and prices wrap or clip on narrow displays. The Android walkthrough succeeded on a 3.5 GB emulator after Android closed the app under memory pressure on a 2 GB emulator.
- The listing form selects photos, but the current repository sends existing image URLs. Uploading the selected files to persistent storage is unfinished.
- Password reset email is disabled in the current [authentication repository](bidlive/lib/data/repositories/auth_repository_impl.dart).
- The current wallet records demo transactions. Payment settlement, refunds and real withdrawals require additional integration. Real payments, Google sign-in, physical devices and iOS were outside the release checks.

## Author

**[Abdur Rahique Ali](https://github.com/RahiqueAli)**

B.Tech CSE, Institute of Engineering and Management, New Town
