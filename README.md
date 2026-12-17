<p align="center">
  <img src="admin/web/legal-assets/eko-okur-logo.png" alt="Eko Okur logo: a tree growing out of an open book" width="140">
</p>

<h1 align="center">Eko Okur</h1>

<p align="center">
  A mobile app that turns reading books and everyday environmental habits into a shared, rewarding game.<br>
  Built with Flutter, TypeScript and Firebase.
</p>

**Project status:** closed testing on Android. The app has not been released on any store. The iOS project is included but has not been built or tested yet.

## Contents

- [About the project](#about-the-project)
- [Screenshots](#screenshots)
- [Key features](#key-features)
- [Technology stack](#technology-stack)
- [Architecture](#architecture)
- [Security approach](#security-approach)
- [Testing](#testing)
- [Getting started](#getting-started)
- [Documentation](#documentation)
- [Developer and contact](#developer-and-contact)
- [License](#license)

## About the project

*Eko Okur* combines the Turkish words for "eco" and "reader". The app encourages two habits that are easy to start and hard to keep: reading regularly and making small environmentally friendly choices.

Both suffer from the same problem. Progress is slow, mostly invisible and rarely shared with anyone. Eko Okur makes each small step count: finishing a book, walking instead of driving or completing a quiz earns XP. That XP feeds quests, streaks, badges and leaderboards, and can be spent on environmentally themed rewards.

Because XP can be exchanged for rewards, the numbers have to be trustworthy. Much of the engineering work follows from that requirement: the server makes every decision that affects a score or a balance, and the app only displays the result.

## Screenshots

Captured from the real app running on the local Firebase emulators. All names, books and scores are sample data.

| Home | Book journal | Environmental impact |
|:---:|:---:|:---:|
| <img src="repository-assets/screenshots/home.png" width="240" alt="Home screen with the XP balance, estimated environmental impact and daily quests"> | <img src="repository-assets/screenshots/books.png" width="240" alt="Book journal with approved books and one awaiting approval"> | <img src="repository-assets/screenshots/eco-impact.png" width="240" alt="Environmental impact screen with the activities that can be logged today"> |

| Quiz | Waste Hunter | Leaderboard |
|:---:|:---:|:---:|
| <img src="repository-assets/screenshots/quiz.png" width="240" alt="Quiz question with four options, one of them selected"> | <img src="repository-assets/screenshots/waste-hunter.png" width="240" alt="Waste Hunter game with falling items and four recycling bins"> | <img src="repository-assets/screenshots/leaderboard.png" width="240" alt="Weekly leaderboard"> |

| Reward market | Profile | Dark theme |
|:---:|:---:|:---:|
| <img src="repository-assets/screenshots/market.png" width="240" alt="Reward market with the spendable XP balance and available rewards"> | <img src="repository-assets/screenshots/profile.png" width="240" alt="Profile screen with statistics and account options"> | <img src="repository-assets/screenshots/home-dark.png" width="240" alt="Home screen in the dark theme"> |

The [admin panel](#admin-panel) is shown further down.

## Key features

### Mobile app

| Area | What it does |
|---|---|
| **Book journal** | Users submit finished books with a short review. An administrator approves each submission before it earns XP. Duplicate books are detected even when the spacing or punctuation differs. |
| **Environmental activities** | Users log walking, cycling, public transport, recycling, avoiding plastic bags, and saving water or electricity. Trips also show an estimated CO₂e saving compared with driving. |
| **Quizzes** | Ten-question rounds in three categories: environment, literature and general knowledge. |
| **Waste Hunter** | A 60-second drag-and-drop game about sorting waste into the right recycling bin. |
| **Friend duels** | Two friends answer the same ten questions separately. Invitations expire after 24 hours, and the opponent's score stays hidden until the duel is complete. |
| **Progress** | Daily and weekly quests, streaks, five badges, and weekly, all-time and friends leaderboards. |
| **Reward market** | XP can be exchanged for rewards. Users can follow each order, and XP is refunded if an order is rejected. |
| **Social and safety** | Friend requests, user search, blocking and reporting. |
| **Account** | Email verification, 25 avatars, versioned consent records and in-app account deletion. |
| **Experience** | Turkish and English interface, light and dark themes, shareable image cards, and a shortcut that searches for nearby libraries in Google Maps. |

### Admin panel

A separate Flutter Web application, with a Turkish interface, for the people who run the platform:

- Review book submissions, reward orders and user reports
- Manage quiz questions and rewards in Turkish and English
- Receive reward order notifications in real time
- Inspect a user's XP history and manage accounts and administrator roles
- Review an audit log of sensitive actions, such as viewing a user's email address

**Book submissions waiting for review**

<img src="repository-assets/screenshots/admin-book-reviews.png" width="760" alt="Admin panel: book submissions with approve and reject buttons">

**Pending reward orders**

<img src="repository-assets/screenshots/admin-reward-orders.png" width="760" alt="Admin panel: pending reward orders">

## Technology stack

| Layer | Technologies |
|---|---|
| Mobile app | Flutter, Dart, Provider, Flutter localization (ARB) |
| Admin panel | Flutter Web |
| Backend | Cloud Functions for Firebase (2nd gen), TypeScript in strict mode, Node.js 22 |
| Data and identity | Cloud Firestore, Firebase Authentication, Cloud Storage |
| Access control | Firestore and Storage Security Rules, custom claims |
| Testing | `flutter_test`, Node.js test runner, Firebase Emulator Suite, `@firebase/rules-unit-testing` |
| Tooling | PowerShell, Bash, Node.js and Python scripts |

## Architecture

```mermaid
flowchart TB
    app["Mobile app<br/>Flutter"]
    admin["Admin panel<br/>Flutter Web"]
    auth["Firebase Authentication"]
    rules{{"Firestore Security Rules"}}
    functions["Cloud Functions<br/>52 callable functions, TypeScript"]
    db[("Cloud Firestore")]
    storage[("Cloud Storage<br/>reward delivery proofs")]

    app -->|sign in| auth
    admin -->|sign in| auth
    app -->|read| rules
    admin -->|read, manage content| rules
    rules --> db
    app -->|actions| functions
    admin -->|actions| functions
    functions -->|transactions| db
    functions --> storage
    functions -->|roles, account deletion| auth
```

The mobile app reads the data it is allowed to see directly from Firestore, but it cannot write to Firestore at all. Every action, such as submitting a book, finishing a quiz or ordering a reward, goes through a callable Cloud Function. Administrators can edit quiz questions, rewards and configuration directly; the security rules validate the content of quiz questions and rewards.

### Backend design

- **One transaction per XP action.** XP, quests, badges, counters and the public profile are updated together, or not at all.
- **Safe retries.** Book, activity and reward requests carry a request ID. If the network drops and the app retries, the server returns the original result instead of applying the action twice.
- **Server-side sessions.** Quiz, game and duel sessions are created, timed and scored on the server.
- **An XP ledger.** Each XP change is recorded with its source, so a balance can be explained and XP can be withdrawn if an approved book is later removed.
- **Period keys instead of reset jobs.** Daily and weekly progress is stored under date-based keys in Turkey time, so nothing has to be reset at midnight.
- **Pure business rules.** Scoring, streaks, quests and duel outcomes are plain functions with no Firebase dependency, which makes them easy to unit test.

### Repository layout

```text
app/                            Mobile app
admin/                          Admin panel
functions/
  src/callable/                 Functions called by the clients
  src/lib/                      Business rules, transactions, access control
  scripts/                      Seed data and administration scripts
  test/                         Unit and integration tests
scripts/                        Development, test, build and release checks
docs/                           Firebase setup and release guides
firestore.rules, storage.rules  Security rules
```

## Security approach

- **The client is not trusted.** The app never decides how much XP is awarded. Waste Hunter results are recalculated from individual moves, and impossible timing, repeated items or unrealistic speed are rejected.
- **Quiz answers stay on the server.** Only administrators can read the question collection. A player sees the correct answers only after submitting the quiz.
- **Least-privilege access.** Private data is readable only by its owner and administrators. Cloud Storage is closed to all direct client access, including administrators; delivery proofs are available only through administrator functions, and each view is logged.
- **Administrator rights are checked twice.** Holding an administrator token is not enough: functions also check the current account, and Firestore rules check a server-managed role record. Revoked access therefore stops working without waiting for the token to expire.
- **Abuse limits.** There are daily XP caps and rate limits on starting quizzes, games and duels. Ordering a reward also requires a verified email address and a minimum account age.
- **Privacy.** Email addresses are not stored in user profiles. An administrator must give a reason to view one, and the access is logged. Account deletion requires a recent sign-in, removes the user's personal records, and de-identifies shared or accounting records that have to be kept.
- **Guarded releases.** During closed testing, only approved accounts can use the live backend. Deployment stops if the legal and configuration checks do not pass.

Firebase App Check is integrated but is switched off by default.

### What is not in this repository

This is a cleaned copy of the project, prepared for sharing. It contains no real Firebase configuration, credentials, signing keys or user data. Project identifiers and the support address are placeholders, and the live quiz questions have been replaced with 36 sample questions. Some code comments refer to internal documents that are not included.

## Testing

Last verified on 17 December 2026 from a fresh clone of commit `99e05c9`, using the placeholder configuration and the local Firebase emulators:

| Test suite | Scope | Passed |
|---|---|---:|
| Mobile app | Logic, screens, localization, themes, error handling | 507 / 507 |
| Admin panel | Forms, moderation, roles, privacy, responsive layout | 168 / 168 |
| Backend unit tests | Business rules, scoring, configuration, release checks | 270 / 270 |
| Backend integration tests | End-to-end flows, concurrency, Firestore and Storage rules | 246 / 246 |
| Production-like settings | Integration checks without test-only relaxations | 7 / 7 |

Integration tests run in an isolated emulator environment with its own ports and temporary files, so they do not touch development data or a live project.

These results do not cover a live Firebase project, a signed release build or iOS. There is no hosted CI pipeline yet, so the tests are run locally.

## Getting started

The app runs on the Firebase Local Emulator Suite. You do not need a Firebase account, a billing card or a real project.

### Prerequisites

The helper scripts are written for Windows 11.

| Tool | Version |
|---|---|
| Flutter SDK | Current stable (last tested with 3.47.9) |
| Node.js | 22 LTS |
| JDK | 21 |
| Android Studio | Current version, with the Android SDK and an emulator |
| Firebase CLI | `npm install -g firebase-tools` |
| Git for Windows | Provides Git Bash, which the integration tests use |

### 1. Clone and install

```powershell
git clone https://github.com/emirhankanboz/eko-okur.git
cd eko-okur

node scripts\init-firebase-config.js
npm --prefix functions ci
npm --prefix functions run build
cd app; flutter pub get; cd ..
cd admin; flutter pub get; cd ..
```

The `init-firebase-config.js` step is required. It creates local configuration files from the included examples, does not connect to the network and never overwrites existing configuration files. The generated Android file points to the emulator's demo project, not to a real one.

### 2. Start the emulators

```powershell
powershell -ExecutionPolicy Bypass -File scripts\start-emulators.ps1
```

Keep this terminal open. The emulator dashboard is available at `http://localhost:4000`. The emulators listen on all network interfaces so that a physical phone can connect; use them only on a network you trust.

### 3. Load sample data and run the app

In a second terminal, with an Android emulator running:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\seed-emulator.ps1
powershell -ExecutionPolicy Bypass -File scripts\run-app-emulator.ps1
```

To run the app in Chrome instead, add `-Device chrome` to the second command. For a physical phone, add `-HostIp <your computer's local IP address>`. The emulator does not send real emails; verification links appear in the first terminal.

### 4. Open the admin panel

Register an account in the app first, then give it administrator rights in the emulator:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\seed-emulator.ps1 -AdminEmail "<registered email>"
powershell -ExecutionPolicy Bypass -File scripts\run-admin-emulator.ps1
```

### 5. Run the tests

```powershell
npm --prefix functions run test:unit
npm --prefix functions run test:emulator
cd app; flutter analyze; flutter test; cd ..
cd admin; flutter analyze; flutter test; cd ..
```

Run the emulator tests on their own rather than alongside a Flutter build; heavy load can cause timeouts.

To connect your own Firebase project, follow [`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md).

## Documentation

The detailed documents are written in Turkish. They record how the project evolved, so where they differ from the code, the code is correct.

| Document | Contents |
|---|---|
| [`ARCHITECTURE.md`](ARCHITECTURE.md) | Data model and system flows |
| [`DECISIONS.md`](DECISIONS.md) | Technical decisions and their reasons |
| [`PROJECT_SPEC.md`](PROJECT_SPEC.md) | Product rules |
| [`DUEL_MANUAL_TEST_GUIDE.md`](DUEL_MANUAL_TEST_GUIDE.md) | Manual test steps for friend duels |
| [`docs/FIREBASE_SETUP.md`](docs/FIREBASE_SETUP.md) | Connecting your own Firebase project |
| [`docs/ANDROID_RELEASE.md`](docs/ANDROID_RELEASE.md), [`docs/IOS_RELEASE.md`](docs/IOS_RELEASE.md) | Release preparation |
| [`ASSETS.md`](ASSETS.md) | Sources and status of images and fonts |

The legal texts under `docs/legal/terms/` and `admin/web/` are drafts and are not in force.

## Developer and contact

Developed by **emirhankanboz**.

- GitHub: [github.com/emirhankanboz](https://github.com/emirhankanboz)
- Questions and feedback: [open an issue](https://github.com/emirhankanboz/eko-okur/issues)

Please do not include personal data or security-sensitive details in an issue.

## License

**© 2026 Eko Okur. All Rights Reserved. / Tüm hakları saklıdır.**

This project is **not open source**. The source code is available for viewing only. No permission is granted to use, copy, modify, distribute or commercially exploit any part of it, including the code, design, texts, logo and avatars, without prior written permission from the project owner. The rights that GitHub's Terms of Service grant to users on the platform, such as viewing and forking, are the only exception.

Third-party components, including fonts and packages, remain subject to their own licenses. See [`ASSETS.md`](ASSETS.md) for details.
