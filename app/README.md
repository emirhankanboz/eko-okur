# Eko Okur mobile app

The Flutter app that readers use. It shows data from Firestore and sends every action to Cloud Functions; it does not write to Firestore itself.

For an overview of the project, screenshots, setup steps and the license, see the [main README](../README.md).

## Structure

| Path | Contents |
|---|---|
| `lib/core/` | Environment selection, Firebase setup, theme, language and shared widgets |
| `lib/features/` | Screens, grouped by feature |
| `lib/services/` | Firestore queries, session state and the leaderboard cache |
| `lib/l10n/` | Turkish and English texts |
| `assets/` | Avatars, branding, flags and fonts; sources are listed in [`ASSETS.md`](../ASSETS.md) |
| `test/` | Unit and widget tests |

## Run and test

Complete the setup in the main README first, then run these commands from the repository root:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\run-app-emulator.ps1
cd app; flutter analyze; flutter test; cd ..
```

A debug build connects to the local Firebase emulators. It refuses to connect to a live project unless that is enabled explicitly; see [`lib/core/env.dart`](lib/core/env.dart).
