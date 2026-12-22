# Operations Guide

## 0. Feedback & Issue Tracking
User feedback, bugs, and tasks are tracked in [project/BACKLOG.md](BACKLOG.md) — the
single source of truth for what's open, in progress, and shipped. Read it at the start of
a session and keep it current: capture new items, flip status as work moves, and start the
implementing commit's message with the item id (`TB-N:`) so the backlog and git history
stay linked.

## 1. Service Monitoring
- Not applicable as a VPS service from inspected repository data.
- For app validation:
```bash
flutter test
```

## 2. Logs
- Development runtime logs via Flutter tooling:
```bash
flutter run -d <device_id>
```

## 3. Restart Procedure
- Re-run application on target device/emulator via Flutter.

## 4. Update Procedure
```bash
git pull --ff-only
flutter pub get
flutter run -d <device_id>
```

## 5. Backup Strategy
- STATUS: UNKNOWN – REQUIRES CONFIRMATION.

## 6. Security Notes
- Mobile permissions and platform settings should be reviewed per release target.
- Secret handling strategy is not defined in inspected repository root.

## 7. Failure Scenarios
- Build failures: verify Flutter SDK and dependencies.
- Runtime permission issues: validate platform permission configuration.
- Backend/network failures: ORDS production base `https://narcis.gov.si/ords/narcis/`.
  - Probe production login endpoint (failure-path probes — no creds needed):
    ```bash
    bash tools/ords/test_auth_login.sh
    ```
  - Add success-path probe by exporting credentials:
    ```bash
    APP_AUTH_EMAIL=alexis.zrimec@gov.si \
    APP_AUTH_PASSWORD='...' \
        bash tools/ords/test_auth_login.sh
    ```
  - Expected on the success path: HTTP 200, JSON `{"authenticated":true,"user":"..."}`.
  - 401 with `{"authenticated":false,"message":"Neveljavni podatki za prijavo."}` for all failure modes (no enumeration leak between "no creds", "bad password", "not authorized").

## 8. Authentication (Production)
> **From the cutover (TB-46, built 2026-10-13):** login is `POST prijava` on `https://narcis.alittis.com/api/beleznica/app/v1/`
> with `Authorization: Basic`, and every sync call sends `Authorization: Bearer <vibed token>` (ARCHITECTURE §9.0, §9bis). The
> token is the web's vibed token (`VIBED_AUTH_TOKENS`), so the operator revoke below becomes narcis-vibed's: revoke the user's
> `VIBED_AUTH_TOKENS` rows, or withdraw `TERENSKA-BELEZNICA` — re-checked within 60 s. After updating, every tester logs in once:
> the ORDS-era token is dropped on start, the queue is kept. The bullets below describe the ORDS backend, production until T0.
- Login wire format: `X-Narcis-Auth: Basic <base64(email:password)>` over HTTPS to `https://narcis.gov.si/ords/narcis/app-auth/login` (see ARCHITECTURE.md §9.1 for why a custom header). Server gates by email lookup → `pkg_narcis_uporabniki.preveri_geslo` → `TERENSKA-BELEZNICA` function authorization.
- **Bearer-token sessions** (ARCHITECTURE §9.1b, §12bis, §9bis): a successful login mints an opaque token (stored server-side only as a SHA-256 hash in `TB_AUTH_TOKENS`); the client persists the token in `flutter_secure_storage` and sends it as `X-Narcis-Auth: Bearer <token>` on every subsequent call. The password is sent only at login, never persisted on the device.
- **Sticky session**: the token is restored on app start, so the app no longer asks for login on every cold start (incl. an OS-killed background process — the Samsung One UI case). Sliding 30-day expiry, renewed on use. A revoked/expired token 401s and drops the user to the login screen.
- Logout calls `POST /app-auth/logout` to revoke the token server-side (best-effort).
- The PBKDF2-SHA256 password hash is still cached for **offline manual login** for up to 14 days (§9). A definite server 401 wipes both the offline cache and the stored token. Network errors do NOT wipe — they fall through to offline.
- **Revoking a lost/retired device immediately** (no need to wait for password change or the 30-day expiry): `UPDATE tb_auth_tokens SET revoked_at = SYSTIMESTAMP WHERE user_id = (SELECT id FROM narcis_uporabniki WHERE LOWER(TRIM(email)) = '<email>') AND revoked_at IS NULL; COMMIT;`. The device's next online call 401s and the app clears its session. (Revoking `TERENSKA-BELEZNICA` also locks the token out on the next call, since authorization is re-checked per request.)

## 9. Offline Authentication — Operational Caveat
Once offline login is enabled, an authorized user's cached credentials remain
valid for offline login until the configured max-offline window expires
(default: 14 days since `lastOnlineAuthAt`). Consequences for operators:

- Revoking a user's `TERENSKA-BELEZNICA` function on the server does NOT
  immediately lock them out of the app. They can continue logging in offline
  until their device next reaches the network OR until the offline window
  expires, whichever comes first. On the next online login attempt the server
  returns 401 and the client wipes the local cache.
- To shorten the revocation lag, lower the max-offline window in client config.
- For immediate lockout (e.g. compromised account), the only reliable path is
  changing the user's password server-side AND waiting for / forcing the
  device online; there is no remote-wipe channel in this app.
- First-time login is always online and gated by the server's
  `TERENSKA-BELEZNICA` check, so an unauthorized user can never establish an
  offline-capable cache in the first place.

## 10. Disturbance Sync — Operational Caveats
> **From the cutover (TB-46):** two server answers are new to the sync engine.
> - **A new dataset generation** (the cutover itself, or a narcis-vibed restore): the phone re-sends its own records, photos and
>   walks the server lost instead of evicting them (ARCHITECTURE §13). Expect a burst of POSTs from every phone that synced
>   after the last backup. A record deleted on the web inside the lost window comes back; delete it again.
> - **426 `update_required`** below narcis-vibed's `BELEZNICA_APP_MIN_BUILD`: the app stops syncing and shows *Potrebna je
>   posodobitev*; the queue waits for the update. Raise the minimum only after Play shows the new build live (DEPLOYMENT §5).
>   The live minimum is **31** since 2026-11-26 13:25:05 UTC (TB-64; 29 from 2026-11-23, TB-43).
The disturbance CRUD endpoints (ARCHITECTURE.md §9.3) authenticate every call
with `X-Narcis-Auth` — a bearer token (preferred) or, as a fallback, the
plaintext password held in memory for the session. With a persisted token the
client can sync after a cold start without re-login. Operational consequences:

- A user who logged in **offline** (PBKDF2 cache hit, no token, no in-memory
  password) cannot sync queued records. Records accumulate locally until the
  next **online** login, which mints a token and triggers `syncAll()` to drain
  the queue. Once a token exists and is restored on app start, this gap closes —
  sync resumes as soon as connectivity returns, no manual re-login.
- A 401 from any disturbance endpoint clears the session token (and any
  in-memory password) AND wipes the offline cache + stored token (same wipe
  path as a §9.1 401). The user must log in online again. Records remain queued.
- Edits and deletes made *while offline* are NOT queued — they apply only
  to the local row and never reach Oracle. Only creates queue. Operators
  who care about an edit being preserved must perform it while online.

### Recovery after app reinstall (sync icon UX)
After an app reinstall or `flutter clean` on a user's device, local storage
is wiped — but Oracle still has the records and photo BLOBs. Recovery is
automatic:

- On the next online login, `AppState.init()` runs `syncAll`, which calls
  `GET /disturbances/` and merges every server-side record back into the
  local store. Photos return as `{id, mimeType}` stubs — the BLOBs are
  fetched lazily when the user opens a record's detail view (saves
  bandwidth on cellular).
- The cloud-icon top-right of the map indicates the divergence state. While
  the user is offline-only or has just logged in for the first time, the
  icon shows an orange `cloud_download` glyph with a count badge meaning
  "remote has N records I haven't pulled yet". One tap on the icon (or the
  "Sinhroniziraj zdaj" tile in the Profile screen) drains both directions.
- On a brand-new device, type/observer junctions and proposed-type free
  text come back verbatim. Type display **names** are resolved against the
  bundled codebook in [lib/data/disturbance_types.dart](../lib/data/disturbance_types.dart);
  if the server has historical type codes that aren't in the codebook
  (e.g. an org-specific addition) the UI falls back to the raw code.

### Sync diagnostics (`[sync] …`)
The disturbance sync pipeline emits debug-print lines prefixed with `[sync]`
from six sites in [lib/state/app_state.dart](../lib/state/app_state.dart):

- `addRecord` — new record id, plus `isOnline` and `canSync` at save time.
- `deleteRecord` (TB-2) — the queued record id, plus `isOnline`/`canSync`. Says the
  delete was **queued**, not that it reached Oracle.
- `_drainPendingDeletes` (TB-2) — how many deletes are queued, then per record
  either `confirmed, purged locally` or `FAILED, stays queued` with the wrapped
  exception. A record that keeps printing `stays queued` across syncs is the
  line to look for when a warden says "I deleted it and it came back".
- The `Connectivity.onConnectivityChanged` listener — raw result list, normalized
  result, and the resulting `isOnline` after the change.
- `syncAll` — entry/exit, count of `pendingSync==true` records to push, and the
  per-record push outcome. The push count **excludes** rows queued for deletion.
- `_sendAndMarkSynced` — failures with the wrapped `RemoteApiException` (HTTP
  status code or underlying network cause).

Lines prefixed `[store]` (TB-66) come from [lib/data/safe_file.dart](../lib/data/safe_file.dart) and appear only when a
store file could not be read in full at start-up: how many entries were read, and whether the warden was told
(`damaged=true`). They never quote the file's content.

To follow them on a connected device:
```bash
flutter run -d <device_id>
```
or, with the app already installed, tail logcat directly:
```bash
adb -s <device_id> logcat -v time '*:S' flutter:I | grep '\[sync\]'
```

Use these when investigating "I created a record offline and it never synced."
A representative healthy trace from a connectivity flip:
```
[sync] connectivity raw=[ConnectivityResult.none] normalized=ConnectivityResult.none (was=ConnectivityResult.mobile, isOnline=false)
[sync] addRecord <uuid> isOnline=false canSync=true
[sync] connectivity raw=[ConnectivityResult.mobile] normalized=ConnectivityResult.mobile (was=ConnectivityResult.none, isOnline=true)
[sync] syncAll() entry isOnline=true canSync=true isSyncing=false
[sync] pending records to push: 1
[sync]   push <uuid> → true
[sync] syncAll() exit
```
A 401 manifests as a `_sendAndMarkSynced ... FAILED: RemoteApiException(401): …`
line followed by `aborting after auth-clear` — at that point the in-memory
password is gone and the user must re-login online (see §10 caveats).

### Location diagnostics (`[gps] …`)
Same convention as `[sync]`, emitted from [lib/screens/home_screen.dart](../lib/screens/home_screen.dart):

- `[gps] one-shot fix: ok | null (no permission / no service)` — result of the
  startup `getCurrentPosition` call.
- `[gps] starting position stream` — confirms the continuous-update subscription
  was attached after the one-shot fix resolved (serialised so the two permission
  flows can't race).
- `[gps] tick lat=… lon=… acc=…m` — every position event from
  `Geolocator.getPositionStream` (5 m distance filter).
- `[gps] stream error: …` / `[gps] stream closed` — surfaces stream-side
  failures or unexpected termination.

Tail with:
```bash
adb -s <device_id> logcat -v time '*:S' flutter:I | grep '\[gps\]'
```

Use these to investigate "the dot doesn't move" reports — the typical
non-bug cause is the user being zoomed too far out for the per-tick metres
of movement to be visible (≈6.6 m/px at zoom 14).

### Photo storage operational notes
- Photos live in `TB_MOTNJE_FOTO.VSEBINA` as SECUREFILE BLOBs with
  `ENABLE STORAGE IN ROW` (small photos inline, large ones out-of-line).
  LOB-level `COMPRESS LOW` / `DEDUPLICATE` were considered but raise
  ORA-00439 on this instance (Advanced Compression option not licensed),
  and JPEGs are already compressed so it's a small loss. The client
  re-encodes each photo at `maxWidth=1600, imageQuality=85`, which comes
  to ~650–850 KB per photo (measured on production 2026-10-13, see
  ARCHITECTURE §9.3; the earlier ~200–500 KB figure was wrong). The
  endpoint hard-caps at 10 MB and rejects unknown MIME types.
- Operators monitoring DB growth should track `SUM(VELIKOST)` in
  `TB_MOTNJE_FOTO`. Measured 2026-10-13: 961 MiB over 1,071 photos;
  111 / 194 / 112 MiB added in Jul / Aug / Sep 2026 (TB-54). There is currently no rate-limit on photo upload —
  STATUS: UNKNOWN – REQUIRES CONFIRMATION whether ORDS pool defaults are
  sufficient.
- A user removing a photo from a synced record only deletes server-side
  when they're online (same caveat as record edit/delete above). Photos
  removed from a not-yet-synced record never reach the server.
- After a deploy of `disturbance_endpoints.sql` and `disturbance_schema.sql`,
  smoke-test the photo lifecycle:
  ```
  APP_AUTH_EMAIL=... APP_AUTH_PASSWORD=... \
      bash tools/ords/test_disturbances.sh
  ```
  The script POSTs a 1×1 PNG, asserts duplicate-POST returns 200, GETs
  the bytes back with an image MIME, then DELETEs the photo and asserts
  the next GET returns 404.

### Probing the disturbance endpoints
Failure-path probes (no creds needed):
```bash
bash tools/ords/test_disturbances.sh
```
Full lifecycle (POST → POST again → PUT → DELETE → 404 checks):
```bash
APP_AUTH_EMAIL=alexis.zrimec@gov.si \
APP_AUTH_PASSWORD='...' \
    bash tools/ords/test_disturbances.sh
```
The full lifecycle creates and then deletes a record with a freshly
`uuidgen`'d ID, so it leaves no residue in `TB_MOTNJE` on success.

### Probing the walk-around endpoints
Same shape as the disturbance probes, against `narcis_walks`:
```bash
bash tools/ords/test_walks.sh
```
Full lifecycle (POST 3-point walk → idempotent re-POST → GET list →
GET points → PUT name+notes → DELETE → 404 checks):
```bash
APP_AUTH_EMAIL=alexis.zrimec@gov.si \
APP_AUTH_PASSWORD='...' \
    bash tools/ords/test_walks.sh
```
The full lifecycle creates and then deletes a walk (and its 3 points
via cascade) with a freshly `uuidgen`'d ID, so it leaves no residue in
`TB_OBHODI`/`TB_OBHODI_TOCKE` on success.

### Re-deploying to Oracle
The disturbance record endpoints (POST/PUT/DELETE) were deployed and
smoke-tested on 2026-04-26. The GET-list endpoint and photo CRUD endpoints
landed in source on 2026-04-26 and require a re-deploy of the schema and
endpoints scripts before the new sync-icon UX functions end-to-end. The
walk-around (obhod) schema and endpoints landed in source on 2026-04-27 and
require their own deploy plus a re-deploy of `disturbance_endpoints.sql`
(which now reads/writes the `obhodId` link).

For a fresh deploy or a re-deploy, run these SQL files in this order
against the same schema where `narcis_uporabniki` and `narcis_organizacije`
live:
```
tools/ords/disturbance_schema.sql           # disturbance tables (TB_MOTNJE, TB_MOTNJE_FOTO, ...)
tools/ords/disturbance_codebook_seed.sql    # global codebook (groups + types)
tools/ords/auth_token_schema.sql            # TB_AUTH_TOKENS (bearer-token store) — BEFORE pkg_tb_auth
tools/ords/disturbance_auth_pkg.sql         # pkg_tb_auth (Basic + Bearer; mint/revoke; needs DBMS_CRYPTO)
tools/ords/walks_schema.sql                 # walk tables + ALTER TB_MOTNJE ADD OBHOD_ID
tools/ords/auth_login.sql                   # ORDS module narcis_app_auth: login (mints token) + logout
tools/ords/disturbance_endpoints.sql        # ORDS module narcis_disturbances (now includes obhodId)
tools/ords/walks_endpoints.sql              # ORDS module narcis_walks
```
All are idempotent. `auth_token_schema.sql` must run BEFORE `disturbance_auth_pkg.sql` (the package body reads `TB_AUTH_TOKENS`). `walks_schema.sql` must run AFTER `disturbance_schema.sql` because its ALTER adds the `OBHOD_ID` column + FK on `TB_MOTNJE`. Endpoint scripts can be deployed in either order relative to each other; all expect the schema files to be in place.

**Bearer-token rollout (added 2026-05-27; deployed to ARSO prod 2026-05-28, 7/7 smoke-tested).** Only three of the files above carry this change: `auth_token_schema.sql`, `disturbance_auth_pkg.sql`, `auth_login.sql`. The disturbance/walks endpoint modules do NOT need redeploying — `pkg_tb_auth.authenticate`'s signature is unchanged.

**Production deploy path.** Production NarcIS (`narcis.gov.si`, ARSO-operated) is reached via **APEX SQL Workshop in the browser** as the `NARCIS` schema; there is no SQLcl connection to prod. Open SQL Workshop → **SQL Scripts** → upload each file and run in order:
1. `tools/ords/auth_token_schema.sql`
2. `tools/ords/disturbance_auth_pkg.sql`
3. `tools/ords/auth_login.sql`

After step 2, verify the package compiled (the `SHOW ERRORS` directives in the file produce output Workshop may not surface in-line; this query always works):
```sql
SELECT name, type, line, text FROM user_errors
 WHERE name = 'PKG_TB_AUTH' ORDER BY sequence;
```
Empty result = clean compile. `PLS-00201` on `DBMS_CRYPTO` means the schema is missing `EXECUTE ON SYS.DBMS_CRYPTO`; request the grant (one-time, from a privileged user) and re-run step 2. After step 3, sanity-check that both templates exist in the new module:
```sql
SELECT name, base_path FROM user_ords_modules WHERE name = 'narcis_app_auth';
SELECT uri_template FROM user_ords_templates
 WHERE module_id = (SELECT id FROM user_ords_modules WHERE name = 'narcis_app_auth');
```
Expect base path `app-auth/` and templates `login` + `logout`.

If a separate IGEA dev instance is available via the `Narcis razvoj IGEA` SQLcl connection, the same three files run there with `@tools/ords/<file>.sql`.

**Backward-compatible.** The change is additive: `pkg_tb_auth.authenticate` still accepts `Basic`, login still works for currently-installed app builds, the disturbance/walks endpoints are untouched. The Bearer path activates only when a new app build calls it. Rollback per file:
- `DROP TABLE tb_auth_tokens PURGE;` reverts the table.
- Redeploy the previous git revision of `disturbance_auth_pkg.sql` (`CREATE OR REPLACE` overwrites cleanly) to revert the package.
- Redeploy the previous `auth_login.sql` to revert the ORDS module.

After deploying:
- `bash tools/ords/test_auth_login.sh` (with creds) — failure paths + the 200 success path + the **bearer-token lifecycle** (mint → `Bearer` GET /disturbances/ → logout revoke → revoked-token 401). Creds: the demo account; its password is in the owner's password manager, not in a repo file. For **dev**, point it at the dev ORDS host, e.g. `APP_AUTH_URL=<dev>/app-auth/login APP_DISTURBANCES_URL=<dev>/disturbances/ APP_AUTH_EMAIL=... APP_AUTH_PASSWORD=... bash tools/ords/test_auth_login.sh`; for **prod** the script's defaults (narcis.gov.si) apply.
- `bash tools/ords/test_disturbances.sh` (with creds) for the disturbance lifecycle.
- `bash tools/ords/test_walks.sh` (with creds) for the walk lifecycle (POST 3-point walk → idempotent re-POST → GET list → GET points → PUT name+notes → DELETE → 404 checks).

## 11. Regenerating the App Icon
The launcher icon is a stylized white six-petal narcissus (yellow cup, red rim) on a forest-green rounded square — drawn from the app's brand cue (narcis = narcissus / *Narcissus poeticus*) and the theme seed `#388E3C`. Source PNGs live under `assets/icon/` and are not hand-drawn — they're generated from [tools/icon/build_icon.py](../tools/icon/build_icon.py) so any tweak (color, petal count, cup proportions) is a code edit, not a graphics-editor round-trip.

To regenerate after editing `build_icon.py`:
```bash
python3 tools/icon/build_icon.py            # rebuild assets/icon/*.png
dart run flutter_launcher_icons             # fan out to android/res/* + ios/Runner/Assets.xcassets/AppIcon.appiconset/*
```

`flutter_launcher_icons` config lives at the bottom of `pubspec.yaml` (adaptive icon: foreground PNG + `#2E7D32` background; iOS alpha stripped per Apple guidance). Pillow is the only Python dependency for the source-PNG step; no Dart packages need re-resolving unless the launcher-icons version is bumped.

## 12. Login Background Photo
The login screen renders `assets/images/login_bg.jpg` full-bleed. The full-resolution camera original is checked in at `tools/icon/sources/login_bg.jpg`; the bundled asset is a downsampled JPEG produced by [tools/icon/build_login_bg.py](../tools/icon/build_login_bg.py) (1800 px longest edge, quality 78, ~400 KB — ~6× smaller than the original, no visible difference behind the gradient + translucent fields).

To replace the photo: drop a new full-resolution JPEG at `tools/icon/sources/login_bg.jpg`, then:
```bash
python3 tools/icon/build_login_bg.py
```

The login screen's `Image.asset` falls back to a solid `#2E7D32` panel via `errorBuilder` if the file is missing, so the app still launches on a fresh clone before the asset is added — useful for CI / fresh-machine bootstrap, not as a long-term default.

## 13. Območja Layer (TB-47 — built 2026-11-04, not yet released)
From the next release the Območja overlay comes from narcis-vibed on the VPS, not the NarcIS GeoServer (ARCHITECTURE §10.2). The Play build 1.14.0+24 still reads GeoServer.

- **Logs:** `[zos] <tone> style <version> on` when a style takes effect; `[zos] style check failed: …` when the VPS cannot be reached (the device's last copy stays on); `[zos] renderer: …` when the phone's renderer skipped part of the style.
  ```bash
  ~/Library/Android/sdk/platform-tools/adb logcat -v time '*:S' flutter:I | grep '\[zos\]'
  ```
- **The layer stays blank:** the first start needs the network (no style on the device yet). After that the device's copy is used offline, but only tiles already in the cache draw, and identify needs the network.
- **A web style or tileset change** reaches the phone as a new `metadata.version`: on the next start, basemap switch, app resume or failed tile read. The phone then reopens the archive and starts a fresh tile cache folder.
- **Drift guard, phone half.** It checks that the served style still goes through the phone's renderer whole:
  ```bash
  ZOS_LIVE=1 flutter test test/zos_render_style_test.dart
  ```
  Without `ZOS_LIVE=1` it checks the fixtures in `test/fixtures/zos/` (the live style of 2026-11-04). A failure means the web style uses something `vector_tile_renderer` 6.1.0 skips. Fix it in narcis-vibed (its `verify-zos-style-phone.ts` should have failed too) or teach `zosRenderStyle` the new form.
- **Changing the phone's conversion or dot drawing** (`lib/data/zos_render_style.dart`, `zosSpriteStyle`): bump `kZosRendererRevision`. Otherwise phones keep showing raster tiles cached under the old revision.
- **Probe the VPS side:**
  ```bash
  curl -sS -D - -o /dev/null "https://narcis.alittis.com/api/layers/zos-style?tone=light" | grep -iE "^HTTP|^etag"
  curl -sS "https://narcis.alittis.com/api/layers/detail/401" | head -c 200
  ```
