# Test Log – ServiceHub (Lab 7)

All tests use fakes: `MockFirebaseAuth` (firebase_auth_mocks), `FakeFirebaseFirestore` (fake_cloud_firestore),
`FakeAiService` – no live Firebase login or AI quota is needed.

| File | What it checks |
|------|----------------|
| `test/auth_test.dart` | Signed-out user sees home; signed-in user goes to services; signup validation (email format, password match); signup success opens Login and leaves the user signed out; `email-already-in-use` and `invalid-credential` show friendly messages; login → services → logout, and `Navigator.canPop()` is false afterwards |
| `test/service_page_test.dart` | Create (with validation), Read, Update (title + icon), Delete (cancel and confirm), Ask-AI button |
| `test/ai_page_test.dart` | Success, error + Retry, timeout, empty prompt makes no request, Send ignored while loading |
| `test/ai_retry_test.dart` | Retry fallback: success on 3rd try, 3 timeouts, 3 overloads, 3 rate limits, non-transient error fails at once, back-off doubles, waits the server's retry hint, stops at once on hints over 30 s, daily-limit message |
| `test/proxy_ai_service_test.dart` | Proxy client: ID token sent, signed-out user, 503 retried, 401 fails at once, proxy down, empty answer |
| `proxy/handler.test.js` | Proxy server (`node --test`, 8 tests): token check before Gemini, bad body/prompt 400, per-user 429, error pass-through, localhost-only CORS, key in header not URL, 429 retry hint kept |
| `test/validators_test.dart` | Email, password, confirm, required, auth error code messages |

## Run – 01/12/2026 (Flutter 3.47.7, Windows)

| Command | Result |
|---------|--------|
| `dart format --output=none --set-exit-if-changed .` | No changes |
| `flutter analyze` | No issues found |
| `flutter test --coverage` | 39 / 39 passed (23 before the retry fallback) |
| `npm test` (proxy) | 8 / 8 passed |
| Line coverage | 96.3 %, CI minimum 60 % |
| `git log -p --all -G "AIza[0-9A-Za-z_-]{35}"` (real key shape) | No results (02/12/2026). The plain `-S "AIza"` search now only finds this log, which quotes it. |

## CI (GitHub Actions, Flutter 3.50.1)

| Run | Result |
|-----|--------|
| PR #4 first run | Tests and coverage passed; `flutter build apk` failed: AGP 9.1.0 below Flutter's minimum 9.1.1 |
| PR #4 after AGP bump | Pass: format, analyze, 23 tests, coverage ≥ 60 %, APK built; `coverage-report` artifact uploaded |

## Live test – 02/12/2026 (browser, project servicehub-snoopy-7420)

| Check | Result |
|-------|--------|
| Signup validation (bad email, password mismatch) | Errors shown, nothing sent |
| Sign in, Services page, Firestore service list | Pass (user account, "car" service saved) |
| Ask AI with exhausted free quota | 1 request, then "Daily free AI limit reached. Please try again in about 16 h." |
| Ask AI successful answer (Firebase AI Logic) | Not checked: free daily quota (20/day) used up during testing |
| Proxy without token / forged token | 401, Gemini not called |
| Ask AI through the proxy (own Google Cloud key) | Pass: answer shown; browser called only localhost:8787/ask (200), no direct Google request |
