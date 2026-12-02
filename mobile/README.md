# FoodPeto mobile app (Flutter)

One app for **pet parents** and **delivery partners**. The login page has a role toggle; the server's session decides
which section opens. Admin stays on the web (`web/admin/`), and everything talks to the existing Node server
(`server.js`) through its existing API — no backend logic lives here.

## Run

Start the server from the project root first (`node server.js`), then from `mobile/`:

```bash
flutter run --dart-define=API_BASE=http://<your-PC-LAN-IP>:5173
```

On the Android emulator the default `http://10.0.2.2:5173` (your PC) is used if you leave `API_BASE` out.
If the app can't reach the server it shows a "Can't reach FoodPeto" screen where the address can be changed.

Browser preview (dev only — serves `build/web` and forwards `/api` to the server so there is one origin):

```bash
flutter build web && node tool/dev_server.js
```

## Release

From the project root: `node tools/build-flutter-apk.js --notes "What's new|Another line"`.
It signs with the existing key (`android/foodpeto-release.jks`), uses app id `com.foodpeto.customer` so the installed
FoodPeto app upgrades in place, and publishes to `downloads/` + `downloads/releases.json`, which the app checks for updates.

## Code map

| Folder | What's in it |
|---|---|
| `lib/core` | config, constants and the Dart port of `web/shared/logic.js` (bill preview, weeks, portions), formatting, theme |
| `lib/models` | typed models for the `/api/state` snapshot |
| `lib/services` | HTTP client, live updates (SSE / polling), device storage, native bridge, APK update check |
| `lib/repositories` | app state + auth, one method per customer / partner server action |
| `lib/routing` | `AppScope` and the role gate (login → customer or partner) |
| `lib/common` | shared widgets, login / sign-up / password screens, connection & update screens |
| `lib/customer`, `lib/rider` | the two sections, screen by screen as in the old web apps |

## Tests

```bash
node tool/gen_logic_fixtures.js   # re-run after changing web/shared/logic.js
flutter test
```

`test/logic_parity_test.dart` checks the Dart bill / week / portion maths against the real `logic.js`.
