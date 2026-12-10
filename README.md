# AtlasAPP

A native Android companion for **Atlas2**, the Laravel game-server panel at
`panel.dchu096.me`. Manage your servers, console, files, and account security
from your phone without a browser session.

Flutter package `atlasdart` · Android application ID `com.atlas.panel` · ships as
**Atlas**.

## Status

| Area | State |
|---|---|
| Login + 2FA challenge | working against prod |
| Server list, overview, power | working |
| Live console (WebSocket) | working |
| File browser | browse / preview / create folder / delete working; upload not yet device-tested |
| Security (2FA, sessions, API keys) | working |
| Read-only admin / fleet | **not built** — needs a backend route, see below |

Android only. The `linux/`, `web/`, and `windows/` scaffolding is unused, and
deliberately not committed.

## Features

**Authentication**
- Email/username + password against `/api/mobile/auth/login`
- Stateless 2FA challenge — TOTP or single-use recovery token
- Tokens held in the Android KeyStore (`flutter_secure_storage`), never
  SharedPreferences, never a plaintext file, never a log
- Per-device tokens (14 days by default), revocable from the panel or in-app
- Debug builds can paste an existing `ptlc_` key to exercise screens against an
  unmigrated panel

**Servers**
- Paginated server list with status, resource bars, and search
- Detail view in four tabs: Console, Files, Overview, Network
- Power signals: start / restart / stop / kill
- Resource polling at 15s — the panel caches per-server stats for 20s, so faster
  only spends battery
- Allocation list per server (address, port, alias, primary flag)

**Console**
- Streams stdout/stdin over the Wings WebSocket
- Auto-reconnect with backoff; refreshes the WS auth token before it dies
- Connects with **HTTP/1.1** and the panel **`Origin`** header — h2 via ALPN
  returns 400 and a missing Origin returns 403

**Files**
- Browse, preview text, create folders, delete (multi-select)
- Download and upload through the signed Wings URLs, with upload progress
- Write operations re-confirm the account password the same way the panel does

**Security**
- Enable/disable 2FA with a scannable QR and password confirmation
- List and revoke active web sessions
- List and revoke API keys and mobile devices (name, platform, last used)

## Architecture

Layered, manual DI through a single composition root.

```
lib/
  bootstrap.dart            AppContainer — the only place dependencies are wired
  config/atlas_env.dart     panel origin, timeouts, polling + expiry constants
  core/
    api/                    ApiClient, DioFactory, AuthInterceptor,
                            ApiException, PanelEnvelope, SessionBridge
    storage/token_vault.dart  KeyStore-backed bearer token
    utils/                  formatting, tolerant JSON reads
  data/
    models/                 Server, ServerUsage, FileEntry, Allocation, Account,
                            PowerSignal
    repositories/           auth, server, file
    services/               mobile_auth, server, file, console_socket, security
  ui/
    core/                   theme, AtlasLogo, StateView, StatusPill
    features/               auth, home, servers, security, session
    router.dart             GoRouter, redirect driven entirely by session state
```

Two ideas carry the design:

1. **Navigation is derived from `SessionViewModel`.** Any 401 anywhere funnels
   through `SessionBridge.handleUnauthorized()` → the session flips to
   signed-out → `refreshListenable` fires → the redirect sends the user to
   login. No screen knows how to log itself out.
2. **The app unwraps the panel envelope, not the backend.** Every `/api/client`
   payload is `{object, attributes}` with includes merged into
   `attributes.relationships.<key>`. `PanelEnvelope` handles that in one place so
   the models stay flat.

## Backend requirements

AtlasAPP talks to a stock panel's `/api/client` surface plus three endpoints the
mobile flow needs:

```
POST /api/mobile/auth/login      → {data: {complete, token, expires_at, token_type}}
                               or {data: {complete: false, challenge_token,
                                          available_methods[]}}
POST /api/mobile/auth/challenge  → same complete:true shape
POST /api/mobile/auth/logout     → 204, revokes only the presenting token
```

What the server must do for those to be safe:

- Return the **assembled** bearer string. The panel's client-side key flow
  concatenates `identifier + secret` itself; the mobile endpoints do that
  server-side so the app never performs token math.
- Issue expiring, device-labelled tokens. Mobile tokens default to 14 days
  (`APP_MOBILE_TOKEN_DAYS`).
- Apply the same login protections as the web flow — progressive lockout,
  network/datacenter gate, suspended-account rejection, single-use recovery
  codes, and the duress PIN. The duress check has to run **before** the password
  comparison; omitting it is a bypass.
- Reuse the existing `auth:checkpoint` / `auth:duress` audit events.

The 2FA challenge is **stateless** — a 5-minute cache entry keyed by the SHA-256
of the challenge token, holding user id + IP + expiry. The web flow stores its
confirmation token in the session, which a token-authenticated app has no way to
present.

Deliberate deviation: web login sits behind reCAPTCHA, which a native client
cannot solve. Mobile login relies on route throttling plus progressive lockout
instead.

Admin/fleet screens are blocked on exposing the existing fleet snapshot under
Bearer auth behind the current staff-permission middleware — the data is already
plain JSON, it is only unreachable behind session middleware. Any admin *write*
action additionally needs a token-scoped equivalent of the panel's
recent-verification check first, since a bearer token has no session to inspect.

## Prerequisites

- Flutter **3.50.2** stable / Dart **3.14.2** (`environment.sdk: ^3.14.2`)
- JDK **17** (Gradle `sourceCompatibility` is pinned to 17)
- Android SDK, with `ANDROID_HOME` or `android/local.properties` pointing at it
- A reachable Atlas2 panel with the mobile auth endpoints deployed

## Getting started

```bash
flutter pub get
flutter devices                 # confirm an Android target is visible
flutter run                     # debug against https://panel.dchu096.me
```

Against another panel — `AtlasEnv.baseUrl` is a compile-time
`String.fromEnvironment`, so it needs `--dart-define`, not a runtime flag:

```bash
flutter run --dart-define=ATLAS_BASE_URL=https://your-panel.example
```

### Release build

```bash
flutter build apk --release
```

`android/app/build.gradle.kts` still signs `release` with the **debug** keystore.
Replace `signingConfig` with your own before distributing anything.

### Tests

Mocked-transport unit and ViewModel tests (`mocktail`), no device or network
needed:

```bash
flutter test
flutter analyze
```

## Security notes

- HTTPS only: `usesCleartextTraffic="false"`, an explicit network security
  config, `allowBackup="false"`.
- No cookie jar on the Dio clients. A session cookie makes the panel treat the
  request as stateful and **skip its IP allow-list checks** — adding cookie
  handling would silently weaken authentication.
- A locally-expired token is blocked before the request leaves the device, and
  reauthentication happens two minutes before server-side expiry so in-flight
  requests never race the token's death.
- Sign-out revokes only the presenting device's token, not the whole account.

## Known gaps

- File uploads to Wings are implemented but unverified on a device.
- No admin/fleet screens until the backend exposes the fleet snapshot over
  Bearer auth.
- No CI, no release signing key, no iOS.
