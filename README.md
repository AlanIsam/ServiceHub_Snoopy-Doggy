![Flutter CI](https://github.com/AlanIsam/ServiceHub_Snoopy-Doggy/actions/workflows/ci.yml/badge.svg)

# ServiceHub – User Profile & Services with Firebase (Lab 7)

TMA3084 Software Engineering Lab – Lesson 09, Lab Exercise 7.1 and Vibe Coding Task 7.
Team: Snoopy-Doggy.

## Features

| Requirement | Where |
|-------------|-------|
| Startup screen: New User Account / Login | `lib/pages/home_page.dart` |
| New account (email, password, confirm, validation, Firebase Auth) | `lib/pages/signup_page.dart` |
| Login with friendly `FirebaseAuthException` messages | `lib/pages/login_page.dart`, `lib/validators.dart` |
| Stay signed in between launches (`authStateChanges`) | `lib/auth_gate.dart` |
| Service CRUD in Cloud Firestore (`services` collection) | `lib/pages/service_page.dart` |
| Logout; Back cannot return to protected pages | `ServicePage._logout` |
| Gemini via Firebase AI Logic (no API key in the app) | `lib/services/ai_service.dart`, `lib/pages/ai_page.dart` |

## Firebase setup (once per developer)

Firebase project: **`servicehub-snoopy-7420`** (Firestore in `asia-southeast1`). Ask the owner to add you as a
member in the Firebase console first.

The Firebase config files are **git-ignored**, so a fresh clone needs:

```
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=servicehub-snoopy-7420 --platforms=android,ios,web --no-apply-gradle-plugins
```

`--no-apply-gradle-plugins` keeps the Android build independent of the git-ignored `google-services.json`;
the app initialises Firebase from `lib/firebase_options.dart` instead.

Email/Password sign-in and the Firestore rules are in [`firebase.json`](firebase.json) /
[`firestore.rules`](firestore.rules); after changing them run `firebase deploy --only auth,firestore`.
AI Logic (Gemini Developer API) is enabled once in the Firebase console.

```
copy env.example.json env.json
flutter run --dart-define-from-file=env.json
```

## Optional: your own Gemini API key through the proxy

The app never holds a Gemini key (`.env` or `--dart-define` values are bundled into the app and can be extracted).
To use your own Google Cloud key instead of Firebase AI Logic, run the proxy in [`proxy/`](proxy) (Lesson 09, option 2):
it checks the user's Firebase ID token, rate-limits each user (10 requests/min) and calls Gemini with the key.

1. `cd proxy`, then `copy .env.example .env` and put your key after `GEMINI_API_KEY=` (`.env` is git-ignored).
2. `npm install` once, then `npm start` (prints `AI proxy on http://localhost:8787/ask`).
3. In the app's `env.json` set `"AI_PROXY_URL": "http://localhost:8787/ask"` and run/rebuild the app.

Leave `AI_PROXY_URL` empty to go back to Firebase AI Logic. On an Android emulator use `http://10.0.2.2:8787/ask`.

## Tests and CI

Tests never touch real Firebase: `MockFirebaseAuth`, `FakeFirebaseFirestore` and `FakeAiService` are passed into the
pages through their constructors.

`.github/workflows/ci.yml` checks formatting, restores the git-ignored config (from the `FIREBASE_OPTIONS_B64` secret,
or a stub when it is not set), runs `flutter analyze`, `flutter test --coverage` (minimum 60 %), uploads the
`coverage-report` artifact and builds an APK. `.github/dependabot.yml` keeps pub packages and actions up to date.

To use a real Firebase project in CI: `base64 -w0 lib/firebase_options.dart` and save it as the repository secret
`FIREBASE_OPTIONS_B64` (Settings → Secrets and variables → Actions).

AI usage and test evidence: [`docs/LOGAI.md`](docs/LOGAI.md), [`docs/LOGTEST.md`](docs/LOGTEST.md).
