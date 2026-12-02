# FoodPeto — Restructuring & Flutter Migration Plan

Status: **approved with option A (12 Nov 2026). Phases 2–5 implemented; Phase 6 script written (not run); Phase 8 not started.**
Decisions taken: path-only backend edits ✓ · app identity A (`com.foodpeto.customer`) ✓ · packages url_launcher / share_plus / shared_preferences, fonts bundled ✓ · `.gitignore` for new files only (data/ and keystore still tracked — your call) ✓.

## Progress (12 Nov 2026)

| Phase | State | Notes |
|---|---|---|
| 2 Restructure | ✅ done | `git mv` of admin/customer/rider/shared/index.html → `web/`; path edits in `server.js`, `server/actions.js`, `server/seed.js`. Verified: all URLs unchanged, private paths still 404, admin/customer/rider web apps load and log in, update fingerprint follows `web/`. |
| 3 Flutter architecture | ✅ done | `lib/{core,models,services,repositories,routing,common,customer,rider}`. Dart port of logic.js display rules; `test/logic_parity_test.dart` compares against the real logic.js (84 bills, 28 portion prices, 267 week dates — all identical). |
| 4 Customer screens | ✅ done | Home, weekly menu, search/categories, portion sheet, cart & checkout (instructions, free meal, coupons, slots, address, bill, UPI/Card test payment, COD), track (map, OTP, partner, timeline, rating, cancel, WhatsApp), orders (reorder), refer & earn, meal plans, vets, account (pets, addresses, password, support, update check), first-pet onboarding, live status toasts. |
| 5 Partner screens | ✅ done | Review (pending/rejected/paused), duty toggle + today's stats, request popup with 30 s countdown + vibration, 3-step task (arrive → checklist → pickup → OTP deliver, cash vs prepaid), earnings chart, trip history, profile. |
| 6 Release path | 🟡 script ready | `tools/build-flutter-apk.js` (signs with the existing key, writes releases.json + downloads page; `--migrate-partners` for the old partner app). In-app update via `/api/version` + native DownloadManager. Not run — publishing changes what installed phones are offered. |
| 7 Testing | 🟡 partly | End-to-end on a **scratch copy** of the server/database (your real `data/` untouched): customer order → kitchen accept/pack → partner accept, arrive, checklist, pickup, wrong OTP rejected, correct OTP delivered → customer 5★ review; plan subscribe + pause. Not yet clicked through: vets request, add/edit pet & address, coupon & UPI test payment, cancel, sign-up, forgot/reset, partner pending screen; no run on a real Android device yet. |
| 8 Remove web customer/rider | ⏳ not started | Waits for the R1 conditions below. |

**Backend observation (not changed):** `deliver` with a wrong OTP increments `otpTries` inside the action, but the action then fails, and `transact()` keeps only successful runs — so wrong attempts are never saved and the "8 wrong attempts" lock can't trigger (the web partner app has the same behaviour today). Fixing it needs a small change in `server/actions.js` / `server/api.js` — needs your approval.

---

## 1. Current vs proposed folder structure

### Current (tracked in git)

```
FoodPeto-app/
├── index.html              ← landing page with live iframes of customer/, rider/, admin/
├── server.js               ← HTTP server: static files + /api
├── server/                 ← backend (api, actions, db, passwords, seed)
├── shared/                 ← web shared code; shared/logic.js is ALSO required by the backend
├── customer/  rider/  admin/   ← the three web apps (HTML/CSS/JS)
├── data/                   ← SQLite database (foodpeto.db + -wal/-shm)
├── downloads/              ← published APKs, releases.json, download page
├── tools/build-apk.js      ← builds the WebView APKs (no Gradle)
├── android/                ← WebView shell template + signing key + build.json  (NOT a Gradle project)
├── build/android/          ← generated intermediates of tools/build-apk.js
├── mobile/                 ← Flutter app (created in this session, untracked)
├── package.json  package-lock.json
└── .claude/launch.json
```

### Proposed (your required structure)

```
FoodPeto-app/
├── server.js
├── server/                 (unchanged files; 2 require paths updated)
├── data/                   (unchanged)
├── web/
│   ├── index.html          (landing page, moved from root)
│   ├── admin/
│   ├── shared/
│   ├── customer/           ← removed only after Flutter is live (see §7, risk R1)
│   └── rider/              ← removed only after Flutter is live
├── mobile/
│   ├── android/  ios/  web/  pubspec.yaml
│   ├── assets/fonts/       (Nunito + Playfair bundled; replaces google_fonts runtime download)
│   └── lib/
│       ├── main.dart
│       ├── core/           config, constants (areas, portions, statuses…), theme, formatting
│       ├── models/         Customer, Pet, Address, Recipe, Menu, Order, Rider, Plan, Coupon, Banner, Vet, VetRequest, Settings, Session, Referral
│       ├── services/       ApiClient (HTTP + token), LiveUpdates (SSE / poll), Storage, UpdateService, Quote (Dart port of logic.js pricing)
│       ├── repositories/   AuthRepository, StateRepository (snapshot), CustomerRepository, RiderRepository (one method per server action)
│       ├── routing/        RoleGate + per-role navigators
│       ├── common/         shared widgets + auth screens (login/sign-up/forgot/reset/change password)
│       ├── customer/       customer screens
│       └── rider/          partner screens
├── downloads/              (unchanged location)
├── tools/                  (build-apk.js updated for Flutter — see §8 Phase 6)
├── android/                ← kept: holds the signing key (see §7, R5)
└── package.json  .claude/launch.json
```

---

## 2. Exact list of files and directories to move

| From | To | Method |
|---|---|---|
| `admin/` (3 files) | `web/admin/` | `git mv` |
| `customer/` (4 files) | `web/customer/` | `git mv` |
| `rider/` (4 files) | `web/rider/` | `git mv` |
| `shared/` (8 files) | `web/shared/` | `git mv` |
| `index.html` | `web/index.html` | `git mv` |

Not moved: `server.js`, `server/`, `data/`, `downloads/`, `tools/`, `android/`, `package.json`, `.claude/`.
Inside `mobile/lib/`: the 9 existing Dart files are re-organised into the new folders (they are my own code from earlier in this session, so this is a refactor, not a copy).

Generated files that will **not** be moved into source: `build/android/**` (intermediates), `mobile/build/`, `mobile/.dart_tool/`.

---

## 3. Dependencies and paths that must be updated

The key design choice: **public URLs stay exactly the same** (`/admin/`, `/customer/`, `/rider/`, `/shared/`, `/downloads/`, `/`). Only the folder on disk that serves them changes. This keeps every relative reference in the HTML working and keeps the already-installed Android apps working (they load `/customer/` and `/rider/` from the server).

| File | Reference | Change |
|---|---|---|
| `server.js:50-64` `serveStatic` | serves from `ROOT` | serve `/admin /customer /rider /shared /index.html` from `ROOT/web`, `/downloads/` from `ROOT/downloads` |
| `server.js:17` `PUBLIC` | folder list | same URL list, mapped to new disk folders |
| `server.js:32-33` `webFingerprint` | walks `shared, customer, rider, admin` + `index.html` | walk `web/…` instead (otherwise the "new version ready" bar breaks) |
| `server/actions.js:3` | `require('../shared/logic')` | `require('../web/shared/logic')` |
| `server/seed.js:2` | `require('../shared/logic')` | `require('../web/shared/logic')` |
| `admin/index.html`, `customer/index.html`, `rider/index.html`, `*/manifest.json` | `../shared/…` | **no change** (URL-relative, still valid) |
| `downloads/index.html`, `tools/build-apk.js:146` | `../shared/favicon.svg` | **no change** (URL) |
| `tools/build-apk.js:24-25` | `path: '/customer/'`, `'/rider/'` | **no change** (these are URLs loaded by the WebView) |
| `.claude/launch.json` | `node server.js`, `mobile/tool/dev_server.js` | no change |

**Backend edits = path-only** (3 files, 5 spots above). No endpoint, response format, auth, session, schema or business-rule changes. ⚑ DECISION 1: approve these path-only backend edits.

Note: `web/shared/logic.js` will remain a backend dependency (the server requires it for pricing/weeks). It must not be removed when the customer/rider web apps are removed.

---

## 4. Existing backend logic and API mapping (unchanged, reused by Flutter)

### Endpoints (`server/api.js`)
| Method | Path | Body → Response | Used by Flutter |
|---|---|---|---|
| GET | `/api/health` | → `{ok, rev, storage}` | web live-update polling |
| GET | `/api/version` | → `{web, apps:{customer, partner}}` | in-app APK update check |
| GET | `/api/events` | SSE `data: <rev>` | live updates (Android/iOS) |
| GET | `/api/state` | → role-filtered snapshot | all screens |
| POST | `/api/auth/login` | `{role,email,password}` → `{token,mustChange}` | login |
| POST | `/api/auth/signup` | `{role,…fields}` → `{token}` | sign-up / partner application |
| POST | `/api/auth/forgot` | `{role,email}` → `{sent, devCode?}` | forgot password |
| POST | `/api/auth/reset` | `{role,email,code,password}` | reset password |
| POST | `/api/auth/password` | `{current,next}` (Bearer) | change password |
| POST | `/api/auth/logout` | (Bearer) | logout |
| POST | `/api/rpc` | `{method,args[]}` → `{result, rev}` | every action below |
| POST | `/api/admin/reset` | owner only | not used by mobile |

Auth: Bearer token, 30-day sessions stored server-side; lockout after 8 wrong attempts per `role:email`; temporary passwords force a change (`mustChange`).

### RPC actions (`server/actions.js`) — the server re-validates and recomputes totals for all of them
**Customer (7):** `updateProfile({name?, phone?, pets?, addresses?})`, `placeOrder({week, day, slot, payment, addressId, petId, items[], coupon?, useFreeMeal?, instructions})`, `cancelOrder(id)` (only while `placed`), `rateOrder(id, stars, text)` (only after delivered), `subscribePlan({planId, petId, diet, slot})`, `setSubStatus(id, 'active'|'paused')`, `requestVet({vetId, petId, mode, preferred, message})` (max 3 open).
**Rider (6):** `setOnline(bool)` (can't go off duty mid-delivery), `acceptOrder(id)`, `declineOrder(id)`, `markArrived(id)`, `pickUp(id)` (only when `ready`), `deliver(id, otp)` (8 OTP tries; returns `{pay}`).
**Admin (25):** stay in the web admin, untouched.

### Server-side rules the Flutter app must respect (not re-implement)
Order validation (past day, kitchen closed, slot, payment ∈ UPI/Card/Cash on delivery, species & veg/non-veg fit, meal must be on that day's menu, portion pricing, coupon, free meal), referral qualification, rider pay = `30 + km×8` + tip, OTP checking. These live in Node and stay there.

### Client-side logic that must be translated to Dart (from `web/shared/logic.js` + customer/rider app.js)
Display-only copies, exactly as the web apps do today: `quote()` (cart bill preview: delivery fee/free-above, packing, GST, coupon types pct/flat/delivery, free-meal cap), `portionPrice`, ISO `weekKey/addWeeks/dateOf/weekLabel/todayDay`, constants (`DAYS, SLOTS, DELIVERY_SLOTS, AREAS, PORTIONS, CUSTOMIZATIONS, ALLERGENS, STATUS, FLOW`), allergen matching regexes, `fitsPet`, `recommendedPortion`, cart line rules.
To prevent drift, a Dart test will compare the Dart `quote()`/week functions against outputs generated by running the real `logic.js` with Node on a fixture set.

---

## 5. Existing customer and rider functionality (to migrate 1:1)

### Customer app (`customer/app.js`, 748 lines; routes `#/…`)
| Screen / sheet | Functionality |
|---|---|
| Login / sign-up / forgot / reset / forced change | shared AuthUI; referral code via `?ref=` link pre-fills sign-up |
| PetForm (first run) | add first pet: name, breed, species, age y/m, weight, allergies, diet → `updateProfile` |
| Home `#/home` | greeting, banners (link to menu category/day), today's dishes, pet switcher, address picker, live-order bar, cart bar |
| Weekly menu `#/menu` | week offset (this/next), day tabs (past = "Served"), morning/evening × veg/non-veg slots, veg-only filter, treats/add-ons category list, allergy warnings, "made for dogs only" exclusions |
| Search `#/search` | search dishes |
| Portion sheet | Small/Regular/Large with recommended portion from pet weight |
| Cart `#/cart` | lines ± qty, clear, "Before you order" instructions (comment, customizations, custom text, special request, allergies + text), delivery slot, coupon sheet, free-meal toggle, payment (UPI/Card/COD), bill via `quote()`, place order |
| Track `#/track/:id` | illustrated map (SVG), status timeline, OTP boxes, rider card + call, instructions summary, cancel (while placed), rating stars + review |
| Orders `#/orders` | active + past orders, reorder, rate |
| Refer & earn `#/refer` | code, share sheet / copy link, paw progress (N of 5), friends list, rewards earned/used/available |
| Plans `#/plans` | meal-plan subscriptions, subscribe sheet (pet, diet, slot), pause/resume |
| Vets `#/vets` | partner vets, call, consultation request sheet (mode, preferred time, message), my requests |
| Profile `#/profile` | pets add/edit/delete, addresses add/pick, change password, call support, logout |
| Persisted locally | `cart`, selected pet `cust.pet`, selected address `cust.addr` |

### Partner app (`rider/app.js`, 234 lines)
| Screen | Functionality |
|---|---|
| Login / apply / forgot / reset / forced change | apply form: name, phone, vehicle, licence, area |
| Review | pending / rejected / suspended states with reason, WhatsApp support link |
| Top bar + Home | duty toggle, today's earnings / trips / rating, waiting-orders list, fresh-food handling tips |
| Offer popup | new-request popup with vibration, accept / decline (countdown) |
| Task (3 steps) | 1 navigate to kitchen (Google Maps link) → Arrived; 2 item checklist (enabled when `ready`) → Pick up; 3 navigate to customer, call, cash-to-collect vs prepaid, enter OTP → Deliver |
| Earnings | totals and trip breakdown |
| History | past trips |
| Profile | details, change password, logout |

Plus shared to both: offline banner, "new version" + APK update dialog (`shared/update.js`), boot/error screen.

---

## 6. Existing Flutter implementation — what exists and the gaps

**Exists (this session):** unified login page with role toggle (login, sign-up, forgot, reset), forced password change, role gate, API client (auth, state, rpc, SSE/poll), brand theme; customer home (pets, live orders + OTP, history); partner home (review screen, duty toggle, stats, accept/decline). Tested against the live server with both demo accounts.

**Gaps (everything else in §5):**
- Customer: first-pet form, banners, weekly menu & day tabs, search, portion sheet, cart & bill, instructions, coupons, free meal, slots, payment, place order, track screen (map, timeline, rider, cancel, rating), orders (reorder), refer & share, plans & subscriptions, vets, profile (pets/addresses edit), referral deep link.
- Partner: offer popup with countdown & vibration, 3-step task (arrive, checklist, pick-up, OTP delivery, cash collection), earnings, history, profile, tips.
- Platform: app identity & signing (still `com.foodpeto.foodpeto`, debug-signed), in-app APK update, bundled fonts, typed models (currently raw maps), folder architecture of §1.

---

## 7. Risks

| # | Risk | Mitigation |
|---|---|---|
| R1 | **Installed Android apps are WebView shells that load `/customer/` and `/rider/` live** and also show the update dialog from those pages. Deleting those folders before users have the Flutter app would break every installed app *and* its ability to update. | Keep URLs during the move. Remove `web/customer` and `web/rider` only after: Flutter APK published in `releases.json` with `minVersionCode` forcing the update, and you confirm adoption. Optionally leave a tiny page at `/customer/` & `/rider/` that only shows "Download the new app". |
| R2 | In-place upgrade needs the **same package name, same signing key, higher versionCode** (current: customer & partner both versionCode 2). | Flutter release built with `android/foodpeto-release.jks`, versionCode ≥ 3. See ⚑ DECISION 2. |
| R3 | Existing apps have **two package IDs** (`com.foodpeto.customer`, `com.foodpeto.partner`) but the agreed design is **one app** with a role toggle. | ⚑ DECISION 2 below. |
| R4 | Pricing/week logic duplicated (JS + Dart) for display. | Server stays authoritative; Dart parity test against real `logic.js`. |
| R5 | **Signing key and its password are committed to git** (`android/foodpeto-release.jks`, `android/keystore.json`); `data/foodpeto.db` (password hashes, sessions) is also committed; no `.gitignore`. | Not touched without approval. Flutter signing will read them via a git-ignored `mobile/android/key.properties` that points to the existing file — never copied or printed. ⚑ DECISION 4: add a `.gitignore` for future commits (does not rewrite history). |
| R6 | Restructure breaks the web fingerprint → admin stops offering refresh. | Covered in §3; verified in Phase 2 tests. |
| R7 | Two servers on one SQLite file overwrite each other (seen in this session: your server already runs on 5173). | Tests run against your running server only; no second instance on the same `data/`. No destructive DB operations. |
| R8 | `tools/build-apk.js` overwrites `downloads/releases.json` and `downloads/index.html`. | Flutter release step writes the same JSON format; old WebView builder kept until R1 is complete. |
| R9 | Payments are labels only (UPI/Card/COD), no gateway; maps are illustrations. | Preserve exactly — no gateway or maps SDK added. |

---

## 8. Step-by-step plan

**⚑ DECISIONS needed before starting**
1. Approve the path-only backend edits in §3 (`server.js`, `server/actions.js`, `server/seed.js`).
2. App identity:
   - **A (recommended — matches "single login page")**: one Flutter app, package `com.foodpeto.customer`, label "FoodPeto". Existing customer installs upgrade in place. Existing partner installs get a final update that downloads the new FoodPeto app (installs alongside); partners then uninstall the old Partner app.
   - **B**: one codebase, two Android flavors keeping both IDs (`com.foodpeto.customer`, `com.foodpeto.partner`); both upgrade in place, but there are two apps again (each still with the role-toggle login).
3. Packages to add (smallest set): `url_launcher` (call / WhatsApp / Maps), `share_plus` (share sheet), `shared_preferences` (cart, selected pet/address). Remove `google_fonts` (fonts bundled in `assets/`). Keep `http`, `flutter_secure_storage`. In-app APK update via a small Kotlin platform channel (same approach as today's `MainActivity.java`), no extra package.
4. Add `.gitignore` (build outputs, `mobile/android/key.properties`; whether to stop tracking `data/` and the keystore is your call).

**Phase 2 — Restructure (after approval)**
1. `git mv admin customer rider shared index.html web/`.
2. Apply §3 path edits.
3. Verify: `node -e "require('./server/actions')"`, restart server, `GET /api/health /api/state /api/version`, open `/`, `/admin/`, `/customer/`, `/rider/`, `/downloads/` in the browser — check console, logins for all three roles, and that the update fingerprint changes when a web file changes.
4. Commit (on your go-ahead) as "Move web apps into web/".

**Phase 3 — Flutter architecture**
1. Re-organise `mobile/lib` into `core/ models/ services/ repositories/ routing/ common/ customer/ rider/`.
2. Typed models for every snapshot collection; repositories with one method per RPC action.
3. Dart port of display logic + parity test against Node `logic.js`.
4. Bundle fonts; set app ID/label/icon per Decision 2; release signing via `key.properties`.

**Phase 4 — Customer screens** (order of §5 table): first-pet form → home → menu/search/portion → cart/instructions/coupon/free meal/slots/payment/place → track → orders → refer → plans → vets → profile. Each verified against the live server and compared side-by-side with the web app.

**Phase 5 — Partner screens:** review → home/duty/tips → offer popup (countdown, vibration) → 3-step task (arrive, checklist, pick-up, OTP, cash) → earnings → history → profile.

**Phase 6 — Release path:** in-app update service reading `/api/version`; update `tools/build-apk.js` (or add `tools/build-flutter-apk.js`) to run `flutter build apk --release`, sign with the existing key, and write `downloads/releases.json` + `downloads/index.html` in the existing format.

**Phase 7 — Testing:** backend smoke tests; admin web regression; Flutter unit tests (logic parity, models), widget tests for key screens; end-to-end on the Android emulator: customer orders → admin accepts/packs → partner accepts, checklist, picks up, delivers with OTP → customer rates; referral, plan and vet flows; real DB data checked via `/api/state`.

**Phase 8 — Web customer/rider removal (only after R1 conditions are met and you confirm):** delete `web/customer`, `web/rider`; update `web/index.html` landing (no customer/rider iframes), `server.js` PUBLIC list, web fingerprint list, and retire the WebView builder; keep all of `web/shared` that admin uses (all 8 files are used by admin; `logic.js` also by the server).
