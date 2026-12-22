# Backlog — Terenska beležnica

Single source of truth for feedback, bugs, and tasks. Read at the start of every
session, alongside the other `project/*` docs. Seeded 2026-06-03 from the May 2026
field-test feedback (`Vtisi testne aplikacije motenj`).

## How this works

- **ID** — `TB-N`, stable and never reused. The number matches the order items were
  first captured; new items take the next free number.
- **Type** — `🐞 Bug` · `✨ Enhancement` · `❓ Needs discussion` · `🔧 Chore`
- **Priority** — `P1` soon · `P2` planned · `P3` nice-to-have
- **Status** — `Triage` → `Todo` → `Doing` → `Blocked` → `Done`
  - `Blocked` = waiting on a decision; the open question lives in the item's
    **Discussion** field. Resolve it in a session, write the answer there, flip to `Todo`.
- **Lifecycle** — capture (`Triage`) → set type + priority → `Todo` or `Blocked` →
  `Doing` → `Done`. When an item ships, its commit message starts with `TB-N:` so the
  backlog and git history point at each other. Done items stay below for traceability.
- **Priorities below are a draft** proposed by Claude — overrule freely.

---

## Open

### TB-66 · Unsent records and walks can be lost when the phone's store file is damaged
`🐞 Bug` · `P1` · `Doing` (fixed on `main` 2026-12-22, **not released**: ships with the next version) · Reporter: Claude (2026-12-22, claude general CG-43 gap 5)
- **Problem (up to v1.21.0+31):** `LocalStore` (`motenj_store.json`) and `WalksLocalStore` (`walks_store.json`,
  `active_walk.json`) write the file in place, and their `load()` turns any read error into an empty list, or no walk.
  The app then starts as if nothing were saved, and the next save writes that over the damaged file. A record or walk
  not yet sent exists only there, so it is gone, with no message. Queued deletes (TB-2) are gone too, and so are photos
  still waiting on a record already sent: the record comes back with the next pull, without them.
- **When:** the app dies before the next save puts the file right, and
  1. it died while the file was being written; or
  2. two saves overlapped and the later list was the shorter one, which leaves the end of the longer one after it; or
  3. two saves overlapped and the older list landed last. The file can then be whole, with the new record missing.
- **Evidence:**
  - **Android emulator, 2026-12-22:** a process killed 24 times while saving without a pause. Written the old way, the
    file was broken 7 times, each time empty; through the new store, never.
  - **Mac, the old stores, overlaps in the app's own order (a new record added during another save), about 58,600
    tries:** the older list landed last 226 times (0.6% with 1 record, 0.07% with 20). In 222 the new record was only in
    the text after the list, and in 4 it was gone.
  - These prove the mechanism, not how often it happens to wardens: the tests save without a pause or start two saves at
    once. No report of vanished records that points here was found in this backlog.
- **Fixed:** ARCHITECTURE §13, *The store files survive a crash*. Also found and fixed on the way: records of a walk
  that could not be read would have been refused by the server for ever (500), so they now go without it, as TB-55 does.
- **Decided by Claude, open to change:** the text after a whole list is dropped, not searched for unsent records, because
  a deleted record or the previous account's data looks the same there. This matters once, for a file left by an older
  version; the new store cannot produce one.
- **Also Claude's decision:** after a damaged walk list, an unsent record whose walk is no longer on the phone is unlinked
  at start-up, without asking the server. If that walk had in fact been sent, the record arrives but loses its link to it.
  The hot-spot rule (TB-39: only the server's answer unlinks) is stricter; here the server's answer is a 500 for ever.
- **Proof:** 25 new tests on the real stores (suite 370 passed + 1 skipped), 13 of the first 16 failing against the old
  code; 21 rules of the fix broken one at a time: 20 caught, and the last one after a test was added for it. `test/fixtures/stores/` holds files written by the v1.21.0+31
  stores. Android emulator, debug build against a local stub: a cut records file and a cut active walk (3 readable
  records sent, the notice shown), an empty file, a walk of 40 points killed midway and restored whole, and a logout that
  leaves no copy. A walk ended 12 times and paused 12 times with a point arriving every 15 ms: none came back, no pause
  was lost. The recorder ran in its real service with simulated positions, not GPS. The stub and test programs are
  in gitignored `misc/tb66-check/`.
- **Not tested:** a real phone, a power cut (the flush is there for it), iOS, and a long walk: every point rewrites and
  flushes the whole walk, so a drive of thousands of points costs the most.
- **Primož's technical description (narcis-vibed NV-738):** no change needed. It says local data is deleted at logout,
  and that holds for the set-aside copies too.
- **To close:** release as a new version on the Play closed track, then check on the A56 that records and a walk saved by
  the old version are still there after the update, and record one long drive (size of the
  track, battery, no gaps).

### TB-67 · One malformed record in the server's list stops the whole download, without a message
`🐞 Bug` · `P3` · `Todo` · Reporter: Claude (2026-12-22, claude general CG-43 gap 5)
- **Problem:** `fetchRecords`, `fetchWalks` and `fetchWalkPoints` read the answer with unchecked casts. A missing field
  throws a `TypeError`, and a 200 that is not JSON a `FormatException`. `_pullRemote` and `_pullRemoteWalks` catch only
  `RemoteApiException`, so the error ends `syncAll` there: a bad walk also stops the records and the hot spots, a bad
  record the hot spots. The person sees nothing, and TB-59 does not count it.
- **Not lost:** unsent work goes out before the download, so it still arrives. Shown on the app's own `init()` path with
  a fake server, 2026-12-22.
- **Likelihood:** low. The server is ours (narcis-vibed): its database requires every field the phone needs in a record
  and in a walk (`NOT NULL`), and it refuses a record filed without them.
- **Wanted:** skip an entry that cannot be read, as `Hotspot.listFromJson` already does, and keep the local copy of it;
  treat a body that is not a list as a `RemoteApiException`, so that TB-59 counts it.
- **Careful:** a skipped record must still count as known to the server, or `_mergeRemoteIntoLocal` would drop the
  phone's copy.

### TB-68 · Write `project/DESIGN.md`: this app has a UI and no design system on paper
`🔧 Chore` · `P3` · `Todo` · Reporter: Claude (2026-12-22, noticed in TB-66)
- **Problem:** the owner's global rule (2026-11-30) asks every app with a UI for a `project/DESIGN.md`. This one has none;
  its UI rules are spread over ARCHITECTURE §10.3, §14, §15 and the code.
- **Wanted:** from the `repo-bootstrap` template: surfaces, colours and markers, the shared widgets (dialogs, sheets,
  filter pills), the wording rules (vikanje, *Razumem* on a notice), the owner's standing decisions, the accessibility
  floor (large text on a small phone, tested since TB-43). Then name it in `CLAUDE.md`'s list.

### TB-65 · Izvedena opravila — record executed land-management tasks from the field (narcis-vibed NV-721, NV-717) · P1 · Todo
- **Required** (TRŠCA projektna naloga §2.2 app 1, owner 2026-12-15: Terenska beležnica is the report's mobile part, Android only; iOS agreed not built yet): record the date and location of executed tasks (mowing, removing overgrowth, mulching), picking the place from a list or by GPS; record the machine's track to form the polygon of the worked area; add notes and photos; work offline and sync.
- **Reuse:** the offline queue and sync model (ARCHITECTURE §13), the obhod GPS tracker (§16–17) for the machine track, the photo pipeline (EXIF stripped).
- **Depends on** the server side, narcis-vibed NV-721 (pick lists, POST, gate). Ships as a minor version on the closed track; `BELEZNICA_APP_MIN_BUILD` is raised only if the server needs it.
- **2026-12-15, later the same day:** for the Phase 2 report the owner put executed tasks on the NarcIS 3 PWA (the TRŠCA module on a phone) and motnje on Terenska beležnica, and decided to build nothing yet. This item stays Todo (narcis-vibed NV-717).

### TB-64 · A record on a hot spot is at the hot spot, not where the warden stood (TB-39 follow-up)
`✨ Enhancement` · `P2` · `Done` (**v1.21.0+31 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-26**; minimum build 31 since 13:25:05 UTC) · Reporter: owner (2026-11-26) · Updated: 2026-11-26
- **Problem:** TB-39's rule of 2026-11-25 kept the warden's own position on a linked record. On 2026-11-26 it showed
  two costs. On the desktop the owner's test record on *ARSO* is a separate point, 15.7 m from the hot spot, and the
  desktop's main map does not draw hot spots, so nothing ties them. A record filed later, away from the place (back
  at the office), carries the office's GPS fix, marked *Natančna*: precise-looking and wrong.
- **Decided (owner, 2026-11-26):** switch. A linked record takes the hot spot's position: *"tapping on the diamond is
  actually similar to selecting a location on the map."* Shaped with the owner: a record's location is either a hot
  spot or a point, never both apart.
- **Built 2026-11-26 (phone only; the server stores whatever the body carries since narcis-vibed `62e5d0df`, so no
  narcis-vibed change and no deploy):**
  - The Karta picker: a tap on a diamond puts the location on it and links it (the ringed diamond marks it, the red
    pin hidden). A tap elsewhere puts the location there and drops the link. A second tap or *Odstrani* drops the
    link and leaves the location on the hot spot.
  - A record started from a hot spot's sheet starts at its point, *Približna* (`FormScreen.initialHotspot`).
  - *GPS* in the form drops the link once a fix arrives; a failed GPS changes nothing. The chip × unlinks only.
  - Picking a hot spot marks the location *Približna*: it is the site, not a fix of where exactly.
- **Proof:** suite **344 passed + 1 skipped** (3 net new in `test/hotspots_test.dart`; the picker and form tests
  rewritten for the new rule). Four guards proven by removal (the diamond moving the location, a map tap dropping the
  link, GPS dropping it, the sheet start on the hot spot). The diamond's tap is checked past flutter_map's double-tap
  window, so the map's own tap cannot undo it. `flutter analyze`: the 18 pre-existing infos.
- **Android emulator, 2026-11-26** (debug build against `misc/tb39-check`'s stub; screenshots and log in gitignored
  `misc/tb64-check/`):
  1. Home map → *Zadrževalnik Rešeto* → *Šifrant*: the form started at the hot spot's point, 45.79450, 14.36120,
     *Približna*, with its chip.
  2. *Karta*: Rešeto ringed and the pin hidden. A tap in the fields dropped the link and put the pin there.
  3. A tap on *Zapornica Nova Karlovica*: ringed, pin hidden, named in the bar. It held past the double-tap window.
  4. Saved: the POST carried its `hotspotId` with the hot spot's own 45.7905, 14.3655 and *Približna* → 201. The
     device's copy was synced, and the hot spot's sheet read *1 zapis*.
  - Not driven: GPS dropping the link. Location Accuracy was declined (the privacy default), so there was no fix; the
    suite's guard covers it.
- **Shipped:** **v1.21.0+31** (built 2026-11-26, `~/Releases/terenska-beleznica-1.21.0+31.aab`; signer and manifest
  verified), **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-26** (commits `8131b2f`,
  `d298dc2`). Release notes in `PLAY_CLOSED_TEST.md` §3.3.
- **Minimum build raised to 31 (owner, 2026-11-26),** so no phone keeps sending the warden's position on a linked record:
  - `BELEZNICA_APP_MIN_BUILD=29` → `31` in the box's `web/.env.local`; `narcis-vibed.service` restarted 13:25:05 UTC
    (`restart-vibed.sh`, clean on try 1). Rollback: set the line back to 29, restart. The copy of the file taken before
    was deleted after the check, since the file holds the app's secrets (narcis-vibed DEPLOYMENT §3.5b).
  - Checked through Caddy: `…/app/v1/disturbances` answers 426 `{"error":"update_required","minBuild":31}` with no
    `X-App-Build`, with 29 and with 30, and 401 with 31; `POST …/prijava` and `…/walks` 401 with 31; `…/nope` 404; the
    site 200; the unit's journal has no warning since the restart.
- **Proved on production 2026-11-26** (owner on the A56 with v1.21.0+31: home map → *ARSO* → *Šifrant*). A read-only
  query on the VPS (`narcis_spike` as `narcis_owner`) shows record `07b4e7e7…` (org 136), observed 13:33 UTC, stored
  13:33:31 UTC and never edited, at *ARSO*'s exact point 46.0652930, 14.5137000, *Približna*, linked to it. The minimum
  build 31 was already live, so only a build 31+ could send it. Counts: 1,617 records, 2 linked (both on *ARSO*, the
  owner's test hot spot, kept on purpose).
- **Consequences:** a hot spot's records stack at its point, under the diamond on the phone's map; its sheet lists
  them. The exact spot within a large hot spot is lost; a warden who needs it files without the hot spot. ~~The owner's
  test record on *ARSO* stays 15.7 m off (nothing on the wire can move a sent record).~~ The desktop's *Uredi zapis*
  moved it onto the hot spot's point at 09:18:46 UTC (narcis-vibed NV-628's production proof). ~~Phones on v1.20.0+30 keep sending the warden's position until they update.~~ Forced: builds below
  31 get the update screen since 2026-11-26 13:25:05 UTC, their queue kept.
- **Also:** a record copies the hot spot's coordinates when it is made, so a hot spot moved later would leave its
  records where it was. narcis-vibed left *move* undecided (NV-622); this now bears on that decision.
- **Follow-ups (narcis-vibed, not edited from here):**
  - Drawing hot spots on the desktop's main map (the owner said yes, 2026-11-26) is paused: with records at the hot
    spot it may not be needed. The owner decides once TB-64 is released. ~~**Released 2026-11-26: the owner's call is
    now open.**~~ **Decided 2026-11-26 (owner): yes**, the desktop still marks hot spots apart from records, and they
    join the filter. Built as narcis-vibed **NV-635**: the phone's orange diamonds on the main map, and a click shows
    that hot spot's records (the *Vroča točka* facet). **LIVE 2026-11-26 14:31:47 UTC** (`ec2f3023`); the phone needs
    nothing. **Proved on production by the owner 2026-11-26** (*"All went as predicted"*); their one follow-up, the
    facet's swatch as a diamond instead of a dot, is LIVE since 2026-11-26 14:47:28 UTC (narcis-vibed `0c598c16`).
  - ~~NV-622's decision line (*"a linked record keeps the warden's own position"*) and the production column comment on
    `beleznica.motnja.vroca_tocka_id` (*"the warden's position as the phone sent it"*) are stale. The server's
    behaviour (it stores the body's coordinates) is unchanged and right. Due when TB-64 is released. The manual
    (`HelpControl.tsx`, *Vroče točke*) states no position rule and needs nothing.~~ **Done by narcis-vibed NV-628
    (2026-11-26):** the production column comment (read back 2026-11-26) and narcis-vibed ARCHITECTURE's hot-spot
    bullets carry TB-64's rule, and the manual's *Vroče točke* paragraph states it. NV-622's decision line stays as
    that Done item's history.

### TB-63 · The record form's dropdowns and the *Tipi motnje* tile header overflow at 320 dp with large text (widget-test font)
`🐞 Bug` · `P3` · `Triage` · Reporter: Claude (2026-11-23, found by the TB-42 narrow-phone check) · Updated: 2026-11-23
- **Problem:** at 320 dp with text scale 1.3, a probe over the whole `FormScreen` reports RenderFlex overflows in four
  places. Measured on code without the TB-42 change and again with it; they are the same four:
  - the *Ukrepanje* dropdown, +428 px;
  - *Zakonska podlaga*, +135 px;
  - *Status obravnave*, +219 px;
  - the *Tipi motnje* tile header Row (`_typesTile`), +16 px.
  The TB-42 change fixed the two overflows on its own path (`_Pill`, the `_section` title) and left these.
- **Unknown:** the widget-test font draws every glyph a full em wide, far wider than Roboto. Whether any of the four
  overflows on a real phone, at the font sizes wardens use, is `STATUS: UNKNOWN – REQUIRES CONFIRMATION`.
- **Want:** check on the A56 with the system font size raised to the maximum. If they overflow there, let the
  dropdowns' selected text ellipsize (`isExpanded: true`) and make the tile header's text `Flexible`. Then add a
  narrow-phone test for the whole form, like the TB-42 ones in `test/vplivi_sredstva_test.dart`.
- **Discussion:** none yet.

### TB-62 · Gradle 8.14 cannot run on Java 25, so Android builds are pinned to Temurin 21
`🔧 Chore` · `P3` · `Todo` · Reporter: Claude (2026-11-20, Android Studio update, claude general CG-28) · Updated: 2026-12-14
- **Problem:** [`gradle-wrapper.properties`](../android/gradle/wrapper/gradle-wrapper.properties) pins Gradle 8.14
  (AGP 8.11.1, Kotlin 2.2.20, target Java 17). Gradle 8.14 runs on Java 24 at most; Java 25 needs Gradle 9.1.0 or
  later (Gradle's compatibility matrix). Android Studio bundles JBR 25 from 2026.1.3 on, and Flutter builds with
  Studio's JBR unless `flutter config --jdk-dir` names another JDK. Since 2026-11-20 it names Temurin 21
  (DEPLOYMENT §2), so the builds work, but on a JDK kept apart from Studio's.
- **Want:** Gradle ≥ 9.1 with an AGP that supports it, so the build runs on Java 25 and the `jdk-dir` pin can go.
  Do it with the next Flutter upgrade (3.41.4 today; flutter_appauth 13 needs 3.44, ARCHITECTURE § sign-in), whose
  own minimum Gradle and AGP versions apply then. Prove it with a release AAB on the emulator and the A56 before the
  next Play upload.
- **Not urgent:** Temurin 21 is an LTS with updates until 2029-12-31 (endoflife.date, 2026-11-20). Flutter has
  published no security advisory for 3.41.x (github.com/flutter/flutter/security/advisories, 2026-12-14).
- **Plan (2026-12-14): Flutter 3.41.4 → the latest 3.50 patch (3.50.3 on 2026-12-14), never 3.50.0.** Sources:
  docs.flutter.dev breaking changes "Raised minimum Android build tool versions", "Flutter Gradle plugin Variant
  API", "Migrate to built-in Kotlin", "Material UI and Cupertino UI", and the 3.50.0 release notes, read 2026-12-14.
  Read the built-in Kotlin and Material guides in full before starting; parts of this plan rest on summaries of them.
  1. **Timing.** This Mac has one Flutter SDK, shared with kolpa_alert_app (KZ-11 there). Once it is on 3.50,
     neither app builds until its Android setup is migrated, so upgrade when neither app has a release or hotfix
     pending, and migrate both in the same session. Kolpa goes first; this app follows.
  2. **SDK.** `flutter upgrade` to the latest 3.50 patch. 3.50.1 fixes three Android regressions of 3.50.0.
  3. **Android build tools.** `flutter upgrade` does not change `android/`. 3.50 rejects AGP below 9.1.1 (template
     default 9.3.1; AGP 10 unsupported) and Gradle below 9.3.1 (template default 9.5.0); it needs Java 17 or later.
     Raise AGP in [`settings.gradle.kts`](../android/settings.gradle.kts) and Gradle in `gradle-wrapper.properties`.
  4. **Kotlin.** [`android/app/build.gradle.kts`](../android/app/build.gradle.kts) applies `id("kotlin-android")`,
     which is rejected with `android.newDsl=true`. Move to AGP's built-in Kotlin per the Flutter guide, or check that
     the plugin still works with the new DSL off; KGP 2.2.20 is below the 2.4.10 Flutter checks when KGP is applied.
  5. **flutter_appauth.** 3.44+ unblocks flutter_appauth 13 (pinned `^12.1.0` today). Optional in this item; if
     taken, prove sign-in on the emulator and the A56 (ARCHITECTURE § sign-in).
  6. **iOS.** 3.50's notes raise "minimum iOS version from 13 to 15" for native assets; the app targets iOS 13.0
     (Runner project). Whether the app's own target must move: `STATUS: UNKNOWN – REQUIRES CONFIRMATION` — settle it
     on the first iOS build.
  7. **Out of scope.** Material and Cupertino are deprecated inside the SDK in favour of the `material_ui` and
     `cupertino_ui` packages (`dart fix --apply --code=migrate_design_widgets`). Warnings only; a separate item.
  8. **Prove and close.** Release AAB on the emulator and the A56. The `jdk-dir` pin is machine-wide: clear it once
     both apps build on Java 25, then update DEPLOYMENT §2 here, DEPLOYMENT §3 in kolpa_alert_app, and the global
     memory note on Temurin 21.
- **Discussion:** none yet.

### TB-61 · Android backup is left at its default, Play Console two-step is unconfirmed, and no code scan covers the app
`🐞 Bug` · `P2` · `Done` (**v1.19.0+29 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-23**; all three parts done) · Reporter: Claude (2026-11-16, security overview of the VPS and the ARSO apps for ARSO management, VPS repo session) · Updated: 2026-11-23
- **Problem, three parts.**
  1. **Android Auto Backup is on by default.** `android/app/src/main/AndroidManifest.xml` sets no `android:allowBackup`,
     `fullBackupContent` or `dataExtractionRules` (checked 2026-11-16). By Android's documented default, an app's
     private folders go into the user's Google backup, `getDir()` folders included. The records, walks and photos are
     in `getApplicationDocumentsDirectory()` (`lib/data/local_store.dart:10`), the `app_flutter` folder. These hold
     disturbance records with exact locations, photos and observer names (ARSO is the controller). Logout deletes them on
     the phone (TB-45, TB-49), but a backup taken earlier stays in the person's Google account and can be restored onto
     another phone. Device-to-device transfer on Android 12+ copies the same folders.
  2. **Play Console two-step sign-in is unconfirmed.** DEPLOYMENT §4 (the accounts table) calls it "strongly recommended", and nothing
     records whether it is on. Whoever holds that account can publish an update to every warden's phone.
  3. **No code security scan**, and the app is not in the monthly scan rotation. The rotation is
     `~/.claude/scheduled-tasks/monthly-security-scan`, recorded in `claude general` CG-17. It lists narcis-vibed,
     arso-obrazci, arso-inv, arso-hidrolog, narcis-MBP and two non-ARSO sites. Dependabot alerts are on (GitHub API 204,
     2026-11-16), and the weekly digest covers every Alittis repo.
- **Want:**
  1. Set `android:allowBackup="false"` and `android:dataExtractionRules` excluding everything, in the next release.
     Check it on the emulator: `adb shell bmgr backupnow si.terenska.beleznica` should report the app as not eligible.
  2. The owner confirms two-step on the Play Console account and records it in DEPLOYMENT.
  3. Add this repo to the monthly scan rotation.
- **Not measured:** whether an existing tester's Google backup already holds records. `STATUS: UNKNOWN – REQUIRES
  CONFIRMATION`. The change stops new backups and does not remove earlier ones.
- **Done 2026-11-23, part 1 (code, unreleased):**
  - `AndroidManifest.xml` sets `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"`.
  - The new `android/app/src/main/res/xml/data_extraction_rules.xml` excludes all nine domains with `path="."` from both
    `<cloud-backup>` and `<device-transfer>`. `fullBackupContent` is not set. minSdk is 30, so Android 11 is the only
    version before 12 that the app runs on. Android's 12 behaviour-change page presents the D2D gap as new in 12, which
    implies `allowBackup="false"` covered transfer on 11. Not tested on an Android 11 device.
  - No plugin sets `allowBackup` in the merged manifest.
- **Proof on the emulator (2026-11-23).**
  - Setup: `Terenska_beleznica` AVD, android-37.0 Play image, debug build `si.terenska.beleznica.dev`. The test followed
    developer.android.com's `test_cloud_backup.sh` / `test_d2d.sh`: install, launch, plant a probe file in `app_flutter`,
    `bmgr backupnow`, uninstall, reinstall, look for the probe.
  - Results:

    | build | cloud (LocalTransport) | device-to-device (D2dTransport) |
    |---|---|---|
    | before (v1.18.0+28 source) | probe **and** `FlutterSecureKeyStorage.xml` backed up and restored | probe **and** `FlutterSecureKeyStorage.xml` backed up and restored |
    | rules only, temporary (`allowBackup` unset) | `Transport rejected package because it wasn't able to process it at the time`, probe absent | `doesn't have any backup data`, probe absent |
    | final (both) | `Backup is not allowed`, probe absent | `doesn't have any backup data`, probe absent |
    | backup by *before*, reinstall *final* (the update case) | probe absent | probe absent |
    | control in the same boot: backup by *before*, reinstall *before* | probe restored | probe restored |

  - The final build's D2D row is why both settings are needed. With `allowBackup="false"` the app still went through
    device-to-device transfer, and only the rules kept it empty.
  - Two traps cost a run each, and `bmgr` reported them as results:
    - A force-stopped app gives `Backup is not allowed` whatever its manifest says.
    - The debug build's ~150 MB `flutter_assets` gives `Size quota exceeded`. The test deleted them before each backup.
  - Release path: a throwaway `flutter build appbundle --release` passed lint, and its packaged manifest carries both
    attributes. The AAB was deleted, since it carried the live 1.18.0+28 version. DEPLOYMENT §3.2 now runs that check
    on every release.
  - Not tested: a real phone, with Google's restore or a maker's own transfer tool.
- **Done 2026-11-23, part 3:**
  - The repo is #6 in the `monthly-security-scan` task's rotation: after narcis-MBP, ahead of the two non-ARSO sites.
    Updated through the scheduled-tasks tool.
  - narcis-vibed and arso-obrazci already have reports, so it comes up after arso-inv, arso-hidrolog and narcis-MBP:
    March 2027 if no month is skipped.
  - `claude general` CG-17, the rotation's only record (the task file is not versioned), has a matching paragraph
    from the same day.
- **Done 2026-11-23, part 2:** the owner confirmed two-step sign-in is on for the Play Console account
  (`admin@alittis.com`), recorded in DEPLOYMENT §4.
- **Shipped:** part 1 is in **v1.19.0+29** (the release's packaged manifest carries `allowBackup="false"` and the
  extraction rules), **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-23**.
- **Discussion:** none yet.

### TB-60 · Zavarovana območja becomes a parent row over Naravni spomeniki and the rest (TB-37 follow-up)
`✨ Enhancement` · `P2` · `Done` (**v1.18.0+28 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-16**) · Reporter: owner (2026-11-13, on v1.17.0+27) · Updated: 2026-11-16
- **Problem:** since TB-37 the picker lists *Zavarovana območja* and *Naravni spomeniki* as two equal rows. Ticking
  *Zavarovana območja* alone draws ZO **without** its natural monuments, and a tap there lists none. That is
  misleading: natural monuments are protected areas, so someone ticking ZO expects them.
- **Want (proposed by Claude, accepted by the owner 2026-11-13):** *Zavarovana območja* as a parent row with a
  three-state checkbox (all / none / some), and two indented rows under it, *Naravni spomeniki* and *Ostala
  zavarovana območja*. Ticking the parent turns both on, or both off when both are on. The rows below keep Matjaž's
  two views (monuments alone, ZO without them).
- **Scope:** the picker only. What the map draws, what a tap lists and `map_layers.json` stay as in TB-37
  (`zo`/`ns`), so there is no migration and no server change.
- **Discussion:** layout described to Matjaž in the TB-37 reply (mail sent by Alexis 2026-11-13), asking whether it
  matches what he meant or whether he wants every ZO class as a filter. **Matjaž agreed 2026-11-16** (reply mail):
  the layout makes sense to him; no filter by every ZO class asked for. Resolved.
- **Built (2026-11-13):** [`obmocja_picker.dart`](../lib/widgets/obmocja_picker.dart) draws
  the parent (`tristate`, "–" when one half is on; a tap on none or some turns both on, on all turns both off) and the
  two indented rows; [`obmocje_sheet.dart`](../lib/widgets/obmocje_sheet.dart) `zosTitle(zo)` is now *Ostala zavarovana
  območja*. `onChanged` reports the whole active set, so a parent tap is one redraw and one `map_layers.json` write
  ([`home_screen.dart`](../lib/screens/home_screen.dart)). ARCHITECTURE *Območja s statusom*.
- **Tests:** `test/obmocja_picker_test.dart`, 5 new (indented under the parent; the parent from none, from some, from
  all; a half alone, the parent following), the two TB-37 ones kept. Two mutations checked: the parent following
  Flutter's own tristate cycle (some → none) and the halves not indented each fail a test. Full suite 290 pass,
  1 skipped.
- **On the emulator (2026-11-13, `misc/tb37-check/` harness, live VPS tiles):** the eight rows fit; ticking *Ostala
  zavarovana območja* shows "–" on the parent and saves `["n2k","zo"]`; the parent then saves `["n2k","zo","ns"]` and
  the monument dots appear, and a second tap saves `["n2k"]`. Screenshots in `misc/tb60-check/`.
- **On the A56 (2026-11-16, owner, Play build v1.18.0+28):** OK — *Ostala zavarovana območja* alone shows "–" on the
  parent; the parent then ticks both rows and the natural monuments appear on the map.
- **Shipped:** **v1.18.0+28**, archived `~/Releases/terenska-beleznica-1.18.0+28.aab` (signed with the upload key);
  **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-16**. No Data safety change.

### TB-59 · The phone counts the sync and upload failures a signed-in person hits and reports them (narcis-racun RN-22 S3)
`✨ Enhancement` · `P2` · `Done` (**v1.17.0+27 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-13**) · Reporter: owner (narcis-racun RN-22, decided 2026-11-11) · Updated: 2026-11-13
- **Problem:** nothing about a failed sync or upload reaches the server — only `debugPrint` to logcat. User support
  cannot see that a warden's records have been failing to send.
- **Want:** count failures per (folded path, kind) on the device and report the counts to narcis-vibed's
  `POST /api/beleznica/app/v1/tezave` after the next successful sync, in the background; narcis-vibed forwards them to
  prijava's problem sink (RN-22 S2) under the account id. Never record contents, coordinates, photos or typed text.
- **Built (2026-11-12):** ARCHITECTURE §9.0 (`POST tezave`) and §13 (*failure counts for user support*).
  `lib/data/tezave_store.dart` (counts per `pot`+`koda`, max 50 kinds, each ≤ 1000, `tezave.json`, owner-tagged,
  send-then-subtract); `lib/data/remote_api.dart` (`RemoteApiException.pot`/`koda`, `foldPath`, `sendTezave`; every call
  threads its URL); `lib/state/app_state.dart` (counted in `_handleSyncException`, plus `photo_lost`/`photo_upload`;
  reported unawaited after a sync whose records pull succeeded; cleared on logout). Kinds: `network`, `http_5xx`,
  `http_<status>` (`http_401`, `http_404`, `http_426`, any other status as its number), `photo_lost`, `photo_upload`.
- **Tests:** `test/tezave_test.dart`, 20 (counting, refused pot/koda, account switch, restart, the cap, send-then-clear
  incl. a failure counted mid-flight, folding, the wire shape, AppState end to end: a 5xx create reported after the next
  sync with nothing of the record, a refused photo upload and a lost photo, no report while the pull fails, a hanging
  report does not hold the sync, logout clears). `logout_guard_test` and `record_delete_test` inject a store with no
  documents directory, as for TB-46 (under `testWidgets` the path_provider call never answers). Full suite 263 pass.
- **Discussion:** `photo_upload` means the file could not be read, so nothing was sent; an upload the server refused is
  counted under the photo path with its HTTP kind. `http_<status>` for statuses outside the brief's list is allowed by the
  route's `koda` regex and by prijava's sink (`lib/racun/tezava.ts`: regex, not an enum) — narcis-vibed must not narrow it
  to an enum, or one such entry makes every report 400 until the counts are cleared.
- **Proof (Android emulator, 2026-11-12, against a local stub of Račun's `/oidc/auth` and the phone API that checks
  `POST tezave` strictly against the contract):** browser sign-in, then a sync whose walks pull got 503 → the report
  `{"tezave":[{"pot":"/api/beleznica/app/v1/walks","koda":"http_5xx","stevilo":1}]}` (stub: contract ok) answered 500 →
  `tezave.json` on the device kept it; a cold start with the 503 still on → reported with `stevilo: 2`, 500, kept as 2;
  the stub fixed → the same report answered 204 and `tezave.json` was gone; one more cold start → walks and records pulled,
  no report. The owner allowed accepting Chrome's first-run Terms for this (*"Yes, accept them"*); Chrome's usage
  reporting was switched off, Google's Location Accuracy declined. Dev app uninstalled afterwards.
- **Waits on:** ~~narcis-vibed's route deployed~~ — **live 2026-11-12** (narcis-vibed NV-567, deployed 07:35 UTC;
  `POST /api/beleznica/app/v1/tezave` without a token answers 401, an unknown path 404, probed 2026-11-12; not yet seen
  answering a real phone). Still owed before upload: the Play **Data safety** update (PLAY_CLOSED_TEST §4.11,
  Diagnostics → collected). The privacy policy, whose list item *"Aplikacija ne pošilja telemetrije, beleženja zrušitev
  ali drugih diagnostičnih podatkov tretjim osebam"* says nothing of these counts, **stays as it is (owner, 2026-11-12)**.
- **Shipped:** **v1.17.0+27**, archived `~/Releases/terenska-beleznica-1.17.0+27.aab` (signed with the upload key);
  **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-13**, after the Data safety form declared
  Diagnostics as collected, purpose *App functionality* (owner). Not yet seen: a real report from a released phone.

### TB-58 · Sign in through Račun NarcIS in the browser (NV-554 P3) — admins with two-step can use the phone again
`✨ Enhancement` · `P1` · `Done` (**v1.16.0+26 ROLLED OUT LIVE on the Play Closed testing track 2026-11-07**; the owner signed in on a real phone through the browser 19:39 UTC) · Reporter: owner (NV-554) · Updated: 2026-11-07
- **Problem:** since narcis-vibed's switch to Račun NarcIS (2026-11-07 16:48 UTC, its NV-554 P2) the installed builds
  sign in through an interim password route that refuses any account owing a second factor with 426 (D-P2-2): the 4
  admins who use the phone cannot.
- **Want:** sign in in the browser (flutter_appauth), so the provider can ask the second factor; offline use and the
  queue unchanged; old builds as P2 left them.
- **Decided (owner, 2026-11-07):** Android today, iOS its own later task (no iOS app exists); a consent screen every
  time (narcis-racun RN-12/RN-18); a sign-in needs signal, staying signed in does not.
- **Built:** ARCHITECTURE §9.0 / §9bis (from 1.16.0). `lib/services/auth_service.dart` (browser step behind
  `BrowserSignIn`, `prijava/koda`, the PBKDF2 cache removed), `lib/state/app_state.dart` (`login({confirmDiscard})`,
  no in-memory password), `lib/screens/login_screen.dart` (one button), `android/app/build.gradle.kts`
  (`appAuthRedirectScheme`), `AndroidManifest.xml` (no empty `taskAffinity`). Tests: `auth_service_test.dart` rewritten
  for the browser flow; the login hint and owner-guard tests follow the new API — 243 pass.
- **Proof (Android emulator, local narcis-racun + narcis-vibed, 2026-11-07):** sign-in + sync; offline cold start stays
  signed in, an offline record syncs later; a lock cuts within 60 s; an admin enrols two-step and syncs; 1.15 → 1.16.0
  upgrade keeps the session and the queue; 1.15 with a two-step account still gets 426. Screenshots in narcis-vibed
  `misc/nv554-p3/`.
- **Rolled out 2026-11-07** (the owner: *"1 & 2 went well"* — uploaded, released, and signed in on the phone).
  Production trace: Račun NarcIS `soglasje` for `terenska-beleznica` and a browser-kind `telefon` session in
  narcis-vibed's `prijava.seja`, both 19:39 UTC. The interim password route for builds ≤ 1.15 retires 30 days later,
  **2026-12-07** (narcis-vibed NV-554).
- **Follow-up 2026-11-09:** Play's *App access* review instructions (PLAY_CLOSED_TEST §4.2) still described the in-app
  password form and the 14-day offline digest; rewritten for the browser sign-in and the consent page. The demo
  account's password changed the same day; the owner updated the Play Console form, and the account (no organisation,
  so `no_org`) was linked to ARSO in NarcIS — sign-in on the phone then passed. The password is kept only in the owner's
  password manager, no longer in plain text in `.credentials.local.md`.
- **Not done:** iOS (the app has never been configured for iOS: bundle id, signing, App Store record — its own task).
- **Open — task hijacking on Android 7–10 (a side review, 2026-11-07):** removing `taskAffinity=""` drops the template's
  partial guard against task hijacking (StrandHogg) on Android 7–10; Android 11+ is patched in the OS, and Android's own
  mitigation is `minSdkVersion 30` (ARCHITECTURE §9bis). Owner: *ship as built, check stats* — read Play Console →
  Statistics → Android version; with no testers on 7–10, raise minSdk to 30 in the next build.
  **Read 2026-11-07 (the owner's screenshot, Play installed audience, 2026-11-05):** 34 installs; the tooltip lists 33,
  all on Android 11+ (16: 17, 13: 8, 17: 4, 11: 2, 12: 1, 15: 1); **1 install is not listed** — unknown whether it is on
  7–10. minSdk 30 waits until that one is identified (Play Console → Statistics as a table, or *Reach and devices*).
  The table (all days since 2026-10-28) is one install short every day; Play shows no further column and no way to list
  it. **Decided by the owner 2026-11-07: *"raise minSdk to 30 in the next build"*** — set in `android/app/build.gradle.kts`
  (`minSdk = 30`, was `flutter.minSdkVersion` = 24); 1.16.0+26 is unchanged. Accepted: if the 34th install is on
  Android ≤ 10, that tester can still install 1.16.0 (browser sign-in) but gets no later update.

### TB-2 · Delete disturbance entries from the phone
`🐞 Bug` · `P1` · `Done` (shipped v1.9.0+18, rolled out on the Play Closed testing track 2026-09-02; **the delete never reached the server on that build** — fixed in [TB-33](#tb-33--delete-never-reached-the-server--ords-400-on-every-bodyless-delete)) · Reporter: Matjaž · Updated: 2026-09-02
- **Scope narrowed 2026-09-02.** This item was "edit / delete". Delete is what the report actually
  needed — duplicates — and it is the clean half: `DELETE :id` sends no body, so none of the
  column-ownership problems arise. **Edit moved to [TB-32](#tb-32--edit-a-disturbance-from-the-phone),**
  which carries an ORDS change and cross-repo coordination. Splitting was a deliberate call, not a
  descoping: see TB-32 for what edit needs and why it is not a UI task.
- **Problem:** In the field, one disturbance was logged several times instead of once
  (reporter suspects weak signal or low battery). There is no way to correct it afterward.
- **Want:** Edit and delete entries from the profile → *Seznam zapisov* list.
- **Context:** Server PUT/DELETE `disturbances/:id` already exist and are smoke-tested
  (ARCHITECTURE §9.3); [`record_list_screen.dart`](../lib/screens/record_list_screen.dart)
  already lists the user's own records. Two distinct sub-tasks:
  1. **Root-cause the duplication.** POST is idempotent on the client UUID, so duplicates
     mean the client minted *multiple* records (multiple UUIDs) — likely a double-tap on
     save or a retry that re-generated the id. Reproduce before fixing.
  2. **Surface delete in the UI, and close the offline gap while doing it.** The old
     `deleteRecord` only reached Oracle when `isOnline && canSync`, and it applied the local
     removal *first* — see the Built note for why that was worse than it sounds.
- **Discussion — sub-task 1 has an answer (2026-09-02, found while building TB-31).** The client had
  **no in-flight guard on save**: `FilledButton.icon(onPressed: _save)` stayed enabled while
  `addRecord` awaited photo materialisation, the optimistic POST *and* the photo uploads — seconds on a
  weak link, which is exactly the "weak signal" condition Matjaž reported. A second tap re-entered
  `_save`, minted a second `_uuid.v4()` and filed a second record. That fits the evidence: POST is
  idempotent on the client UUID, so duplicates require the client to mint multiple ids.
  **Fixed in TB-31** (live in the field from v1.8.0+17, 2026-09-02) — the commit now happens in
  `DetailScreen._handleSave` behind a `_saving` flag with
  the button disabled for the whole await, regression-tested in
  [`preview_before_save_test.dart`](../test/preview_before_save_test.dart).
  ⚠️ **That did not close TB-2.** It removed the most likely *source* of new duplicates; it neither
  proves that was the only source (never reproduced on the reported device) nor gave anyone a way to
  clean up records already in `TB_MOTNJE`. This item is that cleanup path.
- **Discussion — RESOLVED 2026-09-02 (two calls by Alexis):** (1) **delete first, properly queued**,
  rather than edit+delete at once or an online-only version — an online-only delete would be useless in
  exactly the weak-signal situation the bug was reported from; (2) **records the back office has acted
  on are not deletable from the phone**, and the UI says why.
- **Built 2026-09-02** — client-only, **no ORDS/DB/schema change** (`DELETE :id` already existed and was
  smoke-tested, §9.3):
  - **`pendingDelete` on `Disturbance`** ([`disturbance.dart`](../lib/models/disturbance.dart)) — persisted,
    and defaulted `false` when absent so pre-TB-2 cached rows rehydrate.
  - **`deleteRecord` queues instead of applying** ([`app_state.dart`](../lib/state/app_state.dart)): mark
    `pendingDelete`, persist, then drain if online. Returns `true` only when the server confirmed and the
    row was purged, so the snackbar can say *"Zapis je izbrisan"* vs *"Zapis bo izbrisan ob naslednji
    sinhronizaciji"* truthfully.
  - **⚠️ The bug the old version actually had.** It removed the row *and deleted its photo directory*
    immediately, then fired DELETE with no retry. `_mergeRemoteIntoLocal` treats the server as
    authoritative for records known to both sides — so an offline delete **silently undid itself**: the
    next pull found a row the server still had and no local copy, and re-created it, photos and all. The
    naive "just add two buttons" version of this item would have shipped that. Three pieces fix it: the
    `records` getter hides `pendingDelete` rows from every read surface, the merge has an explicit
    `pendingDelete` branch, and the drain runs *before* the pull inside `syncAll`.
  - **A `pendingSync` row queued for delete is never POSTed** — on a flaky link the POST could land while
    the DELETE does not, leaving exactly the orphan the user asked to remove. Safe because
    `RemoteApi.deleteRecord` already accepts 404.
  - **`Disturbance.isLockedByReview`** — true once TB-26's `reviewedBy`/`reviewedAt` are set (web-only
    fields) or `caseStatus` has moved off `'Odprto'`. `RecordActionsMenu` explains rather than deletes;
    the menu item stays *enabled* on purpose, because a greyed-out row tells the warden nothing.
  - Tests: [`record_delete_test.dart`](../test/record_delete_test.dart) — 9 covering the model, the
    lock rule, the offline queue, the confirmed purge, the create-skip, and the row menu. The
    load-bearing one is *"a failed delete stays queued and the pull does NOT resurrect it"*. It needed a
    booted-`AppState` harness (fake local/walks store, auth, connectivity, photo storage + `MockClient`)
    which did not exist in this repo before — **reusable for TB-32.** ⚠️ `pumpEventQueue()` **hangs**
    inside `testWidgets`, where the binding controls time; the harness only drains when online.
    Full suite **142/142**, analyze at the documented 10 pre-existing info lints.
  - **⚠️ Known edge in the lock rule.** `isLockedByReview` keys partly off `caseStatus != 'Odprto'`,
    and the phone's create form still has a `caseStatus` dropdown — so a warden who picks a non-default
    status *at creation* locks their own record against deletion immediately, with no reviewer involved.
    Accepted for now: it fails safe (refuses a delete rather than allowing a bad one) and it is rare,
    since the dropdown defaults to `'Odprto'`. The real fix is [TB-32](#tb-32--edit-a-disturbance-from-the-phone)'s
    open question — if status is web-owned, that dropdown should not be on the phone at all, and this
    edge disappears with it.
  - **Not verified on a device.** Analyzer + tests only.
- **Built into v1.9.0+18** (2026-09-02, archived `~/Releases/terenska-beleznica-1.9.0+18.aab`, signed
  with the upload key). Build exit 0; analyze at the documented 10 pre-existing info lints; suite
  **142/142**; signer cert SHA-256 matches `upload_cert_sha256` with Owner `CN=Terenska beleznica`;
  versionName 1.9.0 in the AAB manifest (1.8.0 absent), versionCode 18 from `packaged_manifests`;
  `com.example` and `ACCESS_BACKGROUND_LOCATION` absent; all four `hardware.camera*`/`location*`
  features present. **Needs no server change** — `DELETE :id` already existed.
- **Shipped:** v1.9.0+18, **rolled out on the Play Closed testing track 2026-09-02**.
- **⚠️ The queue was right; the wire call was not.** On the rolled-out build every `DELETE` failed with
  an ORDS 400, so records vanished from the phone and stayed on the server — see
  [TB-33](#tb-33--delete-never-reached-the-server--ords-400-on-every-bodyless-delete). Worth recording
  what that says about this item's own testing: the queue mechanics were tested thoroughly against a
  `MockClient`, which answers whatever it is told to, so **every test passed while the real request
  shape was rejected by ORDS.** The mechanism was verified; the contract with the server was not.
  Ironically the queue is why nothing was lost — the rows survived and drained once the header was fixed.
  **And it was worse than that:** the harness's mock GET body was latin-1 encoded, so every pull in every
  one of these tests silently never ran — meaning the *"the pull does NOT resurrect it"* test named above
  as load-bearing was passing without executing the merge at all. Found and fixed in
  [TB-35](#tb-35--a-confirmed-delete-still-showed-as-unsynced--and-the-test-that-should-have-caught-it-was-vacuous),
  where both guards were re-verified by removal.
- **Follow-up shipped alongside the fix:** [TB-34](#tb-34--delete-from-the-record-details-view-not-just-the-list-row)
  adds the same delete action to the details view, which is where the reporter points out most delete
  decisions are actually made.
- **✅ Confirmed working end to end on device 2026-09-03**, on v1.10.1+20 — after two defects found on
  rolled-out builds ([TB-33](#tb-33--delete-never-reached-the-server--ords-400-on-every-bodyless-delete),
  [TB-35](#tb-35--a-confirmed-delete-still-showed-as-unsynced--and-the-test-that-should-have-caught-it-was-vacuous)).

### TB-3 · Patrol path accuracy
`🐞 Bug` · `P2` · `Done` (shipped 1.3.1+12) · Reporters: Tomaž, Matjaž · Updated: 2026-06-22
- **Problem:** Walk (obhod) track points scatter off the actual road/path even with good
  GPS reception. Sample bad track received 2026-06-22 (zigzag / V-dips off a forest road).
- **Context:** The *recorded* track is captured in the background isolate
  [`walk_task_handler.dart`](../lib/services/walk_task_handler.dart) (not `home_screen.dart`,
  whose stream only drives the live user dot + halo). Each accepted fix is stored raw and
  POSTed once at walk end (`walks/` — points are write-once server-side; the `NATANCNOST`
  column keeps each point's accuracy). The home map draws the polyline by connecting raw
  points 1:1 in `_buildPolylines` ([`home_screen.dart`](../lib/screens/home_screen.dart)) —
  no smoothing or simplification.
- **Root cause (2026-06-22):** Three things compound:
  1. **Accuracy gate too lenient.** `_maxAccuracyMeters = 50` ([`walk_task_handler.dart:42`](../lib/services/walk_task_handler.dart))
     accepts any fix with reported horizontal error ≤ 50 m. That gate was calibrated to reject
     wifi/cell triangulation (ARCHITECTURE §Walk-tick filter), not to guarantee footpath-level
     precision. Under forest canopy, 20–45 m *real GPS* fixes are routine — they pass the gate
     and plot well off the path.
  2. **"Good reception" ≠ good accuracy.** The reporter's "dober sprejem" reflects
     satellites-in-view; `Position.accuracy` (the 68 % confidence radius, inflated by canopy
     multipath) is what governs scatter. Per-point accuracy is recorded but only used to size
     the dot halo, never to gate the recorded track.
  3. **No smoothing/simplification.** Points are connected raw; with a 5 m `distanceFilter`
     the lateral jitter is on the order of the step size, so the line weaves.
  - **Nuance:** Some off-path excursions are *real* — the supervisor stepping off the road to
    a disturbance (note the V-dips toward the red markers in the sample). Aggressive hard
    filtering / snap-to-road would wrongly erase legitimate detours; prefer a relative accuracy
    gate + gentle smoothing over a hard cliff.
- **Empirical (2026-06-22, pulled via ORDS `GET /walks` + `/points`; 7 walks ≥30 pts, 3190 fixes):**
  The problem is **bimodal**, which is exactly why users say "occasionally":
  - **6 of 7 walks are clean** — median accuracy 4–8 m, p90 ≤ 10 m, ≈0 % of fixes over 15 m, ~0
    positional jumps. No problem here.
  - **1 walk was pathological** (branka, 2026-05-05, 2488 pts): median **24 m**, p90 **44 m**, max
    pinned at the 50 m gate ceiling; **76 %** of fixes > 15 m, **48 %** > 25 m; ~400 implied teleports
    (>2.5 m/s) and ~840 zig-zag reversals. The whole walk rode at the ceiling — a phone stuck on
    coarse/fused location or a route under unbroken canopy, not random jitter. (The 5 m distanceFilter
    also inflates the point count: noise keeps tripping the 5 m threshold while barely moving.)
  - A **≈20 m gate cleanly separates the two populations**: clean walks lose ≈0 %, the bad walk loses
    the majority. Teleport-segment endpoints skew worse (median 26 m) than calm ones (17 m), so scatter
    tracks accuracy as expected.
  - **Implication:** the 50 m gate is the main miss — calibrated to reject wifi/cell, not to guarantee
    path precision, so it passed an entire ceiling-riding walk. Filter at **render time** (keep raw on
    the server — points are write-once and the honest record matters), not at capture.
- **Recommended approach (was option b, now data-backed):** render-time accuracy filter at ≈20 m +
  gentle polyline smoothing/simplification on the survivors; raise capture to
  `LocationAccuracy.bestForNavigation` (forces continuous GNSS — heads off the coarse-location case for
  future walks); optionally a per-walk "GPS was weak" indicator so a ceiling-riding track isn't drawn as
  authoritative. Not snap-to-road (heavy, external dep, and it would erase the real off-path detours to
  disturbances). Diagnostic data + scripts in the session scratchpad (`narcis-walks/`).
- **Implemented (2026-06-22, in source — pending commit + release build):** New pure helper
  [`track_polish.dart`](../lib/services/track_polish.dart) (`polishTrack`): drops fixes > 20 m accuracy
  (null-accuracy fixes kept), then a centred moving average (window 5) over the survivors. Wired into
  both map views — `_buildPolylines` (active + historical) in
  [`home_screen.dart`](../lib/screens/home_screen.dart) and the detail map in
  [`walk_detail_screen.dart`](../lib/screens/walk_detail_screen.dart), each guarded so a track that
  collapses below 2 points isn't drawn. Recording stream bumped to `LocationAccuracy.bestForNavigation`
  ([`walk_task_handler.dart`](../lib/services/walk_task_handler.dart)). Raw points untouched (write-once,
  so the change is tunable/reversible). Validated on real data: the 20 m cut keeps 100 % of the 6 clean
  walks and 40 % (1001/2488) of the pathological one. 7 new unit tests
  ([`test/track_polish_test.dart`](../test/track_polish_test.dart)); `flutter analyze` clean (no new
  issues), suite 50/50. ARCHITECTURE §Walk-tick filter updated. Deferred (not in this scope): the
  per-walk "GPS was weak" indicator.
- **Shipped:** Built into **v1.3.1+12** (2026-06-22, archived `~/Releases/terenska-beleznica-1.3.1+12.aab`);
  rolled out on the Play Closed testing track 2026-06-22 (v1.3.1+12). (Committed earlier as `d9aec82`.)

### TB-4 · Default disturbance location to the device's current position
`✨ Enhancement` · `P2` · `Done` (shipped v1.12.0+22; rolled out on the Play Closed testing track, confirmed 2026-10-13) · Reporters: Tomaž, Matjaž · Updated: 2026-10-13
- **Problem:** Setting an accurate location takes two manual steps — the app offers an
  approximate point, the satellite icon refines it (step 1), and a manual map tap gives the
  exact spot (step 2).
- **Related symptom (raised 2026-06-22, maintainer):** On the disturbance form's "Karta"
  picker the blue GPS dot and the red selection marker don't always overlap on open. Same root
  cause — the picker seeds the red marker from the map's viewport centre, not the live device
  fix — so this is folded in here rather than a separate item.
- **Want:** Make step 1 automatic so the new entry defaults to the phone's current position
  (the blue device dot); keep the manual map tap as an optional fine-tune. Tomaž's wording:
  "the app should first offer, as the disturbance location, the location where the phone is
  at that moment." **Acceptance:** the picker's red marker sits on the blue dot on open and
  diverges only once the user taps to fine-tune (post-tap divergence is intentional — the
  disturbance may be off the path from where they stand).
- **Context:** Entry/refine flow lives in [`form_screen.dart`](../lib/screens/form_screen.dart)
  and [`location_picker_screen.dart`](../lib/screens/location_picker_screen.dart);
  `locationAccuracy` is `Natančna` / `Približna`. The non-overlap is concrete: `_pickLocation`
  ([`form_screen.dart:134`](../lib/screens/form_screen.dart)) opens the picker with
  `initialLocation = _pickedOnMap ? _location : widget.mapCenter` — the **map centre**, not the
  device fix (even though `_location` was itself seeded from `initialLocation` at "+" time). The
  picker fetches the blue dot independently via `_refreshUserLocation`
  ([`location_picker_screen.dart`](../lib/screens/location_picker_screen.dart)), so red = map
  centre and blue = live GPS. Fix = seed the picker's marker from the live fix (pass the device
  location through instead of `mapCenter`). The live fix already exists on the home map
  ([`home_screen.dart`](../lib/screens/home_screen.dart) `[gps]` stream). Self-contained UX change.
- **Discussion:** Is the non-overlap on purpose? Initially no (they should coincide); after a
  manual tap yes (the offset is deliberate). This enhancement makes them overlap on open without
  removing the fine-tune.
- **Found when building it (2026-10-12):** the first half was already true. Since the two-path entry
  (`859ff6c`, 2026-04-27) the "+" locks the device fix, and the form opens with it as `Natančna`
  (ARCHITECTURE §14). The only remaining defect was the picker opening on `widget.mapCenter`.
- **Fixed (2026-10-12):** `FormScreen._pickLocation` opens the picker on `_location` (the fix from "+",
  or an earlier map pick) and falls back to the map centre only when the record has no location at
  all. The red marker therefore starts on the record's location, which is the blue dot unless the
  warden has walked on since "+".
  - The seed is the record's location, not a fresh fix, on purpose. A fresh fix would silently move
    the record to wherever the warden now stands, undoing the GPS lock at intent time.
  - *Potrdi* without a tap now leaves the record as it was. Before, it moved the record to the map
    centre; with the new seed it would only have downgraded a GPS fix to `Približna`.
  - `_pickedOnMap` was left with no reader and is removed.
- **Verified:** `test/location_picker_seed_test.dart` (4 tests), each running through to the saved
  record: the picker opens on the fix, not the map centre; *Potrdi* with no tap keeps the fix and
  `Natančna`; a tap moves the record to `Približna`, and a second visit opens on the pick; with no fix
  the picker opens on the map centre and confirming it sets the location. **Checked by removal:** on the
  old `_pickLocation` the first two fail. Full suite 182/182; `flutter analyze` at the documented 10
  info lints.
- **Still to check on a device:** that the red marker and the blue dot coincide when *Karta* opens.
- **Shipped:** **v1.12.0+22**, archived `~/Releases/terenska-beleznica-1.12.0+22.aab` (signed with the upload key); **rolled out on the Play Closed testing track**, confirmed by the owner 2026-10-13.

### TB-6 · Filter the Motnje layer — age / author / observed-date window
`✨ Enhancement` · `P2` · `Done` (shipped v1.5.0+14; rolled out on the Play Closed testing track 2026-06-24) · Reporters: Tomaž, Rudi · Updated: 2026-06-24
- **Problem:** In places there are so many points they obscure the map and hurt readability; wardens want
  to narrow the Motnje layer to the entries they care about.
- **Want (clarified 2026-06-24, maintainer):** Not a plain on/off — a **filter on the Motnje layer**,
  opened like the Območja picker, choosing which disturbance markers show by **(1) age/colour** (the
  red/orange/blue buckets), **(2) author**, and **(3) a two-sided date-range slider**. This **supersedes the
  original "visibility toggle" framing** and **merges most of TB-18** (its year→date and reporter→author
  dimensions); only TB-18's **disturbance-type/category** dimension is left out of this pass.
- **Note on "historical":** the 703 Notranjski legacy records were migrated into `TB_MOTNJE` on 2026-05-22
  (the old "Zgodovina" chip removed then), so they now render as ordinary aged-🔵 Motnje markers — i.e. the
  "historical clutter" the reporters meant. Hiding the 🔵 *Starejše* bucket declutters them directly. (The
  `showLegacy`/`legacyRecords` layer is now vestigial dead code — separate cleanup, not part of this.)
- **Implemented (2026-06-24, in source — pending commit + release build):** New pure helper
  [`disturbance_filter.dart`](../lib/data/disturbance_filter.dart) — `AgeBucket`/`ageBucketOf` (≤31 d recent,
  ≤365 d mid, older old), `MotnjeFilter` (age buckets ∩ authors ∩ inclusive observed-date window,
  AND-composed; `isActive`, `matches`) + `authorsIn`/`observedSpan`. The marker colour
  ([`basemap.dart`](../lib/widgets/basemap.dart) `recordMarkerColorForAge`) now derives from the **same**
  `ageBucketOf`, so the legend and the filter can't drift. New
  [`motnje_filter_sheet.dart`](../lib/widgets/motnje_filter_sheet.dart) `showMotnjeFilterSheet` — a bottom
  sheet (mirrors the Območja picker; live-pushes each change so the map redraws behind it) with age
  checkboxes (colour-dotted), single-select author rows (Vsi / "(jaz)" / colleague — single-select sidesteps
  the empty=all-vs-none ambiguity; the model is a `Set` so it can grow to multi later), a month-granularity
  `RangeSlider` (emits on drag-end), a live "Prikazanih: N od M" count, and Ponastavi. Wired into
  [`home_screen.dart`](../lib/screens/home_screen.dart): a **separate "Filter" chip** (funnel icon,
  `selected` when `isActive`, enabled only while Motnje is shown — the Motnje chip keeps its one-tap on/off,
  maintainer's pick) opens the sheet; `_buildMarkers` skips records failing `_motnjeFilter.matches`.
  Widget-local, not persisted (matches the other toggles); no model/backend/deps change. 16 unit tests
  ([`disturbance_filter_test.dart`](../test/disturbance_filter_test.dart)) + 4 widget tests
  ([`motnje_filter_sheet_test.dart`](../test/motnje_filter_sheet_test.dart)); `flutter analyze` clean (10
  pre-existing info lints, no new); full suite **91/91** (was 71). ARCHITECTURE §10.3 added.
- **Update (2026-06-24):** the disturbance-**category** dimension (the last TB-18 piece) is now also built
  into the sheet — multi-select over the groups present in the data, OR-within-dimension — closing TB-18.
  The date-slider/age-bucket temporal overlap is handled by AND + the live count (both default to "all" =
  no-op).
- **UX revision (2026-06-24, maintainer):** dropped the separate "Filter" pill — the **Motnje chip now opens
  the sheet directly** (same chip→sheet pattern as Območja). The layer show/hide moved into the sheet as a
  **Prikaži na zemljevidu** master switch at the top; the chip stays highlighted while the layer is shown.
  `_TopChrome` lost the `filterActive`/`onFilterTap` params (`onMotnjeToggle` → `onMotnjeTap`); the sheet
  gained `showMotnje`/`onShowChanged` + a master-switch widget test (suite **98/98**).
- **Shipped:** Built into **v1.5.0+14** (2026-06-24, archived `~/Releases/terenska-beleznica-1.5.0+14.aab`,
  signed with the upload key); rolled out on the Play Closed testing track 2026-06-24.

### TB-8 · Pause / resume an active patrol
`✨ Enhancement` · `P2` · `Done` (shipped v1.12.0+22; rolled out on the Play Closed testing track, confirmed 2026-10-13) · Reporter: Damjan Intihar · Updated: 2026-10-13
- **Problem:** A supervisor patrols several locations in one day with other duties in
  between; today the only controls are start and end. Damjan worked around it by recording
  several separate walks.
- **Want:** A pause (temporary stop) of point recording between start and end, within a
  single walk.
- **Context:** Purely client-side — `TB_OBHODI` start/end and points are write-once on the
  server, and points are only POSTed at walk end (STATE.json `walks_schema`). So a pause is
  just "stop appending track points while paused, keep the session open" in
  [`home_screen.dart`](../lib/screens/home_screen.dart) / [`app_state.dart`](../lib/state/app_state.dart).
  No backend change. Decide how a gap renders in the track polyline (break vs. straight line).
- **Decided (owner, 2026-10-12):**
  - **Control:** a mini button above the stop button, one tap each way. Rejected: putting *Premor* in
    the end sheet, which costs two taps.
  - **Gap:** keep TB-22's 200 m rule. Rejected: a time-based break, which would change how every walk
    draws, GPS dropouts included.
  - **A record captured during a pause:** the capture is untouched, and after the save the map shows
    *"Zapis je shranjen. Obhod je v premoru."* with a *Nadaljuj* action. Rejected: auto-resume on "+",
    which restarts GPS unasked and can record a stretch meant to be left out; and a question before
    the capture, which blocks the fastest path in the app. The record links to the walk either way,
    so a forgotten resume costs only track line, never the record.
- **Fixed (2026-10-12):** see ARCHITECTURE §17, *Pause / resume (TB-8)*.
  - **Pausing stops the recording service.** No GPS and no notification while paused, and the
    handler isolate is untouched. The walk stays open in `active_walk.json` with a local-only
    `Walk.pausedAt`, which survives an app kill.
  - **Records captured during a pause still link to the walk.**
  - **A walk ended while paused ends at the pause.**
  - **No wire change** (the "pure copy" rule for TB-46): `pausedAt` is never sent, so a walk's duration
    still includes its pauses. A pause-free duration needs a server field, so it waits until after
    the Postgres move.
- **Verified:** `test/walk_pause_test.dart` (7 tests), on the real `AppState` with the foreground-service
  channel faked:
  - pausing stops the service and keeps every point, including ones that reached only the file;
  - resuming restarts it on the same walk, with the file unpaused first;
  - a paused walk stays paused across a restart, while a recording one is still restarted;
  - a walk ended while paused has `endedAt = pausedAt`, and the POST body has no `pausedAt`;
  - a record captured during a pause links to the walk and does not resume it;
  - the local JSON round trip.
  - Also `form_preview_flow_test`: a save returns `true` to the form's opener, which the reminder keys on.
- **Checked by removal:** each guard, removed alone, fails its test: the `init()` branch, `endWalk`'s
  `endedAt`, `pauseWalk`'s file re-read, `resumeWalk`'s save before starting, `addRecord`'s walk link,
  and the form's `pop(true)`. Full suite 197/197; `flutter analyze` at the documented 10 info lints.
- **Still to check on a device (A56):**
  - the button's place above the stop button;
  - that the notification goes away on pause and comes back on resume;
  - that a pause survives the screen being off and the app being swiped away;
  - the reminder after saving a record during a pause, and its *Nadaljuj*.
- **Wording left as is:** the TB-45 and TB-48 dialogs list an open walk as *"obhod, ki se še snema"*,
  which is slightly off for a paused one.
- **Shipped:** **v1.12.0+22**, archived `~/Releases/terenska-beleznica-1.12.0+22.aab` (signed with the upload key); **rolled out on the Play Closed testing track**, confirmed by the owner 2026-10-13.

### TB-9 · NULL entry — record a patrol with no disturbances
`❓ Needs discussion` · `P3` · `Blocked` · Reporter: Rudi · Updated: 2026-06-03
- **Problem:** On a patrol where nothing is found, there is no way to record the *absence* of
  disturbances. Over repeat visits to the same points, "when there were none" is itself useful
  data.
- **Context:** A walk with zero linked disturbances is already representable (`disturbanceCount`
  can be 0). Open question is the data model: is a zero-disturbance walk enough, or do they
  want an explicit "no disturbance observed" marker at specific recurring points?
- **Discussion:** Clarify the unit of "nothing here" — per walk, or per monitored point? That
  decision drives whether this is a UI affordance over existing walks or a new record kind.
  **2026-10-12:** [TB-39](#tb-39--hot-spots-vroče-točke--recurring-named-points-that-collect-records-over-time)'s
  hot spots are exactly the "monitored point". Revisit this once hot-spot phase 1 exists.
- **Shipped:** —

### TB-12 · Search the disturbance-type codebook
`✨ Enhancement` · `P2` · `Done` (shipped v1.4.0+13; rolled out on the Play Closed testing track, confirmed working 2026-06-24) · Reporter: Matjaž · Updated: 2026-06-24
- **Problem:** Picking a disturbance type means scrolling 19 collapsible groups and expanding the
  right one to reach its types — **172 types** in all. Without already knowing which group a type
  lives under, finding it is slow, and it's done on every disturbance entry.
- **Want:** A search box ("iskalnik") on the type-selection screen (*šifrant motenj*) that filters
  the list as you type, so a few letters jump straight to the matching type(s).
- **Context:** Selection UI is [`type_selection_screen.dart`](../lib/screens/type_selection_screen.dart) —
  a `ListView` of per-group `ExpansionTile`s, each expanding to `CheckboxListTile`s rendered as
  `'${type.code}. ${type.name}'` with an optional `note` subtitle. Data is the const
  `disturbanceTypeGroups` (19 groups, 172 types total) in
  [`disturbance_types.dart`](../lib/data/disturbance_types.dart); each `DisturbanceType` has
  `code` / `name` / optional `note`, each group `code` / `name`. Multi-select is held in `_selected`
  keyed `'${groupCode}_${typeCode}'`, so a search only needs to narrow what's rendered while
  preserving that selection map. Self-contained client-side change — no backend, no model change.
- **Discussion:** Two design calls for the implementation thread: **(1) layout** — filter to a flat
  results list of matching types (fastest to scan, loses group framing) vs. keep the grouped layout
  but auto-expand groups that contain matches and hide non-matching types; **(2) match fields** —
  type name at minimum, optionally group name / code / `note`. Recommend matching type + group name,
  **accent- and case-insensitive** (so "sneman" finds "Snemanje", and č/š/ž fold) since that's how
  the wardens will type.
- **Decisions (2026-06-23, maintainer):** **(1) layout** — the search box is an *addition above* the
  existing coloured group cards, not a replacement: an empty box keeps the grouped/collapsible browse
  view unchanged; typing swaps to a flat results list (each row labelled with its group name, since
  type codes restart per group). **(2) match fields** — type name **+ group name**, accent- and
  case-insensitive; a group-name match pulls in all of that group's types (so "kopal" surfaces the
  whole Kopalci group). Note matching was *not* included. Also asked: make the **Končaj** button more
  prominent.
- **Implemented (2026-06-23, in source — pending commit + release build):** New pure helper
  [`disturbance_type_search.dart`](../lib/data/disturbance_type_search.dart) — `foldForSearch` (lower-case
  + strip č/ć/š/ž/đ) and `searchDisturbanceTypes` (returns `(group, type)` matches in codebook order,
  empty query → no matches). Wired into [`type_selection_screen.dart`](../lib/screens/type_selection_screen.dart):
  a persistent search `TextField` (search icon + clear button) above the list; empty query → the existing
  grouped `ExpansionTile` browse view, non-empty → a flat `CheckboxListTile` list (title `'code. name'`,
  group name as a colour-coded subtitle) or a "Ni zadetkov" message; the shared `_selected` map preserves
  selections across browse↔search and across queries. `Končaj` promoted from a flat `TextButton` to an
  AppBar `FilledButton.icon` showing the live selection count (`Končaj (N)`). Selection key/builder
  factored into `_selectionKey`/`_selectionFor` shared by both views (no model/backend change). 9 unit
  tests ([`disturbance_type_search_test.dart`](../test/disturbance_type_search_test.dart)) + 4 widget tests
  ([`type_selection_screen_test.dart`](../test/type_selection_screen_test.dart), browse↔search swap, no-match
  message, count badge); `flutter analyze` clean (no new issues), full suite **71/71** (was 58).
- **Shipped:** Built into **v1.4.0+13** (2026-06-23, archived `~/Releases/terenska-beleznica-1.4.0+13.aab`,
  signed with the upload key); committed `9f461a7`. Rolled out on the Play Closed testing track 2026-06-24 (confirmed installing + working).

### TB-13 · Timestamps show in UTC, not local time, on synced records & walks
`🐞 Bug` · `P1` · `Done` (shipped 1.3.1+12) · Reporter: Matjaž · Updated: 2026-06-22
- **Problem:** The time shown for a disturbance / walk is not always local — it can read ~1–2 h off
  (the UTC offset; CET = +1, CEST = +2). The *recording* is fine; the **display** is wrong for any
  record/walk that has come back from the server.
- **Root cause (confirmed 2026-06-22):** The server returns `Z`-tagged UTC (sampled walk
  `startedAt`/`endedAt` and point `t` all end in `Z`), so parsing is correct — the bug is purely
  display-side. Times are POSTed as UTC
  (`toUtc().toIso8601String()` — [`remote_api.dart:449`](../lib/data/remote_api.dart) walks,
  [`:474`](../lib/data/remote_api.dart) disturbances) and the server stores/echoes that UTC instant.
  On read, `DateTime.parse` yields a UTC `DateTime` ([`remote_api.dart:123`](../lib/data/remote_api.dart),
  [`:221`](../lib/data/remote_api.dart)), but the display formatters call `DateFormat.format(...)`
  **without `.toLocal()`**, so they render the UTC wall-clock. Affected sites:
  [`detail_screen.dart:428`](../lib/screens/detail_screen.dart),
  [`record_list_screen.dart:43`](../lib/screens/record_list_screen.dart),
  [`walk_detail_screen.dart:204`](../lib/screens/walk_detail_screen.dart) (start/end) & `:262` (linked
  record), [`walks_list_screen.dart:44`](../lib/screens/walks_list_screen.dart). The tell:
  [`legacy_detail_screen.dart:15`](../lib/screens/legacy_detail_screen.dart) already does `.toLocal()`
  correctly — the live screens were never given the same treatment.
- **Why "not always":** a freshly created record/walk is still a *local* `DateTime` in memory, and the
  local-store round-trip preserves local (it serialises without `toUtc` —
  [`disturbance.dart:98`](../lib/models/disturbance.dart), [`walk.dart:118`](../lib/models/walk.dart)),
  so it shows the right time — until it's pulled back from the server, after which the same item flips
  to UTC. Teammates' records (always pulled) always show UTC.
- **Want:** Displayed times in local time everywhere.
- **Fix shape (confirmed):** Server already sends `Z`-tagged UTC, so no parse-boundary work is needed —
  just add `.toLocal()` at the five display sites above (matching
  [`legacy_detail_screen.dart:15`](../lib/screens/legacy_detail_screen.dart)), plus a round-trip test.
  Pure client change, no DB change. **Caveat:** do *not* blanket-`.toLocal()` the server `createdAt` — it's
  mislabeled (see TB-14), so converting it would double-offset.
- **Implemented (2026-06-22, merged to `main` via PR #4, `c70a4da` — pending release build):** Added `.toLocal()` at the
  display sites — `observedAt`/`startedAt`/`endedAt` only, never `createdAt` (TB-14 caveat respected). A
  grep sweep found **six** sites, one more than the root-cause list above: the fifth file
  [`walks_list_screen.dart`](../lib/screens/walks_list_screen.dart) formats `startedAt` in *two* places —
  the title fallback (`:44`) **and** the `_subtitle` helper (`:65`); both fixed. Full set:
  [`detail_screen.dart:428`](../lib/screens/detail_screen.dart),
  [`record_list_screen.dart:43`](../lib/screens/record_list_screen.dart),
  [`walk_detail_screen.dart`](../lib/screens/walk_detail_screen.dart) start/end (`:204`–`:205`) + linked
  record (`:262`), [`walks_list_screen.dart`](../lib/screens/walks_list_screen.dart) `:44` + `:65`. The two
  `form_screen.dart` `.format(...)` sites are correctly untouched — a `TimeOfDay` (`:405`) and the
  user-entered working `_date` (`:662`), neither a server round-trip. Round-trip test added
  ([`test/remote_api_test.dart`](../test/remote_api_test.dart), group `timestamp round-trip (TB-13)`):
  pins that a `Z`-tagged `observedAt` parses to a UTC instant and that a local→UTC-wire→parse→`toLocal`
  round-trip recovers the original wall-clock (TZ-independent — `toUtc`/`toLocal` are inverses).
  `flutter analyze` clean (no new issues); suite **52/52** (was 50). ARCHITECTURE §9.3 wire-payload note
  updated with the UTC-on-wire/local-in-UI invariant + the TB-14 caveat. (Display fix only — no widget-level
  render assertion, which on a UTC CI machine couldn't distinguish the bug anyway.)
- **Shipped:** Built into **v1.3.1+12** (2026-06-22, archived `~/Releases/terenska-beleznica-1.3.1+12.aab`);
  rolled out on the Play Closed testing track 2026-06-22 (v1.3.1+12). (Merged earlier as `c70a4da`, PR #4.)

### TB-14 · Server `createdAt` is stored in local time, mislabeled as UTC
`🐞 Bug` · `P2` · `Done` (deployed + verified on prod 2026-06-22) · Reporter: maintainer (discovered during TB-13, 2026-06-22) · Updated: 2026-06-22
- **Problem:** The server-assigned `createdAt` audit timestamp is the server's **local** wall-clock
  (Europe/Ljubljana) but serialized with a trailing `Z` as if UTC — so it isn't a true instant.
- **Evidence (confirmed 2026-06-22):** Across all 21 pulled walks, `createdAt` = `endedAt` + **exactly
  +2.00 h** (the CEST offset). `createdAt` isn't in the client `_walkPayload`
  ([`remote_api.dart:447`](../lib/data/remote_api.dart)) — it's set server-side at insert and equals the
  POST instant (right after `endedAt`), so the +2 h can only be the DB/handler stamping local time and
  labelling it `Z`. (All samples fall in the DST window, hence uniformly +2; a winter record should show
  +1, which would further confirm "server-local offset" rather than a fixed shift.)
- **Want:** `createdAt` returned as a genuine UTC instant (matching the `Z` label).
- **Context:** Likely the `CAS`/created column default (`SYSTIMESTAMP`/`CURRENT_TIMESTAMP` in the DB's
  local session TZ) or the ORDS/APEX serialization. Fix is **backend** — e.g. default to
  `SYS_EXTRACT_UTC(SYSTIMESTAMP)` or store/normalize to UTC in the handler so the `Z` is honest. Per the
  manual-deploy model this is deploy-ready SQL + runbook for the maintainer to run, not a live DB change.
  Verify the same on the disturbance side (`TB_MOTNJE` created column) with a `disturbances/` pull —
  client-supplied `observedAt` is fine (we send true UTC); only **server-defaulted** timestamps are suspect.
- **Impact:** Currently **latent** — `createdAt` isn't shown in the UI (display uses `observedAt` /
  walk start-end), so no user-visible error today. But the stored audit time is wrong by the local offset
  and will mislead the moment anything trusts or displays it (and would double-offset if `.toLocal()`'d —
  see TB-13 caveat).
- **Root cause (confirmed in source 2026-06-22):** Three server-stamped columns default/assign from
  `SYSTIMESTAMP` — `TB_MOTNJE.USTVARJEN` ([`disturbance_schema.sql:120`](../tools/ords/disturbance_schema.sql)),
  `TB_OBHODI.USTVARJEN` ([`walks_schema.sql:53`](../tools/ords/walks_schema.sql)),
  `TB_MOTNJE_FOTO.USTVARJEN` ([`disturbance_schema.sql:200`](../tools/ords/disturbance_schema.sql)) — and the
  two PUT handlers set `SPREMENJEN = SYSTIMESTAMP` ([`disturbance_endpoints.sql:579`](../tools/ords/disturbance_endpoints.sql),
  [`walks_endpoints.sql:427`](../tools/ords/walks_endpoints.sql)). `SYSTIMESTAMP` is the DB host's *zoned*
  local time; assigning it to a TZ-naive `TIMESTAMP` keeps the **local wall-clock digits**. The GET
  serializer (`TO_CHAR(SYS_EXTRACT_UTC(CAST(col AS TIMESTAMP WITH TIME ZONE)), '…"Z"')`) is **correct and
  identical** for every timestamp — proven by `observedAt`/`startedAt`/`endedAt` round-tripping fine (TB-13)
  — so the defect is the *stored digits*, not the serialization. Client-supplied columns land as UTC digits;
  only the `SYSTIMESTAMP`-stamped ones land local. (The serializer's `CAST … AS TIMESTAMP WITH TIME ZONE`
  assumes the ORDS session runs at UTC, which is precisely why the client-UTC columns are correct.)
- **Implemented (2026-06-22, DEPLOY-READY — NOT YET DEPLOYED; manual APEX SQL Workshop deploy by maintainer):**
  Fixed at the stored-value source so the data-at-rest is honest UTC (not a read-time patch). (1) **Schema
  defaults** → `SYS_EXTRACT_UTC(SYSTIMESTAMP)`: CREATE-table defaults updated + idempotent re-run-safe ALTER
  blocks appended — `disturbance_schema.sql` §8 (TB_MOTNJE + TB_MOTNJE_FOTO), `walks_schema.sql` §4
  (TB_OBHODI), matching the 2026-05-11 ALTER-block precedent. (2) **PUT handlers** → `SPREMENJEN =
  SYS_EXTRACT_UTC(SYSTIMESTAMP)` in both endpoint files (the sibling latent defect, fixed in the same pass).
  (3) **Existing rows**: new run-once, opt-in [`tools/ords/tb14_backfill_audit_ts_utc.sql`](../tools/ords/tb14_backfill_audit_ts_utc.sql)
  — `SYS_EXTRACT_UTC(FROM_TZ(col,'Europe/Ljubljana'))`, DST-aware (correct for both +1/+2), with read-only
  pre-flight + verify queries that double as an "already-applied?" guard (walks `createdAt`≈`endedAt`).
  The GET serializer is intentionally **unchanged** (storing UTC digits puts `createdAt` on the same basis
  as the already-correct client columns; surgical). **Deploy order** (low-write window): backfill → re-deploy
  the two schema files → re-deploy the two endpoint files; verify via the walks check + existing
  `test_walks.sh`/`test_disturbances.sh`. ARCHITECTURE §9.3 caveat + STATE `disturbance_schema`/`walks_schema`
  status updated. Possible future hardening (out of scope): switch the serializer's `CAST` to
  `FROM_TZ(col,'UTC')` to drop the session-TZ assumption entirely.
- **Shipped:** Deployed to ARSO prod via APEX SQL Workshop 2026-06-22 (maintainer-run), verified read-only the
  same day. Q1: all three `USTVARJEN` defaults now read `SYS_EXTRACT_UTC(SYSTIMESTAMP)` (forward fix live).
  Q2: the 10 most-recent walks show `createdAt − endedAt = 0` (0–1 s POST delay) — the exact inversion of the
  `+2.00 h` that diagnosed the bug, confirming the backfill landed. Disturbance side covered by the same
  default flip + identical `FROM_TZ` backfill transform. Source committed (PR pending). Spun off **TB-20**
  (auth-token audit timestamps, same root cause but latent + security-critical — deferred, not folded in).

### TB-15 · Export a disturbances + walks report for a chosen date range
`✨ Enhancement` · `P2` · `Blocked` (awaiting Matjaž's proposal; work moved to NarcIS desktop) · Reporter: Matjaž · Updated: 2026-10-12
- **Re-scoped 2026-10-12 — this is no longer a phone feature.**
  - Desktop Excel export shipped in narcis-vibed **NV-183**: sheets Povzetek / Motnje / Obhodi; photos
    by count only; filtered by the panel's facets (Kategorija, Obdobje, Starost, Avtor, Status). It has
    **no šifra facet**.
  - Matjaž's 2026-10 mail asks for (AI-)generated reports in NarcIS: export by šifra *including
    photos*, export of forwarded records (TB-38), and chronological reports for a chosen period. He
    says the park still owes a proposal.
  - The phone's only part is producing the attributes those filters need: TB-38's flag, TB-42 and
    TB-43.
  - Open an NV item once the proposal arrives. The notes below predate this and assumed an on-phone
    export.
- **Problem / want:** Export a report covering both disturbances (motnje) and patrols (obhodi) for a
  selected calendar period, so wardens/management can produce periodic reports.
- **Blocked on:** Matjaž is sending a template (*predloga*) that defines the output — format
  (PDF / XLSX / …), fields, and layout. The format half can't be finalized until it arrives.
- **What we can scope now (template-independent):** Data is all client-side — `AppState.records`
  (`List<Disturbance>`) and `AppState.walks` (`List<Walk>`) ([`app_state.dart`](../lib/state/app_state.dart)),
  each carrying timestamps (`observedAt`; walk `startedAt`/`endedAt`) — so a date-range picker + filter is
  straightforward.
- **What the template decides:** output format + columns/sections; whether disturbance photos are embedded
  (heavier); per-walk detail depth (duration / track length / linked-motnje counts); grouping (by day /
  reporter / category).
- **Context / tooling gap:** No export/share/PDF/spreadsheet deps today (only `intl`, `path_provider`) and
  no existing report code — needs a new package chosen by the format: PDF → `pdf` + `printing`; tabular →
  `excel` or `csv`; plus `share_plus` (or `printing`) to share/save. Decide report **scope** — own records
  only vs the whole org (records/walks are pulled org-wide) — and ensure the period's data is fully synced
  before export (offline gaps). **Depends on TB-13** — report times must be local, or the report repeats the
  UTC error. Overlaps TB-6's date/reporter/category filtering (could share a filter predicate).
- **Discussion:** Await template, then pick format + tooling and split into (a) date-range data gather +
  (b) render/export.
- **Shipped:** —

### TB-16 · Preview a disturbance before submitting
`✨ Enhancement` · `P2` · `Done` (superseded by [TB-31](#tb-31--preview-the-record-before-saving-with-a-way-back-to-editing), shipped v1.8.0+17) · Reporter: Matjaž · Updated: 2026-10-12
- **Closed 2026-10-12:** TB-31 built exactly this (mandatory preview, *Uredi* back to a filled form),
  and Matjaž's 2026-10 mail lists it as done. This item was never updated when TB-31 shipped.
- **Problem / want:** Before a disturbance is saved, show a review of everything entered — photos, type
  (šifra), note (opomba), location, action taken (ukrep), and the rest — so the warden can catch mistakes
  before committing.
- **Context:** Entry form is [`form_screen.dart`](../lib/screens/form_screen.dart); submit is `_save()`
  ([:340](../lib/screens/form_screen.dart)) behind the "Shrani zapis" button
  ([:699](../lib/screens/form_screen.dart)), which builds the `Disturbance`, calls
  `AppState.addRecord(record)` ([:381](../lib/screens/form_screen.dart)) and pops. A preview is a confirm
  step inserted between the tap and `addRecord`: summarise the in-state fields (`_location`/`_accuracy`,
  `_date`/`_time`, `_types`, `_photos`, `_observers`, `_actionTaken`, `_legalBasis`, `_caseStatus`,
  proposed type) in a screen or bottom sheet with Back / Confirm. Self-contained client-side — no backend,
  no model change; [`detail_screen.dart`](../lib/screens/detail_screen.dart) already renders these fields
  and could be reused as the preview body.
- **Why valuable:** post-hoc editing isn't available yet (TB-2), so a pre-submit check is the main guard
  against a wrong/incomplete record. A confirm step also **mitigates TB-2's duplication** (the double-tap /
  retry that mints duplicate records) by gating the save behind an explicit confirm.
- **Discussion:** Decide presentation (full review screen vs bottom sheet) and whether it's always-on or
  opt-in. Show times in **local** time (depends on TB-13).
- **Shipped:** —

### TB-17 · Show the obhod (patrol) link in the records list
`✨ Enhancement` · `P3` (quick win) · `Done` (shipped v1.7.0+16; rolled out on the Play Closed testing track 2026-08-31) · Reporter: Matjaž · Updated: 2026-08-31
- **Problem / want:** In *Seznam zapisov* (the user's own disturbance list), also show which **obhod** a
  record belongs to, when the disturbance was captured during a patrol.
- **Context:** [`record_list_screen.dart`](../lib/screens/record_list_screen.dart) renders each record as a
  `ListTile` (title = type names, subtitle = `observedAt` date). The link already exists on the model —
  `Disturbance.obhodId` (`String?`, set when the motnja was logged during a walk, and synced). Resolve it to
  the walk via `state.walks` (`walk.id == record.obhodId`) and show a label — a small badge or a second
  subtitle line. Self-contained client-side; no backend or model change.
- **Discussion:** Decide the label when `walk.name` is null (common — walks are often unnamed): fall back to
  the walk's start date/time or a generic "Del obhoda". Optionally make the label tappable →
  `WalkDetailScreen` (nice-to-have). If it shows the walk date, use **local** time (TB-13).
- **Decision (maintainer, 2026-08-31):** walk **name with a date fallback**, and **tappable**.
- **Done (2026-08-31, in source; release pending):** `ObhodLink`
  ([`record_list_screen.dart`](../lib/screens/record_list_screen.dart)) as the row's **second** subtitle
  line (`isThreeLine`), under the date + status line TB-30 built. Walking icon, the label in the primary
  colour and underlined, tapping it pushes `WalkDetailScreen`.
- **The fallback logic already existed, so it was extracted rather than copied.** Seznam obhodov had
  `walk.name?.isNotEmpty == true ? name : startedAt` inline; that is now `walkLabel(walk, fmt)` in
  [`walk.dart`](../lib/models/walk.dart) and **both** screens call it, so they cannot drift into naming
  the same walk differently. Local time, per TB-13.
- **The link can be set while the walk is unresolvable, and that is a real case, not defensive padding.**
  A disturbance logged during an active walk carries `obhodId` before that walk has ever reached the
  server, and a fresh install pulls records and walks independently. When the lookup misses, the row
  shows a muted, **non-tappable** *"Del obhoda"* — the tap would otherwise dead-end on
  *"Obhod ni najden."*.
- **Tests:** in `test/record_list_status_test.dart` — named walk, unnamed → local-time fallback, empty
  name treated as unnamed, unresolvable → non-tappable *Del obhoda*, and a real **navigation** assertion
  (route pushed + `WalkDetailScreen` on screen) rather than merely "an InkWell exists". Suite **125/125**.
- **Shipped:** **v1.7.0+16**, archived `~/Releases/terenska-beleznica-1.7.0+16.aab` (signed with the upload
  key); **rolled out on the Play Closed testing track 2026-08-31**.

### TB-18 · Filter map entries by year / reporter / category
`✨ Enhancement` · `P2` · `Done` (shipped v1.5.0+14; rolled out on the Play Closed testing track 2026-06-24; delivered via TB-6's filter) · Reporters: Tomaž, Rudi · Updated: 2026-06-24
- **Problem:** Beyond the on/off toggle (TB-6), wardens want to narrow what's on the map to quickly reach
  the entries they care about — not just declutter.
- **Want:** Filter historical entries by **year**, **reporter**, and **disturbance category**.
- **Implemented (2026-06-24, in source — pending commit + release build):** All three dimensions are now
  delivered by TB-6's Motnje filter ([`motnje_filter_sheet.dart`](../lib/widgets/motnje_filter_sheet.dart) /
  [`disturbance_filter.dart`](../lib/data/disturbance_filter.dart)): **year** = the date-range slider,
  **reporter** = author single-select, **category** = a multi-select over the disturbance groups present in
  the data (`MotnjeFilter.groups` matched against `record.types[].groupCode`; `groupsIn` derives the option
  list so only present categories show; OR-within-dimension). Filtered at the **group** granularity, not the
  172 individual types — group is the useful filter granularity; per-type pick is the TB-12 search flow.
  5 unit tests (category + `groupsIn`) + 1 widget test added; full suite **97/97**; `flutter analyze` clean.
  ARCHITECTURE §10.3 updated.
- **Context:** A filter UI (chip row / bottom sheet) + a predicate over `state.records` (and the legacy
  set) feeding the same map layers [`home_screen.dart`](../lib/screens/home_screen.dart) already builds.
  Larger than TB-6's toggle — needs the filter surface + state + applying the predicate to the markers.
  Reporter/category come from record fields (`createdBy`, `types`); year from `observedAt` (local — TB-13).
  Could share a date predicate with TB-15's report export.
- **Discussion:** Split from TB-6 on 2026-06-22; **re-merged 2026-06-24** — TB-6 now owns the filter UI
  (bottom sheet, AND-composed) and this item is scoped down to the type/category dimension.
- **Shipped:** Built into **v1.5.0+14** (2026-06-24, archived `~/Releases/terenska-beleznica-1.5.0+14.aab`,
  signed with the upload key); rolled out on the Play Closed testing track 2026-06-24 — delivered via TB-6's filter.

### TB-19 · Enlarge the tap target for disturbance markers on the map
`🐞 Bug` (usability) · `P2` · `Done` (shipped v1.5.0+14; rolled out on the Play Closed testing track 2026-06-24) · Reporter: maintainer · Updated: 2026-06-24
- **Problem:** Selecting a disturbance marker on the map is hard — the touch area is small, so it takes
  several attempts to hit one.
- **Context:** In `_buildMarkers` ([`home_screen.dart:622`](../lib/screens/home_screen.dart)) each record is a
  `Marker` whose `GestureDetector` child fills the marker box, so the **box size is the tap target**:
  disturbances **32×32** ([:651](../lib/screens/home_screen.dart)), legacy records **22×22**
  ([:629](../lib/screens/home_screen.dart)) — both under Material's 48 dp minimum, and smaller than the
  **44×44** the walk-detail map already uses ([`walk_detail_screen.dart:144`](../lib/screens/walk_detail_screen.dart)).
  The visible disc is only 18×18, wrapped in `Center` ([`basemap.dart:193`](../lib/widgets/basemap.dart),
  `RecordMarker`), so it's already a small dot inside a larger box. (Likely worsened by TB-7, which shrank the
  recent-entry discs.)
- **Want:** A bigger, easier tap target without enlarging the visible dot.
- **Fix shape:** Bump the `Marker` `width`/`height` to ~44–48 in `_buildMarkers` (disturbances + legacy).
  Because `RecordMarker`/`LegacyRecordMarker` is a `Center` around a fixed-size disc, the extra size becomes
  invisible tappable margin — the dot is unchanged, the hit area grows. Pure client change, no model/backend.
- **Discussion:** Caveat for dense areas — bigger hit boxes overlap more and flutter_map gives the tap to the
  top-most marker, so picking a *specific* one among overlapping points stays ambiguous; TB-6 (declutter
  toggle) / TB-18 (filter) address density. Pick a size that helps isolated markers without being over-grabby
  where points cluster.
- **Implemented (2026-06-24, in source — pending commit + release build):** Both home-map record-marker
  hit-boxes grown to a shared, documented constant `kRecordMarkerTapDiameter = 44`
  ([`basemap.dart`](../lib/widgets/basemap.dart)) — disturbances **32→44**, legacy **22→44** in `_buildMarkers`
  ([`home_screen.dart`](../lib/screens/home_screen.dart)). Because `RecordMarker`/`LegacyRecordMarker` `Center`
  a fixed ~18 px / ~11 px disc, the extra box is invisible tappable margin: the visible dots are **unchanged**,
  the hit area grows. **44** matches the walk-detail map ([`walk_detail_screen.dart:151`](../lib/screens/walk_detail_screen.dart))
  and sits just under Material's 48 dp minimum — chosen over 48 to limit how much overlapping hit-boxes steal
  each other's taps in dense clusters (the density caveat above; declutter/filter stay deferred to TB-6/TB-18).
  Disturbances are added after legacy in `_buildMarkers`, so they draw on top and still win the tap in an
  overlap (live record over historical). Pure client UI change — no model/backend/deps, no ARCHITECTURE/STATE
  impact (walk-detail's literal `44` left untouched; value now matches). `flutter analyze` clean (10
  pre-existing info lints, no new); full suite **71/71**. No automated test added: the box size is a
  flutter_map `Marker` property set inside the private `_buildMarkers` (depends on widget state + a live map),
  with no pure-function seam — a HomeScreen widget test would need network tiles for marginal value (same call
  as TB-13's display-only fix).
- **Shipped:** Built into **v1.5.0+14** (2026-06-24, archived `~/Releases/terenska-beleznica-1.5.0+14.aab`,
  signed with the upload key); rolled out on the Play Closed testing track 2026-06-24.

### TB-20 · Auth-token audit timestamps stored local, mislabeled UTC (TB-14 sibling)
`🐞 Bug` (latent, audit-only) · `P3` · `Done` (closed without a change 2026-11-23: the table left the phone's path; the same pattern lives on in narcis-vibed as NV-614, and the "same-basis" premise below is corrected) · Reporter: Claude (found during TB-14, 2026-06-22) · Updated: 2026-11-23
- **Closed (2026-11-23).**
  - `TB_AUTH_TOKENS` and `pkg_tb_auth` stopped serving the phone at the TB-46 cutover (2026-10-15).
  - The `app-auth` module answers 410 since TB-57 (2026-11-05), and narcis-vibed's D8 deletes the table and the package.
  - Nothing in this repo is left to fix.
- **Where the pattern went** (corrected 2026-11-23, after checking narcis-vibed; see its NV-614).
  - **2026-10-15 to 2026-11-07:** from the TB-46 cutover, the phone's Bearer was a vibed token in Oracle
    `VIBED_AUTH_TOKENS`, checked by narcis-vibed's `verifyBearer`.
  - **Since 2026-11-07 16:48 UTC:** narcis-vibed signs in through Račun NarcIS (`NARCIS_PRIJAVA=racun`, NV-554 P2).
    The phone's Bearer is now a Postgres `prijava.seja` row (narcis-vibed `web/src/lib/beleznica/app.ts:128`,
    `web/src/app/api/beleznica/app/v1/prijava/route.ts:128-130`), and the phone no longer touches `VIBED_AUTH_TOKENS`.
  - **`VIBED_AUTH_TOKENS` today** has this item's shape: tz-naive `TIMESTAMP` columns stamped from `SYSTIMESTAMP`. It now
    holds mainly the VPS's job tokens. NV-614 checked it:
    - nothing leaves labelled UTC, since login's `expiresAt` uses `SYS_EXTRACT_UTC`;
    - four checks compare the local columns with bare `SYSTIMESTAMP`, the same mistake as below.
- **Problem:** `TB_AUTH_TOKENS.CREATED_AT`/`EXPIRES_AT`/`LAST_USED_AT`/`REVOKED_AT` are stamped from
  `SYSTIMESTAMP` into TZ-naive `TIMESTAMP` columns ([`auth_token_schema.sql:44`](../tools/ords/auth_token_schema.sql);
  [`disturbance_auth_pkg.sql:157`](../tools/ords/disturbance_auth_pkg.sql)`-158`, `:296-297`, `:315`) — local
  wall-clock digits, the same root cause as TB-14.
- **Why it's NOT urgent (and not folded into TB-14):** These never cross the wire mislabeled. The client-facing
  `expiresAt` in the login response is computed *separately and correctly* with `SYS_EXTRACT_UTC(SYSTIMESTAMP)`
  ([`auth_login.sql:236`](../tools/ords/auth_login.sql)), so it's honest UTC. And the expiry gate
  (`expires_at < SYSTIMESTAMP`, [`disturbance_auth_pkg.sql:247`](../tools/ords/disturbance_auth_pkg.sql)/`:289`)
  compares two consistently-local values, so the 30-day sliding lifetime is correct; the server 401 is
  authoritative regardless. Net: an internal audit-readability wart (an operator querying `tb_auth_tokens` sees
  local times that look UTC), not a functional defect.
- **Correction (2026-11-23): the expiry comparison was not same-basis.** When Oracle compares a zone-less `TIMESTAMP`
  with `SYSTIMESTAMP` (a `TIMESTAMP WITH TIME ZONE`), it reads the zone-less side in the *session* time zone, not the
  host's (Oracle NLS guide §4.3.2). The production ORDS session is `+00:00` (narcis-vibed ARCHITECTURE, NV-259 P2), so
  the stored local digits were read as UTC.
  - The purge (`disturbance_auth_pkg.sql:289`, SQL) dropped dead rows 1 h (winter) or 2 h (summer) late.
  - The gate (`:247`) is a PL/SQL `IF`, which the docs do not cover. It is predicted to run 1–2 h late too
    (**STATUS: UNKNOWN – REQUIRES CONFIRMATION**; NV-614 has a one-block probe).

  So a token lived 30 days plus up to 2 h, never less. That is still latent and audit-only (nothing was exposed and
  nothing expired early), and moot here now that the table has left the phone's path. The "offset-agnostic" comment
  that **Discussion** proposes would be wrong.
- **Caveat for the fix:** NOT a one-liner like TB-14. The stored values **and every comparison site**
  (`< SYSTIMESTAMP`) must move to UTC *together* — fixing only the stored side would shift expiry by the host
  offset and could expire tokens early/late. Coordinated change across the security-critical `pkg_tb_auth`
  + a backfill, then re-run the 7/7 token-lifecycle smoke test.
- **Discussion:** Decide whether audit-readability justifies touching the auth package, or whether a code
  comment ("stored local by design; expiry is offset-agnostic; wire `expiresAt` is UTC") suffices.
- **Shipped:** —

### TB-21 · Walk speed cap too low — drive-along walks get dropped
`✨ Enhancement` · `P1` · `Done` (shipped v1.4.0+13; rolled out on the Play Closed testing track, confirmed working 2026-06-24) · Reporter: field testers (via maintainer) · Updated: 2026-06-24
- **Problem:** Wardens sometimes do a walk-around (obhod) by car, but the recorder's teleport filter rejected
  any segment implying > 8 m/s (≈29 km/h) as a bogus fix — so legitimate car-driven points were silently
  dropped (`reject: teleport` log) and the captured track came out sparse or broken.
- **Want:** Raise the ceiling above any realistic road speed so car-driven walks record fully, while the gate
  still catches genuine GPS teleports.
- **Context:** Single threshold in the FGS recorder isolate — `WalkTaskHandler._maxSpeedMps`
  ([`walk_task_handler.dart:43`](../lib/services/walk_task_handler.dart), applied at `:133`). The gate's real
  job is catching GPS hardware teleports (instantaneous jumps of hundreds of m/s), **not** enforcing a walking
  pace. Raised **8 → 36 m/s (≈130 km/h)**: covers every legal Slovenian road speed incl. highway, still far
  below a teleport. Raw points remain the write-once honest record; the render-time accuracy polish (TB-3,
  [`track_polish.dart`](../lib/services/track_polish.dart)) is untouched. No test exercises the FGS isolate.
  ARCHITECTURE §"Walk-tick filter" updated.
- **Discussion:** Ceiling chosen by maintainer (130 km/h) over 90 km/h (would clip highway segments) and
  180 km/h (looser teleport-only guard).
- **Shipped:** Built into **v1.4.0+13** (2026-06-23, archived `~/Releases/terenska-beleznica-1.4.0+13.aab`,
  signed with the upload key); committed `9a9fee3`. Rolled out on the Play Closed testing track 2026-06-24 (confirmed installing + working).

### TB-22 · Walk tracks draw straight "spike" lines across driven / dropped stretches
`🐞 Bug` · `P1` · `Done` (shipped v1.4.0+13; rolled out on the Play Closed testing track, confirmed working 2026-06-24) · Reporter: field testers (via maintainer, screenshot) · Updated: 2026-06-24
- **Problem:** On existing walks where the warden walked *and* drove, the track shows long dead-straight lines
  shooting across the map (Cerknica screenshot, 2026-06-23). Each walk was drawn as a **single continuous
  `Polyline`** through every stored point, so any gap between consecutive points renders as a straight bridge.
  The gaps came from the old 8 m/s capture filter rejecting every driving fix (TB-21) and from GPS dropouts —
  the bridged ends sit hundreds of metres to kilometres apart.
- **Want:** Stop drawing the bridge lines. Existing walks can't be repaired at the source (raw points are
  write-once on the server and the rejected fixes were never stored), so the remedy is render-time.
- **Context:** Added `polishTrackSegments` to [`track_polish.dart`](../lib/services/track_polish.dart) —
  accuracy-filters, then **splits into separate polylines wherever two consecutive kept fixes jump > 200 m**
  (`kTrackGapSplitMeters`), then smooths each segment. Both render sites draw one `Polyline` per segment:
  [`walk_detail_screen.dart`](../lib/screens/walk_detail_screen.dart),
  [`home_screen.dart`](../lib/screens/home_screen.dart) `_buildPolylines` (teammate + own + active). Threshold
  is **distance-based, not time-based**: a stationary stop emits no fixes (`distanceFilter` 5 m) but its
  bracketing points are metres apart, so it stays one segment; a real drive samples at ~36 m steps even at
  130 km/h, well under 200 m. The flat `polishTrack` is kept as a no-split wrapper for the existing tests.
  Fixes both existing and future walks; with TB-21 also raising the capture cap, future walks capture the
  driving fixes and follow the road instead of leaving a gap. 6 new unit tests
  ([`track_polish_test.dart`](../test/track_polish_test.dart); full suite 58/58). Raw points + the TB-3
  accuracy/smoothing pass unchanged. ARCHITECTURE §"render-time polish" updated.
- **Discussion:** Chose gap-split with **no connector drawn** (honest holes) over a dashed bridge or
  walk-vs-drive styling (maintainer, 2026-06-23). Styling driven segments distinctly is a possible follow-up
  once field walks with captured driving exist.
- **Shipped:** Built into **v1.4.0+13** (2026-06-23, archived `~/Releases/terenska-beleznica-1.4.0+13.aab`,
  signed with the upload key); committed `d5ff149`. Rolled out on the Play Closed testing track 2026-06-24 (confirmed installing + working).

### TB-23 · Remove the vestigial `showLegacy` legacy-overlay layer (dead code)
`🔧 Chore` · `P3` · `Done` (shipped v1.13.0+23; released on the Play Closed testing track 2026-10-14 (owner)) · Reporter: Claude (found during TB-6, 2026-06-24) · Updated: 2026-10-14
- **Problem:** The bundled-legacy overlay is **dead code**. The "Zgodovina" chip was removed 2026-05-22
  (commit `1430a5a`) when its 703 records were migrated into `TB_MOTNJE`, and the comment in
  [`home_screen.dart`](../lib/screens/home_screen.dart) flagged full removal as a follow-up. `showLegacy`
  defaults `false` and **no UI enables it**, so the layer never renders; the `showLegacy`/`onLegacyToggle`
  params are still plumbed through `_TopChrome` but unused.
- **Want:** Remove the layer end-to-end — `AppState._showLegacy`/`showLegacy`/`setShowLegacy`, the
  `_TopChrome` `showLegacy`/`onLegacyToggle` params + wiring, the legacy branch in `_buildMarkers`,
  `LegacyRecordMarker` ([`basemap.dart`](../lib/widgets/basemap.dart)),
  [`legacy_detail_screen.dart`](../lib/screens/legacy_detail_screen.dart),
  [`legacy_records.dart`](../lib/data/legacy_records.dart) /
  [`legacy_disturbance.dart`](../lib/models/legacy_disturbance.dart), and the bundled
  `assets/legacy/notranjski_park_2025.json` (drop from `pubspec.yaml`) — trimming ~408 KB.
- **Context:** Surfaced while building TB-6 (the age filter now declutters the migrated, aged-🔵 records the
  legacy layer used to show). ARCHITECTURE §10.3/§11 note the vestigial status. Pure client deletion — no
  backend/DB change.
- **Discussion:** **Verify the 703 legacy records are all present in `TB_MOTNJE`** for the relevant org(s)
  before dropping the asset; if any are missing, that's a data-migration gap to close first.
  **Checked 2026-10-13, against the import rather than the live table:**
  - The asset held 703 records. 2 are by the observer *"test test"*, which `DROP_OBSERVERS` in
    [`legacy_to_tb_motnje_csv.py`](../tools/legacy_to_tb_motnje_csv.py) skips on purpose.
  - That leaves 701, exactly the count `1430a5a` records as loaded into `TB_MOTNJE` (org 152). The 703
    `uuid5` keys are distinct, so no two records collapsed into one row.
  - **Not re-checked against `TB_MOTNJE` today:** the prod DB is unreachable from this workstation.
    **STATUS: UNKNOWN – REQUIRES CONFIRMATION** that none of the 701 has since been deleted, which
    would have been a deliberate delete, not a migration gap.
  - Removing the asset loses nothing users could reach: the layer had not rendered since 2026-05-22.
    The file stays in git history (`git show 10324ca:assets/legacy/notranjski_park_2025.json`).
- **Built 2026-10-13 (phone only, no server change):**
  - Deleted `legacy_detail_screen.dart`, `legacy_records.dart`, `legacy_disturbance.dart`,
    `LegacyRecordMarker` and the asset, and dropped `assets/legacy/` from `pubspec.yaml`.
  - Removed from `AppState`: the `legacyLoader` constructor parameter, `_legacyRecords`/`legacyRecords`,
    `_showLegacy`/`showLegacy`/`setShowLegacy`, and the load in `init()`. Every cold start parsed the
    409 KB JSON for a layer nothing showed.
  - Removed from `HomeScreen`: `_openLegacyDetail`, the legacy branch in `_buildMarkers`, and
    `_TopChrome`'s `showLegacy`/`onLegacyToggle`.
  - Five test harnesses lose their `_FakeLegacy` loader.
  - **Kept:** the import tooling in `tools/` (`import_notranjski_csv.py`, `legacy_to_tb_motnje_csv.py`,
    `legacy_photos_upload.py`), which the 1430a5a commit keeps for the next park's export.
    `Disturbance.fromJson`'s `photoPaths` fallback is an unrelated cached-row migration and stays.
  - `grep -i legacy` over `lib/`, `test/` and `pubspec.yaml` finds only that fallback and its test.
    Full suite 199/199; `flutter analyze` at the documented 10 info lints.
  - **The app no longer contacts `nadzor.notranjski-park.si`.** The privacy policy still described
    that host and the 703 bundled records (§2.7, §3), though no build since 2026-05-22 could open
    one. **Removed 2026-10-13** on both versions (alittis.github.io GHP-4: `f45c9de` on `main`,
    live; `a4295de` on the branch), with §2.8–§2.10 renumbered down by one.
  - **The Play Console listing still advertises the bundled archive.** `PLAY_CLOSED_TEST.md`'s listing
    copy is corrected; pasting it into the Play Console is the owner's step.
- **Shipped:** — built into **v1.13.0+23** (2026-10-13, archived `~/Releases/terenska-beleznica-1.13.0+23.aab`, signed with the upload key); ~~**not yet uploaded**~~ **uploaded to closed testing 2026-10-13; released on the Play Closed testing track 2026-10-14 (owner)**.

### TB-24 · Pre-upload AAB check misses the signer certificate
`🔧 Chore` · `P2` · `Done` · Updated: 2026-08-06
- **Problem:** `DEPLOYMENT.md` §3.2 sanity-checked the AAB only with `unzip` + `strings` over the
  binary `base/manifest/AndroidManifest.xml` — applicationId, absent permissions, the four
  `required="false"` hardware features. That says nothing about **who signed it**. Release signing
  reads its passwords from the gitignored `android/key.properties` (§3.1), and if that file is
  missing the release build does not fail: it falls back to debug signing and yields an AAB that
  builds clean and is rejected on upload. Nothing in the documented check would catch it.
- **Want:** The signer verification in §3.2, plus an honest note on what the AAB genuinely cannot
  confirm, so a future release does not record a check it never performed.
- **Context:** `keytool -printcert -jarfile <aab>` prints Owner and the SHA-256 to compare against
  `android_release.upload_cert_sha256` in `STATE.json`. Verified 2026-08-06 against the archived
  `~/Releases/terenska-beleznica-1.5.0+14.aab`: `25:F1:C4:…:E6:A2`, matching `STATE.json` exactly.
  Also settled empirically, because both directions were previously assumed wrong: `versionName`
  *is* readable from the AAB (the binary string pool is **UTF-8**, so plain `strings` finds
  `1.5.0`; macOS `strings` has no `-e` flag and needs none), while **`versionCode` is not** — it is
  an integer attribute, not a pooled string, and `apkanalyzer manifest print` refuses an `.aab`
  while `bundletool` is absent on this workstation. The build number comes from the plain-XML
  merged manifest under `build/app/intermediates/packaged_manifests/release/`, which survives
  until `flutter clean` (the June 1.5.0+14 copies were still on disk and carried
  `android:versionCode="14"`). Note the path is `build/app/…`, not `android/app/build/…`, because
  `android/build.gradle.kts` redirects the Gradle build directory to the repo root.
- **Discussion:** —
- **Shipped:** Docs only, no app change — `DEPLOYMENT.md` §3.2. The same verified procedure is
  carried by the global `flutter-release` skill (`~/.claude/skills/flutter-release/SKILL.md` §3),
  which was corrected in the same pass: it had the merged-manifest path as `android/app/build/…`.

### TB-28 · Login says "wrong credentials" when the real problem is a missing TERENSKA-BELEZNICA authorization
`✨ Enhancement` · `P1` · `Done` (half 2 released with TB-46 in v1.14.0+24, live 2026-10-15 at the NV-259 cutover; flipped 2026-11-05) · ~~`Doing` (half 1 shipped in v1.13.0+23, released 2026-10-14 (owner); **half 2 built in [TB-46](#tb-46--move-the-app-to-the-postgres-backend-on-the-vps-phone-side-of-narcis-vibed-nv-259) 2026-10-13, into v1.14.0+24 2026-10-14** — the server's `reason` picks the hint; ships with the cutover)~~ · Maintainer-initiated · Updated: 2026-11-05

- **Problem:** Registration in NarcIS is **not enough** to use Terenska beležnica. The account
  must additionally hold the `TERENSKA-BELEZNICA` function authorization, granted by an
  administrator. Nothing in the app says so. A registered user who types their **correct**
  password but lacks the function gets HTTP 401 with
  `{"authenticated":false,"message":"Neveljavni podatki za prijavo."}` — **byte-identical** to
  what a typo'd password produces ([`auth_login.sql:216`](../tools/ords/auth_login.sql) exits at
  `has_function_false`, and the single message is written unconditionally at line 301). The client
  renders that string verbatim ([`auth_service.dart:222`](../lib/services/auth_service.dart) →
  [`login_screen.dart:45`](../lib/screens/login_screen.dart) → the red banner), so the only
  conclusion available to the user is *"I mistyped my password"*. They retype it, fail again, and
  the actual remedy — **ask your organisation's administrator to assign you the function** — is
  reachable nowhere in the app.
- **Want:** The user is told, at the moment it happens, that their account is valid but not yet
  authorized for this app, and who to contact.
- **⚠️ The single message is DELIBERATE, not an oversight — do not "fix" it by differentiating
  every branch.** *"Server logic (single 401 message for all failure modes — no enumeration)"*
  ([`auth_login.sql:24`](../tools/ords/auth_login.sql)), restated in ARCHITECTURE §9.1 (line 66)
  and OPERATIONS §7 (*"no enumeration leak between 'no creds', 'bad password', 'not authorized'"*).
  Steps 1–3 must keep the generic message.
- **Why this one branch can nevertheless be split safely.** The function check is **step 4**, and
  it runs only *after* `pkg_narcis_uporabniki.preveri_geslo` returned true — the caller has already
  proven they know the password for that account. Telling **them** "this account is not authorized
  for Terenska beležnica" discloses nothing that an attacker without the password could reach; the
  properties worth protecting (*does this email exist?*, *is this password right?*) are untouched
  as long as only the `has_function_false` branch gets its own message. State this in the change
  itself, because three separate documents say "no enumeration" and a future reader will otherwise
  read the split as a regression.
- **Two halves — the cheap one is client-only and can ship first:**
  1. **Static hint on the login screen (no backend change, no ORDS re-publish).** One line under
     the error banner in [`login_screen.dart`](../lib/screens/login_screen.dart), shown on any
     failed online login: registration in NarcIS is not sufficient, the `TERENSKA-BELEZNICA`
     right is needed, here is who grants it. Imprecise — it also shows to someone who genuinely
     mistyped — but it costs one Flutter build and removes the dead end.
  2. **A distinct server message (needs an ORDS re-publish).** Give the `has_function_false` exit
     its own `message` (and ideally a stable machine-readable `reason`, e.g. `"not_authorized"`, so
     the client can style it as guidance rather than as an error) while every earlier step keeps
     `Neveljavni podatki za prijavo.`. The client already passes `body['message']` straight
     through, so half 2 improves the text with **no client release** — but a `reason` key would
     need one.
- **Decide who the user should be told to contact — this is the open question, and the repo
  currently answers it two different ways.** Both closed-test invite templates in
  `PLAY_CLOSED_TEST.md` (§ Slovenian ~line 517, English ~line 577) say to write to
  `admin@alittis.com`, i.e. the *app publisher*, who arranges the right. That is correct **for the
  closed test**, where Alittis provisions testers by hand. At production scale the addressee is the
  **organisation's own administrator** (ARSO / the relevant park; the store listing gives
  `narcis.arso@gov.si` as the field-data controller). Whatever wording lands in the app must name
  whichever is true at ship time — and if that is the org admin, **the two invite templates
  contradict it and must be updated in the same pass.**
- **The revocation case gets the same benefit.** A user whose function is *withdrawn* keeps working
  offline until the 14-day window lapses (OPERATIONS §9) and then meets this identical, misleading
  401. Wording should cover "not assigned yet" and "no longer assigned" without promising to
  distinguish them.
- **Not affected:** the offline branches in `AuthService._tryOffline` have their own distinct
  messages, and first-time login is always online (OPERATIONS §9), so an unauthorized user always
  reaches the server path. Only the online 401 needs the hint.
- **Today's only way to tell the two apart is operator-side and expiring:** the login handler logs
  `step_reached = 'has_function_false'` to `narcis_auth_debug`, so someone with DB access can
  diagnose a specific report ([`diagnose_auth.sql`](../tools/ords/diagnose_auth.sql) STEP 3b does
  it per user). That instrumentation is **scheduled for removal** (ARCHITECTURE §8 cleanup
  checklist, step 2/4) — if it is dropped before this ships, the last remaining way to distinguish
  the two failures disappears with it.
- **Discussion:** Contact addressee, per the bullet above — publisher (`admin@alittis.com`, today's
  closed-test answer) vs. the organisation's administrator (the production answer). Half 1 cannot
  ship until this is settled, since the whole point is naming someone.
  **RESOLVED 2026-10-13 (owner):** `admin@alittis.com`, the closed-test answer, so the two invite
  templates in `PLAY_CLOSED_TEST.md` need no change. When the addressee becomes the organisation's
  administrator, change the hint (`accessHintText`) and both templates together.
- **Half 2 is not built on ORDS.** TB-46's `prijava` route already answers `reason: "not_authorized"`
  for this branch (NV-259 plan §7), and TB-46 renders it as guidance. An ORDS re-publish now would be
  retired at the cutover.
- **Built 2026-10-13 (half 1, phone only, no server change):**
  - `AuthResult.rejectedByServer` ([`auth_service.dart`](../lib/services/auth_service.dart)) is set only on
    the online 401. Offline failures, network errors and TB-48's refused login never reached the server's
    function check, so they get no hint.
  - [`login_screen.dart`](../lib/screens/login_screen.dart) shows `accessHintText` in a dark box under the
    red error: if the password is right, the account may lack the right for Terenska beležnica;
    registration in NarcIS is not enough; `TERENSKA-BELEZNICA` is needed; write to `admin@alittis.com`.
    *"morda nima"* covers both "not assigned yet" and "no longer assigned".
  - Tests: [`login_access_hint_test.dart`](../test/login_access_hint_test.dart) (a server 401 shows the hint;
    an offline failure shows the error without it), plus `rejectedByServer` assertions on the 401, the
    no-cache network error and the offline wrong password in `auth_service_test.dart`.
  - **Checked by removal:** without `rejectedByServer: true` on the 401 path, the auth test fails; with
    the hint keyed on any failure, the offline test fails; with the hint never set, the 401 test fails.
    Full suite 199/199; `flutter analyze` at the documented 10 info lints.
- **Shipped:** — built into **v1.13.0+23** (2026-10-13, archived `~/Releases/terenska-beleznica-1.13.0+23.aab`, signed with the upload key); ~~**not yet uploaded**~~ **half 1 uploaded 2026-10-13, released on the Play Closed testing track 2026-10-14 (owner)**. Half 2 shipped with TB-46 in
  **v1.14.0+24**, released 2026-10-15 at the NV-259 cutover, so the item is `Done`.

### TB-29 · Retire age colouring end to end — the walk map, and the Starost filter with it
`🔧 Chore` · `P2` · `Done` (shipped v1.7.0+16; rolled out on the Play Closed testing track 2026-08-31) · Reporter: maintainer (on the v1.6.0+15 rollout) · Updated: 2026-08-31

- **Problem, as reported on the rolled-out build:** the Motnje filter sheet showed **two colour legends at
  once** — Starost (red/orange/blue) and the new Status obravnave (amber/blue/green/gray) — with only one
  of them meaning anything on the map. Investigating that surfaced a second, worse defect: the
  **walk-detail map had been left colouring by age**, so the same disturbance dot was encoded two
  different ways depending on which screen you opened it from.
- **Decision (maintainer, 2026-08-31): remove age colouring and the Starost filter entirely**, rather than
  keeping the filter and de-colouring its swatches. The reasoning that decided it: **Obdobje already
  filters the same axis, and better** — a day-granularity range over the records' real distribution, with
  a histogram — so three fixed buckets were the weaker of two overlapping controls, kept only because they
  used to double as the map legend. That justification died with TB-27.
- **Done (2026-08-31, in source; release pending):**
  - [`walk_detail_screen.dart`](../lib/screens/walk_detail_screen.dart) now uses
    `recordMarkerColorForStatus`, so both maps agree.
  - Removed: `AgeBucket`, `allAgeBuckets`, `ageBucketOf`, `MotnjeFilter.ageBuckets`,
    `recordMarkerColorForAge`, the sheet's `_buckets`/`_bucketRow`/`_toggleBucket` and its whole **Starost**
    section. `MotnjeFilter.matches` also lost its now-unused injectable `now:` clock, which existed only to
    make `ageBucketOf` testable.
  - **`_ObravnavaCard`** on the detail screen (see TB-26) — the same pass, since both defects were "TB-26/27
    shipped, but the user cannot read it".
  - Corrected two ARCHITECTURE claims this work falsified, one of which was **wrong when written**:
    §10.3 said `recordMarkerColorForAge` was the Starost swatch source, but the sheet hardcoded
    `Colors.red/orange/blue` and never called it; and the legacy-record note still credited the age filter
    with decluttering the 703 migrated records.
  - **Tests:** suite **114/114** (six age-specific tests deleted, three `_ObravnavaCard` tests added);
    `flutter analyze` at the documented 10 pre-existing info lints.
- **Discussion:** TB-6/TB-18 shipped Starost on Tomaž's and Rudi's request, so this removes something two
  people asked for. Flagged before doing it; the maintainer's call was that Obdobje covers the need. If
  field feedback disagrees, the cheapest restoration is a Starost section that filters without pretending
  to be a legend.
- **Shipped:** **v1.7.0+16**, archived `~/Releases/terenska-beleznica-1.7.0+16.aab` (signed with the upload
  key); **rolled out on the Play Closed testing track 2026-08-31**.

### TB-30 · Show the case status in Seznam zapisov
`✨ Enhancement` · `P3` · `Done` (shipped v1.7.0+16; rolled out on the Play Closed testing track 2026-08-31) · Reporter: maintainer · Updated: 2026-08-31

- **Want:** the record list should show each record's *status obravnave* after the observed date,
  in colour — today the subtitle is the date alone, so a warden must open every record to learn
  where it stands.
- **Done (2026-08-31, in source; release pending):** the subtitle is now `RecordStatusLine`
  ([`record_list_screen.dart`](../lib/screens/record_list_screen.dart)) — date, then a colour dot
  from `recordMarkerColorForStatus` **plus the status text**.
- **Why dot + label rather than a bare coloured dot.** Two reasons, both learned the hard way this
  week. The tile's `leading` icon already speaks in colour (green = synced, orange = pending sync),
  so an unlabelled dot beside it would read as a second sync indicator; and an unlabelled colour is
  exactly what made TB-26's first cut unreadable. The dot shares `recordMarkerColorForStatus` with
  both maps, the detail card and the filter sheet, so one status is one colour everywhere in the app.
- **A real layout bug the tests caught, not a hypothetical.** As a `Row`, *"Predano drugi službi"*
  after a full `dd.MM.yyyy HH:mm` timestamp **overflowed a 320 dp screen by 85 px**. A `Row` can only
  resolve that by ellipsizing, which would eat either the date or the status — both of which are the
  point. It is a `Wrap` now, so the status drops to a second line and nothing is lost, with a
  `Flexible`+ellipsis inside the status chunk as a last resort for large text scales.
- **Tests:** `test/record_list_status_test.dart` — labelling, the shared palette across all four
  statuses, the unknown-status gray fallback, and no-overflow at **320 / 360 / 411 dp** (the widths
  that caught the bug). Suite **119/119**.
- **Note:** `RecordStatusLine` is public so it can be widget-tested directly. `AppState.records` is
  unmodifiable with no test seam, and adding a test-only seam to production state for one row of UI
  was the worse trade.
- **Adjacent, still open:** TB-17 wants the *obhod* link on these same rows.
- **Shipped:** **v1.7.0+16**, archived `~/Releases/terenska-beleznica-1.7.0+16.aab` (signed with the upload
  key); **rolled out on the Play Closed testing track 2026-08-31**.

### TB-26 · Show the back-office obravnava on the phone — a warden sees the verdict but not the reasoning
`✨ Enhancement` · `P2` · **Half 1 `Done`** (ORDS live + verified, shipped v1.6.0+15, rolled out 2026-08-31; presentation defect fixed in TB-29, shipped v1.7.0+16 2026-08-31) · **Half 2 `Blocked`** · Updated: 2026-08-31

- **Problem.** Since narcis-vibed **NV-220** (live 2026-08-26) the web backoffice records a case
  review against `TB_MOTNJE`: `STATUS_OBRAVNAVE`, plus `OPOMBA_URADNA` (an official note),
  `OBRAVNAVAL` (who) and `OBRAVNAVANO` (when). This app shows the **status** and nothing else, so a
  warden watches their own disturbance flip to *Zaključeno* with no idea who closed it, when, or
  why. They get the verdict without the reasoning, which is the weaker half of a review loop.
- **⚠️ IT IS A TWO-PART CHANGE — the data does not even reach the phone today.** The list handler in
  [`tools/ords/disturbance_endpoints.sql`](../tools/ords/disturbance_endpoints.sql) selects an
  explicit column list that ends at `status_obravnave` (line ~124-125), so the three review columns
  never leave Oracle for this client. Widening that `SELECT` + its `APEX_JSON` writes is step one;
  `RemoteDisturbance`/`Disturbance` + the detail UI is step two. Contrast **TB-27**, which is
  client-only.
- **Scoped in two halves deliberately, because only one of them is obvious:**
  1. **Status + who + when** — uncontroversial, and closes most of the loop. `OBRAVNAVAL` is an
     e-mail and `OBRAVNAVANO` an ISO-8601 UTC instant (same shape as `ustvarjen`, so
     `fmtDateTime`-equivalent handling already exists). Read-only on the phone: the web owns these
     columns and this app must not write them (see TB-25).
  2. **`OPOMBA_URADNA` itself** — ❓ **a product decision, not a technical one.** narcis-vibed's
     manual currently states *"Opomba je interna: prijavitelj motnje je ne vidi"*, but that sentence
     was **copied by analogy from the hornet module, where the reporter is a member of the public**.
     Here the reporter is your own field inspector, and "internal" plausibly includes them. Against
     showing it: the note may carry candid judgements about that inspector's own report, which is a
     different thing from a case summary. **Decide this before building half 2**; half 1 can ship
     without it.
- **If half 2 is approved, narcis-vibed must change in the same breath** — its manual sentence
  becomes false the moment the phone renders the note, and that repo's NV-48 rule makes the manual
  part of the deliverable.
- **Needs a release** (ORDS re-publish for step one, then a Flutter build) — this app's own cycle.
- **History is NOT available and will not be.** Only the latest review is stored; there is no log of
  prior statuses or notes (narcis-vibed, decided 2026-08-26: *"leave it this way for now"*). So the
  phone can show *"last reviewed by X on Y"* and never *"what it said before"*.

- **Decision (2026-08-31, maintainer): ship half 1 only. `OPOMBA_URADNA` stays server-side.** The
  warden sees status + who + when; the reviewer's note does not cross the wire to this client at all
  (it is not even SELECTed). This needs **no change in narcis-vibed** — its manual sentence
  *"Opomba je interna: prijavitelj motnje je ne vidi"* stays true. **Half 2 remains `Blocked`** on the
  product call: may the inspector who filed the record read the reviewer's note about it?
- **Implemented — half 1 (2026-08-31, in source; ORDS deploy + Flutter release both pending):**
  - **Server.** GET-list handler in [`disturbance_endpoints.sql`](../tools/ords/disturbance_endpoints.sql)
    widened to `SELECT … obravnaval, obravnavano` and to emit `reviewedBy` / `reviewedAt`.
    `OPOMBA_URADNA` deliberately not selected. Handler-only re-publish — **no DDL, no schema change,
    no new grant**. Runbook: [`tools/ords/TB-26_DEPLOY.md`](../tools/ords/TB-26_DEPLOY.md).
  - **⚠️ Timezone, and it nearly went wrong.** This item claimed `OBRAVNAVANO` was "same shape as
    `ustvarjen`". True, but for a non-obvious reason worth recording: narcis-vibed's DDL states
    *"OBRAVNAVANO IS A PLAIN TIMESTAMP HOLDING UTC"*, and TB-14 established the ORDS session runs at
    UTC — which is what makes `SYS_EXTRACT_UTC(CAST(col AS TIMESTAMP WITH TIME ZONE))` a **pass-through**
    for UTC-stored naive columns. So `reviewedAt` uses the identical serializer as `createdAt`. A
    `FROM_TZ` shift would have moved every review stamp by the host offset (+2 h in summer).
  - **Client.** `reviewedBy` / `reviewedAt` added to `Disturbance` + `RemoteDisturbance`
    (nullable; absent ⇒ not yet reviewed, since APEX_JSON elides NULL keys). Rendered on
    [`detail_screen.dart`](../lib/screens/detail_screen.dart) as two pills beside the status pill,
    date in **local** time (TB-13). **Read-only by construction:** `_payload` in
    [`remote_api.dart`](../lib/data/remote_api.dart) is an explicit allowlist and omits both, so the
    phone cannot clobber a reviewer's decision (TB-25's warning) — regression-tested.
  - **Cross-repo hazard now cuts both ways** — the schema-header note in
    [`disturbance_schema.sql`](../tools/ords/disturbance_schema.sql) said *"this app never reads or
    writes them"*, which this change makes false. Corrected: a clean rebuild from that file alone now
    also breaks **this app's** `GET /disturbances/` with `ORA-00904`, not only the web module.
  - **Tests:** 6 new in `test/remote_api_test.dart` (parse, absent ⇒ null, local-store round-trip,
    pre-TB-26 cache rehydrate, and *"the review fields NEVER go back on the wire in a write"*).
    Suite **117/117**, `flutter analyze` clean (10 pre-existing info lints, unchanged).
  - **Deploy order is free.** Older app ignores the new keys; newer app reads them as null until the
    handler ships. Neither side is breaking.
- **Built into v1.6.0+15** (2026-08-31, archived `~/Releases/terenska-beleznica-1.6.0+15.aab`, signed with the
  upload key — signer SHA-256 matches `STATE.json`).
- **ORDS DEPLOYED + VERIFIED on prod, 2026-08-31** (maintainer-run via APEX SQL Workshop), checked
  read-only with the new [`verify_tb26.sh`](../tools/ords/verify_tb26.sh): `GET` 200 over 74 records with
  the pre-existing payload intact · one reviewed record returns `reviewedBy` + a Z-tagged `reviewedAt`
  (`caaaf260…`, `2026-08-27T07:08:35.963Z`) · **`opomba` appears nowhere in the body**, so half 2 is
  confirmed not leaking.
- **The timezone is proved, not eyeballed — and that mattered.** Comparing `reviewedAt` against the web
  backoffice would only have compared two *renderings*; had both applied the same wrong conversion it
  would have read as correct. So the script re-runs **TB-14's own diagnostic** instead, comparing a
  server-stamped instant against a client-supplied one on the same row: across the 10 most recent walks
  `createdAt − endedAt` spans **−0.3 s … +1.0 s** (the POST delay), where a session-offset shift would
  read ~3600 s / ~7200 s. `TB_OBHODI.USTVARJEN` and `OBRAVNAVANO` are both stamped
  `SYS_EXTRACT_UTC(SYSTIMESTAMP)` and read through the identical serializer, so `reviewedAt` is honest UTC.
- **Shipped:** ORDS live 2026-08-31; client in v1.6.0+15, **rolled out on the Play Closed testing track
  2026-08-31**.
- **⚠️ The v1.6.0+15 presentation was wrong, and a user said so immediately (fixed in TB-29).** The review
  fields shipped as two **unlabelled pills** sitting among the action pills — a bare e-mail and a bare
  date. The data was right and the warden still could not tell what they were, which is most of the
  original problem restated. Replaced with an `_ObravnavaCard`: a titled block, every value labelled,
  `caseStatus` moved in beside them with its TB-27 colour dot, and an explicit *"Zapis še ni bil
  obravnavan."* when unreviewed. Lesson worth keeping: *the field reaching the screen is not the feature
  landing* — half 1's whole point was that a verdict without context is the weaker half of a review loop,
  and an unlabelled date is exactly that.

### TB-27 · Colour the map dots by status obravnave, not age — restore parity with the web
`✨ Enhancement` · `P2` · `Done` (shipped v1.6.0+15; rolled out on the Play Closed testing track 2026-08-31, confirmed working on device; two follow-up defects fixed in TB-29, shipped v1.7.0+16 2026-08-31) · Updated: 2026-08-31

- **Wanted (user, 2026-08-26):** match narcis-vibed **NV-221**, which moved the web's disturbance
  dots from age-colouring to **status obravnave** colouring.
- **Why this is a restoration, not a divergence.** narcis-vibed **NV-81** originally coloured its
  dots by age *specifically for parity with this app* (red ≤31 d / orange ≤365 / blue older).
  NV-221 reversed that on the user's request and **accepted the loss of parity as its stated cost**.
  Doing the same here makes that cost temporary: the two apps agree again, at status instead of age.
- **⚠️ CLIENT-ONLY — no ORDS change needed.** Unlike TB-26, the data is already here: the list
  handler returns `status_obravnave` and `Disturbance.caseStatus` already holds it. One marker-colour
  expression is the core of it, at
  [`lib/screens/home_screen.dart`](../lib/screens/home_screen.dart) ~line 657, whose own comment
  states the current rule (*"Color encodes age … shape encodes authorship"*).
- **Reuse the web's exact palette** so the two apps cannot disagree about what *Zaključeno* looks
  like — `STATUS_COLORS` in narcis-vibed `web/src/lib/trsca/format.ts`: amber `#d97706` Odprto ·
  blue `#0a84ff` V obravnavi · green `#1b7a1b` Zaključeno · gray `#8e8e93` Predano drugi službi.
- **Keep unchanged, deliberately:** shape = authorship (own = filled disc, teammate = ring); the
  white halo (it is what makes any fill legible on any basemap — measured on the web side); and the
  **youngest-renders-on-top sort** (`sorted` by `observedAt` ascending, since `flutter_map` draws in
  list order) — a stacking rule worth keeping whatever the fill encodes, and leaving it alone means
  this change cannot shift the draw order. `ageBucketOf` and the **Starost** filter both stay.
- **⚠️ THE REAL SCOPE QUESTION, and it is not the colour.** The filter sheet offers **Starost ·
  Avtor · Obdobje** and has **no Status dimension at all** — NV-81 called the status facet a
  "deliberate web-only review facet". So after this change the colour would encode something the
  warden can neither filter by nor look up. Either add a **Status** section to
  [`motnje_filter_sheet.dart`](../lib/widgets/motnje_filter_sheet.dart) (which the web treats as its
  legend), or ship the standing *on-map legend* follow-up first. Colour without a key is worse than
  the age colouring it replaces.
- Also note `lib/data/disturbance_filter.dart:4` claims the age thresholds *"match the legend the
  warden sees"* — check what that legend actually is and update the comment, or it will describe a
  legend that no longer means age.
- **Needs a Flutter release.** Pairs naturally with TB-26 in one build.

- **The scope question resolved itself once the code was read (2026-08-31).** *"Add a Status section
  or ship the on-map legend first"* was a false choice: **there is no on-map legend and never was.**
  The comments in `disturbance_filter.dart:4` and `basemap.dart:176` that referred to "the legend the
  warden sees" pointed at the **filter sheet itself**, whose `_bucketRow` already draws a colour
  swatch beside each Starost option. So a **Status** section with swatches *is* the legend, using a
  pattern already in that file — no separate legend item needed, and the standing on-map-legend
  follow-up is no longer a prerequisite for this.
- **Implemented (2026-08-31, in source; Flutter release pending):**
  - `recordMarkerColorForStatus` in [`basemap.dart`](../lib/widgets/basemap.dart), wired into
    `_buildMarkers` ([`home_screen.dart`](../lib/screens/home_screen.dart)). Palette **verified
    against narcis-vibed source**, not transcribed from this item: `STATUS_COLORS` in
    `web/src/lib/trsca/format.ts` — amber `#d97706` · blue `#0a84ff` · green `#1b7a1b` · gray
    `#8e8e93`, **including its `?? "#8e8e93"` fallback**, so a fifth status added server-side draws
    gray rather than throwing.
  - **Status section** added to [`motnje_filter_sheet.dart`](../lib/widgets/motnje_filter_sheet.dart),
    swatches drawn from `recordMarkerColorForStatus` itself so legend and map cannot drift. It is
    **never hidden** when all loaded records share one status (unlike Avtor/Kategorija, which are
    choice lists) — precisely because it is the legend.
  - `MotnjeFilter` gained a `statuses` dimension. A record whose status is **outside** the four known
    values is **never hidden** by it: an unknown status silently vanishing off the map is a worse
    failure than an unfilterable dot.
  - Kept unchanged as this item required: authorship-by-shape, the white halo, and the
    youngest-on-top sort. `ageBucketOf` + the Starost filter stay; `recordMarkerColorForAge` survives
    as that filter's swatch source.
  - Stale comments fixed: `disturbance_filter.dart:4` (no longer claims the map encodes age) and the
    class doc, which said "three dimensions" while there were already four — now five.
  - **Tests:** new `test/record_marker_color_test.dart` pins the four hex values so a drift from
    narcis-vibed fails here; 6 status-dimension tests in `test/disturbance_filter_test.dart`; 2 sheet
    tests. Two pre-existing sheet tests needed `ensureVisible` — the taller sheet pushed their targets
    below the fold. Suite **117/117**.
- **⚠️ narcis-vibed now carries a stale comment of its own:** `web/src/lib/trsca/format.ts` (~line 54)
  still says *"The field app (narcis-nadzorniki) colours disturbance dots by AGE, not status"*. That
  becomes false when this ships. Worth an NV item.
- **Built into v1.6.0+15** (2026-08-31, archived `~/Releases/terenska-beleznica-1.6.0+15.aab`, signed with the
  upload key). **Needs no server change** — unlike TB-26 it works the moment the build is installed.
- **Shipped:** v1.6.0+15, **rolled out on the Play Closed testing track 2026-08-31**; confirmed working on
  device — changing a record's status in the back office changes its dot colour on the phone.
- **⚠️ Two defects this pass missed, both found on the rolled-out build and fixed in TB-29:**
  1. **The walk-detail map was left colouring by age.** TB-27 was scoped as "one marker-colour expression"
     and that was wrong — [`walk_detail_screen.dart`](../lib/screens/walk_detail_screen.dart) draws
     disturbance dots too, so for one release the two maps encoded the *same dot* by different rules.
  2. **Two colour legends at once.** Keeping Starost (red/orange/blue swatches) beside the new Status
     swatches read as two competing legends. Resolved by removing Starost — see TB-29.
### TB-35 · A confirmed delete still showed as unsynced — and the test that should have caught it was vacuous
`🐞 Bug` · `P1` · `Done` (shipped v1.10.1+20, rolled out 2026-09-03; **confirmed working on device**) · Reporter: Alexis (on the rolled-out v1.10.0+19) · Updated: 2026-09-03
- **Problem:** On v1.10.0+19 the delete worked, but the reporter had to hit sync manually before the app
  agreed it had. Claude had asserted the delete syncs immediately; the reporter said it did not, and was
  right about the observable behaviour.
- **Root cause — the indicator, not the delete.** The DELETE *did* go out and succeed in the same tap.
  But `_drainPendingDeletes` purged the row from `_records` while leaving its id in `_lastRemoteIds`, the
  snapshot of what the last pull said the server holds. `missingLocalCount` counts ids in that snapshot
  with no local row, so it became 1 → `pendingCount` 1 → the sync icon flipped to the orange
  `cloud_download` *"Prenesi z strežnika (1 manjkajočih)"* state. Tapping sync ran a pull, which
  refreshed the snapshot and turned it green. **From the user's seat that is indistinguishable from a
  delete that never synced** — the app said there was outstanding work, so there was no reason to
  believe otherwise.
- **Fix:** drop the id from `_lastRemoteIds` at the moment the row is purged. **`deleteWalk` had the
  identical defect** (pre-dating the delete queue — it removes the walk locally and never touched
  `_lastRemoteWalkIds`), fixed in the same pass, but **only on a confirmed server delete**: a walk
  removed locally whose DELETE failed genuinely *is* missing locally, and the badge saying so is right.
- **⚠️ The bigger finding: TB-2's load-bearing test was not testing anything.** The booted-`AppState`
  harness built the mock GET body with `http.Response(String, status)`, which encodes the body using the
  encoding named in the content-type header and **defaults to latin-1**. The fixtures contain
  `Natančna`, so the constructor threw `Invalid argument (string): Contains invalid characters`,
  `fetchRecords` wrapped it as a network `RemoteApiException`, and `_pullRemote` swallowed it **by
  design** (a failed pull is meant to be non-fatal). Net effect: **every pull in every harness test
  silently never ran.** So:
  - *"a failed delete stays queued and the pull does NOT resurrect it"* — described in TB-2 as the
    load-bearing regression test — passed without ever executing the merge it claimed to exercise.
  - `_lastRemoteIds` was always null, which is why this badge bug could not surface in tests either.
  - The mock needs `headers: {'content-type': 'application/json; charset=utf-8'}`. There is now a
    `_json` helper carrying that, and a `the harness pull actually works` test guarding the harness
    itself, because a silently-swallowed pull is invisible by construction.
  - **Both fixes were then verified by removal**: with the `_lastRemoteIds` line deleted the badge test
    fails `Expected: <0> Actual: <1>`; with the merge's `pendingDelete` branch deleted the resurrect test
    fails `Expected: empty Actual: [Instance of 'Disturbance']`. Neither had been checked that way
    before, which is the whole reason a vacuous test survived. **Do this for any test whose job is to
    catch a specific defect.**
- **Lesson, stated plainly:** the first thing to establish about a mock-backed test is that the mock is
  actually being reached. A swallowed error inside production code — here a deliberately non-fatal
  pull — will make a test pass for the wrong reason and keep passing.
- **Tests:** `the harness pull actually works`, `a confirmed delete leaves the sync badge clean`, and
  `a FAILED delete still reports honestly` (the mirror case: queued row → `pendingPushCount` 1 and
  `missingLocalCount` 0, so the badge is right in both directions). Suite **148/148**.
- **Built into v1.10.1+20** (2026-09-02, archived `~/Releases/terenska-beleznica-1.10.1+20.aab`, signed
  with the upload key). Build exit 0; analyze at the documented 10 info lints; suite 148/148; signer cert
  SHA-256 matches `upload_cert_sha256`; versionName 1.10.1 (1.10.0 absent), versionCode 20; manifest
  otherwise identical to v1.10.0+19. **No server change.**
- **Shipped:** v1.10.1+20, **rolled out on the Play Closed testing track 2026-09-03**. Its review took
  ~20 h against this app's usual ~1 h and cleared with no action taken — the submission was the fourth
  in eight hours. Turnaround baseline now recorded in
  [`PLAY_CLOSED_TEST.md`](PLAY_CLOSED_TEST.md) §7.1, with the one-release-a-day rule that follows from it.
- **Verified on device 2026-09-03** (reporter): deleting a record now completes without a manual sync —
  the icon goes straight to green. **That closes the delete work end to end**: TB-2's queue, TB-33's wire
  fix and TB-35's indicator are all confirmed on hardware, not just in tests. Worth noting given TB-33
  and TB-35 were both found *on rolled-out builds* that had passed a green suite — the on-device check is
  what actually settled this feature, twice.

### TB-33 · Delete never reached the server — ORDS 400 on every bodyless DELETE
`🐞 Bug` · `P1` · `Done` (shipped v1.10.0+19, rolled out on the Play Closed testing track 2026-09-02; **delete confirmed working on device**) · Reporter: Alexis (on the rolled-out v1.9.0+18) · Updated: 2026-09-02
- **Problem:** On v1.9.0+18 a delete disappeared from the phone and **never synced**. The queue worked
  exactly as designed — it held the row, retried on every sync, and did not lose it — but every attempt
  failed, so the record stayed on the server indefinitely. Reproduced on a record created two minutes
  earlier, so nothing to do with old or migrated rows.
- **Root cause — the client, not the server.** `RemoteApi._jsonHeaders` put
  `Content-Type: application/json; charset=utf-8` on **every** request, including bodyless ones. ORDS
  parses the request payload for a body-bearing method as soon as a JSON content type is declared, and an
  empty body is not valid JSON, so the `DELETE` was rejected by **ORDS itself before the PL/SQL handler
  ran**: `400 {"code":"BadRequest","message":"Expected one of: <<{,[>> but got: <<EOF>>"}`. That 400 is
  not in §9.3's DELETE row because the handler cannot produce it — it returns only 204/401/404/500.
- **How it was diagnosed.** The device log (`OPERATIONS.md` → Sync diagnostics, whose delete lines were
  added the day before for exactly this) gave `delete <uuid> FAILED, stays queued:
  RemoteApiException(400): {` on a loop. Then two unauthenticated `curl` DELETEs against the all-zeros
  UUID in production — the same probe [`test_disturbances.sh`](../tools/ords/test_disturbances.sh) runs
  first, safe because auth is checked before any DML — isolated the variable: **401 without the header,
  400 with it.**
- **⚠️ Why nothing caught it for months.** Three things lined up:
  1. `GET` survives the bad header — ORDS does not attempt payload parsing on GET — so the whole app
     looked healthy.
  2. The disturbance `DELETE` had **no UI path until TB-2**, so no bodyless Dart request was ever sent in
     anger. `updateRecord` was equally unexercised.
  3. [`test_disturbances.sh`](../tools/ords/test_disturbances.sh) adds `Content-Type` **only when it
     sends a body**, so the endpoint's own smoke test passed every time — which is how §9.3 came to call
     DELETE "smoke-tested" while the client could not call it at all.
  **The lesson worth keeping: a curl smoke test passing is not evidence the Dart client's request shape
  is right.** The two were never compared.
- **Fix:** split the headers by verb — `_authHeaders` (auth + `Accept`) for GET/DELETE, `_jsonHeaders`
  (adds `Content-Type`) for POST/PUT. **Also fixed `deleteWalk` and `deletePhoto`**, which carried the
  identical defect and had never been exercised either — two latent bugs closed alongside the reported
  one. Documented in ARCHITECTURE §9.3.
- **Tests:** a `the Content-Type contract` group in
  [`remote_api_test.dart`](../test/remote_api_test.dart) asserts that no bodyless request declares a
  Content-Type (and still authenticates), and that POST/PUT still do. Asserting the header contract
  per verb is the check that was missing — the existing `deleteRecord` tests never looked at headers.
  Suite **145/145**.
- **No data was lost.** Queued deletes are persisted, so the rows still marked `pendingDelete` on the
  device drain by themselves on the first sync after the fixed build is installed. Nothing to clean up
  by hand.
- **Built into v1.10.0+19** (2026-09-02, archived `~/Releases/terenska-beleznica-1.10.0+19.aab`, signed
  with the upload key). Build exit 0; analyze at the documented 10 info lints; suite **145/145**; signer
  cert SHA-256 matches `upload_cert_sha256`; versionName 1.10.0 in the AAB manifest (1.9.0 absent),
  versionCode 19; manifest otherwise identical to v1.9.0+18. **No server change** — the ORDS handler was
  correct all along.
- **Shipped:** v1.10.0+19, **rolled out on the Play Closed testing track 2026-09-02** — delete confirmed reaching the server on device.

### TB-34 · Delete from the record details view, not just the list row
`✨ Enhancement` · `P2` · `Done` (shipped v1.10.0+19, rolled out 2026-09-02) · Reporter: Alexis · Updated: 2026-09-02
- **Problem:** TB-2 put delete only on the *Seznam zapisov* row, which shows a type and a date. That is
  rarely enough to be sure which record you are looking at — the reporter's point is that **most delete
  decisions are actually made in the details view**, where the photos, location and time are visible.
- **Want:** The same delete action in the details view.
- **Built:** the identical `RecordActionsMenu` in `DetailScreen`'s AppBar — deliberately the *same*
  widget, so the confirm dialog and the `isLockedByReview` refusal cannot drift apart between two entry
  points. It gained an `onDeleted` callback: the list needs nothing (the row vanishes on its own because
  `AppState.records` hides it) but the detail screen must pop, or it would sit there showing a record
  that no longer exists. The `ScaffoldMessenger` is captured **before** the pop, or the confirmation
  snackbar would go with the route.
  - Shown for **own records only** — the list is author-scoped but the home map is not, and the server
    gate is org-wide (see TB-32). Hidden in TB-31's preview mode, where there is nothing to delete yet.
  - Moved to [`lib/widgets/record_actions_menu.dart`](../lib/widgets/record_actions_menu.dart): with two
    screens using it, leaving it in `record_list_screen.dart` made the two screens import each other.
- **Built into v1.10.0+19** alongside TB-33's fix.
- **Shipped:** v1.10.0+19, **rolled out 2026-09-02**.

### TB-32 · Edit a disturbance from the phone
`✨ Enhancement` · `P3` · `Blocked` · Reporter: Matjaž (via TB-2) · Updated: 2026-10-12
- **Demoted P2 → P3, 2026-10-12 (Claude's proposal; overrule freely).** The desktop now edits and
  deletes own records (narcis-vibed **NV-222**, live 2026-08-27; org admins hold
  `TERENSKA-BELEZNICA-ADMIN` for colleagues' records), and Matjaž's 2026-10 mail counts editing as
  solved. Field edit on the phone is still not requested. Given everything below, consider closing this
  unless wardens ask for it.
- **Problem:** Split out of [TB-2](#tb-2--delete-disturbance-entries-from-the-phone) on 2026-09-02. A
  warden who spots a wrong type, time or description on a saved record still has to go to the desktop
  back office. TB-31's preview catches mistakes *before* the commit; this is the after.
- **Want:** Edit a own record's fields from *Seznam zapisov* — the same form, prefilled, saving over the
  existing `motnja_id`.
- **⚠️ This is not a UI task. Three things sit under it:**
  1. **The phone's PUT clobbers the back office's case decision — needs an ORDS change.** The handler
     writes `status_obravnave = l_case_status` and `obhod_id = l_obhod_id`
     ([`disturbance_endpoints.sql:580`](../tools/ords/disturbance_endpoints.sql)). A warden fixing a typo
     would push their possibly-stale local status over a reviewer's verdict, silently reopening a closed
     case. It does **not** touch `obravnaval`/`obravnavano`/`opomba_uradna`, so those are already safe.
  2. **The web side has already decided the rule, and its reasoning names this app.** From
     `narcis-vibed` `project/ARCHITECTURE.md` (verified against source 2026-09-02, not paraphrased):
     *"`STATUS_OBRAVNAVE` and the three obravnava columns belong to NV-220's handler and its different
     gate — an author must not close their own case from the edit form, which is the same concern
     NV-220's follow-up raised about the phone's create-time status dropdown. `OBHOD_ID` is refused
     outright: on an absent-means-null wire, a panel that forgot to echo it would silently unlink the
     record from its patrol walk."* It **does** write `SPREMENJEN`/`SPREMENJEN_OD`. Match those rules
     rather than inventing new ones, and check whether that handler shipped before designing the phone's.
  3. **Offline edits are not queued.** `updateRecord` is still fire-and-forget, and the merge treats the
     server as authoritative — so an offline edit silently reverts on the next pull, the same class of
     bug TB-2 fixed for delete. Delete needed one boolean; edit needs field-level reconciliation, or a
     documented last-write-wins with the window made visible to the user.
- **Also worth settling:** the phone's own create-time `caseStatus` dropdown
  ([`form_screen.dart`](../lib/screens/form_screen.dart)) is the thing NV-220's follow-up objected to. If
  status is web-owned, that dropdown probably should not exist either — decide both together.
- **Server gate is org-wide, not author-scoped.** PUT/DELETE 404 only across organisations, so the UI is
  the only thing stopping a warden editing a teammate's record. Fine while *Seznam zapisov* lists own
  records only; worth an author check server-side if edit ships.
- **Reusable from TB-2:** the booted-`AppState` test harness in
  [`record_delete_test.dart`](../test/record_delete_test.dart) (fake stores/auth/connectivity/photos +
  `MockClient`) is what any queue test for this needs.
- **Discussion — BLOCKED on two decisions:** (a) does the ORDS PUT stop writing `status_obravnave`/
  `obhod_id` for everyone, or does the phone get a separate edit-scoped endpoint? (b) which fields are
  editable — text and types only, or location/time/photos too? Location and time are what a
  contested record turns on, so editing them silently is a different risk from fixing a typo.
- **Shipped:** —

### TB-31 · Preview the record before saving, with a way back to editing
`✨ Enhancement` · `P2` · `Done` (shipped v1.8.0+17; rolled out on the Play Closed testing track 2026-09-02) · Reporter: Alexis · Updated: 2026-09-02
- **Problem:** In [`form_screen.dart`](../lib/screens/form_screen.dart) *Shrani zapis* commits and pops
  in one tap — there is no review step and no undo. After that the only correction path is the desktop
  back office, because TB-2 (edit/delete on the phone) is still `Todo`. The warden's last look at the
  record is a column of form fields, not the record.
- **Want:** A preview step between the form and the commit that renders the record exactly as
  *Podrobnosti zapisa* will, with two actions: back to editing, or save.
- **Context — the client already has both halves, so this is small:**
  - `_save()` ([`form_screen.dart:340`](../lib/screens/form_screen.dart)) already validates, then builds
    the complete `Disturbance`, then calls `addRecord` + `pop`. The change is splitting it at the
    `addRecord` line: validate → build → push preview → save from the preview's callback.
  - `DetailScreen` takes a plain `Disturbance`, and `_liveRecord()`
    ([`detail_screen.dart:55`](../lib/screens/detail_screen.dart)) falls back to `widget.record` when the
    id is absent from `state.records` — which is exactly the unsaved-preview case. It renders an
    uncommitted record as-is.
  - `_ensurePhotos()` ([`detail_screen.dart:43`](../lib/screens/detail_screen.dart)) skips photos that
    have a `localPath` **or** `pendingUpload: true`. A fresh form's photos are both, so the preview does
    no network work.
  - Push the preview **on top of** the form. `_FormScreenState` holds all the field state, so popping
    back restores the filled form for free. Never pop-and-re-push the form.
- **Two blocks must be suppressed in preview** (suggest a `preview: true` flag on `DetailScreen`):
  1. **`_SyncBadge`** reads `record.pendingSync`, which the form sets `true` — it would announce
     "queued to sync" for a record that does not exist yet.
  2. **`_ObravnavaCard`** (TB-26/TB-29) would render *"Zapis še ni bil obravnavan"*, trivially true of
     every unsaved record and pure noise at the moment of commit.
- **Adjacent defect found while scoping this — likely TB-2's duplication root cause.** `_save` has **no
  in-flight guard**: `FilledButton.icon(onPressed: _save)` stays enabled while `addRecord`
  ([`app_state.dart:346`](../lib/state/app_state.dart)) awaits photo materialisation, the optimistic
  POST **and** the photo uploads — seconds on a weak link. A second tap re-enters `_save`, mints a
  second `_uuid.v4()` and files a second record. That matches TB-2 sub-task 1 ("POST is idempotent on
  the client UUID, so duplicates mean the client minted multiple records… likely a double-tap on save")
  exactly. Fix it in this pass whether or not the preview ships.
- **Discussion — RESOLVED 2026-09-02: mandatory.** The alternative (*Predogled* beside *Shrani*) is
  skipped by precisely the careless case that produces bad records. Built as mandatory with the save
  living on the preview, so it reads "review → save" rather than "save → are you sure"; the net cost is
  one tap in place of a blind commit.
- **Relation to TB-2:** complementary, not a substitute. Preview catches what the warden notices *before*
  committing; TB-2 covers everything noticed after. **This does not reduce TB-2's priority** — it is
  still `P1`, and the desktop back office is still the only way to fix a saved record.
- **Built 2026-09-02** — client-only, no ORDS/DB/schema change, no wire-payload change:
  - [`form_screen.dart`](../lib/screens/form_screen.dart) — `_save` → `_openPreview`: same validation,
    same `Disturbance`, but it pushes the preview instead of committing. Button is now
    *Preglej in shrani*. A `_previewOpen` flag stops a double-tap stacking two preview routes (saving
    from the top one would pop back into the second preview instead of out of the form).
  - [`detail_screen.dart`](../lib/screens/detail_screen.dart) — `preview` + `onSave` params
    (`assert(!preview || onSave != null)`), title *Predogled zapisa*, `_SyncBadge` and `_ObravnavaCard`
    hidden, and a `bottomNavigationBar` action bar: *Uredi* / *Shrani zapis*. The bar adds
    `viewPaddingOf().bottom` itself — Scaffold does not apply the gesture inset to that slot
    (ARCHITECTURE §15, pattern 1b).
  - **The double-tap guard** — `_handleSave` sets `_saving`, disables the button for the whole await,
    and shows *Shranjujem...*. See the TB-2 note below.
  - Tests: [`preview_before_save_test.dart`](../test/preview_before_save_test.dart) (4) and
    [`form_preview_flow_test.dart`](../test/form_preview_flow_test.dart) (3). The latter pins the claim
    that *Uredi* returns to a **filled** form — the failure mode a pop-and-re-push refactor would
    reintroduce silently. Full suite **132/132**; `flutter analyze` clean (the 10 remaining infos are
    all pre-existing).
  - **Not verified on a device.** Analyzer + widget tests only; the narrow-screen test (320 px) covers
    the action-bar layout, but the real gesture-bar check per ARCHITECTURE §15 needs a device — it is on
    the hand-over checklist for this release.
- **Built into v1.8.0+17** (2026-09-02, archived `~/Releases/terenska-beleznica-1.8.0+17.aab`, signed with
  the upload key). Build exit 0; analyze at the documented 10 pre-existing info lints; suite **133/133**;
  signer cert SHA-256 matches `upload_cert_sha256` with Owner `CN=Terenska beleznica`; versionName 1.8.0 in
  the AAB manifest (1.7.0 absent), versionCode 17 from `packaged_manifests`; `com.example` and
  `ACCESS_BACKGROUND_LOCATION` absent; all four `hardware.camera*`/`location*` features present.
  **Needs no server change** — it works the moment the build is installed.
- **Shipped:** v1.8.0+17, **rolled out on the Play Closed testing track 2026-09-02**.
- **Verified on device 2026-09-02.** The gesture-bar check ARCHITECTURE §15 requires for new
  bottom-of-screen chrome is **done**: on the A56, the *Uredi* / *Shrani zapis* row clears the navigation
  bar. That closes the last open verification on this item — the action bar is the app's first
  `bottomNavigationBar`, so the pattern is now confirmed, not just reasoned about (§15 pattern 1b).

### TB-36 · Emphasise municipal and NRP land on the map
`✨ Enhancement` · `P2` · `Blocked` · Reporter: Matjaž (status/wishlist mail, triaged 2026-10-12) · Updated: 2026-10-12
- **Want:** *"urediti vizualno poudarjenost občinskih / NRP zemljišč"* — make municipal and NRP land stand
  out, now that narcis-vibed's land module (TRŠCA) exists. Listed as planned and already agreed.
- **Blocked because no source exists that the phone can read** (narcis-vibed checked 2026-10-12):
  - TRŠCA (NV-250/254/310) keeps parcels in **Postgres on the VPS** (`trsca.parcela`; NRP = org 152,
    1,311 parcels), served only by Next.js `/api/trsca/*` behind a web session cookie + `ADMIN-TRSCA`.
    There is no bearer-token path, so the phone's TB token cannot read it.
  - The register does **not** store "municipal" or "Občina + NRP". The NRP sheet's
    `LASTNIK_OC`/`UPR_NRP`/`LAST_UPR` flags were dropped on import by design (NV-310 notes).
  - What *is* public: NV-368 `GET /api/parcele/obrisi?oseba=&ko=` on narcis.alittis.com — live GURS
    owner/manager outlines as GeoJSON with a `vloga` per feature (cap 5,000). GURS lists NRP as
    **manager** of 806 parcels and owner of none; Občina Cerknica holds 4,690. Using it would make the
    field app depend on the narcis-vibed VPS deployment, which ARCHITECTURE §10.2 records the app
    deliberately avoids.
- **Questions for Matjaž:** (1) Which land is meant: the park's own TRŠCA register (incl. *v nameri* /
  *oddano v zakup*), or GURS owner/manager = NRP plus which municipalities? (2) Is this for the phone
  map, the desktop Beležnica map, or both?
- **UX:** a tinted fill offered as one more row on the existing Parcele chip, not a new chip.
- **Cross-repo:** whichever source is chosen needs an endpoint the phone can read, in narcis-vibed or as
  a GeoServer layer. No NV item yet.
- **Shipped:** —

### TB-37 · Natural-monument filter in the Območja layer picker
`✨ Enhancement` · `P2` · `Done` (**v1.17.0+27 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-13**) · Reporter: Matjaž · Updated: 2026-11-16
- **Want:** *"dodan filter pri slojih za naravne spomenike"*. The web already has it: NV-84 gave the ZO
  layer a Vrsta filter that includes `naravni-spomenik`.
- **Reading (confirm with Matjaž):** natural monuments are shown and hidden separately from the rest of
  ZO. Today they are bundled into the ZO sublayer as one of seven `ZO_VRSTA` classes
  ([`obmocje_sheet.dart`](../lib/widgets/obmocje_sheet.dart)).
- **Client-only, verified.** The NarcIS GeoServer accepts the `CQL_FILTER` vendor parameter on
  `ZOS_ZO_PLG`/`ZOS_ZO_PNT` (probed 2026-10-12): `ZO_VRSTA='naravni spomenik'` and `<>` both
  return filtered tiles, and a non-matching value returns an empty tile. No server change is needed.
- **Shape:** split the picker's ZO row into *Zavarovana območja* and *Naravni spomeniki*
  ([`obmocja_picker.dart`](../lib/widgets/obmocja_picker.dart)) — one more checkbox, no new control.
  The identify call (GetFeatureInfo, [`obmocja_store.dart`](../lib/data/obmocja_store.dart)) must
  carry the same filter, or a tap lists monuments that are hidden on the map. `CQL_FILTER` takes one
  value per entry in `LAYERS`.
- Pairs with TB-40: the picker selection should be remembered.
- **Superseded 2026-11-12:** the `CQL_FILTER` shape above was for the GeoServer. Since TB-47 (v1.15.0+25) the phone
  draws the narcis-vibed tileset with the web's style, so the split is a style filter on `_cls`, still client-only.
- **Built (2026-11-12):** the picker's ZO row is now two rows, *Zavarovana območja* and *Naravni spomeniki* right under
  it (ARCHITECTURE *Območja s statusom*).
  - `ZosKind.ns` = the ZO features whose `_cls` is `naravni-spomenik`; `zo` = ZO without them. *Spomenik oblikovane
    narave* is a separate class and stays with ZO.
  - [`zos_render_style.dart`](../lib/data/zos_render_style.dart): when only one of the two is on, the three ZO layers
    get `["!=" | "==", ["get", "_cls"], "naravni-spomenik"]`, joined to the served filter with `all`.
    `kZosRendererRevision` 2 → 3, so no phone shows ZO tiles cached before the split.
  - [`obmocja_store.dart`](../lib/data/obmocja_store.dart): identify sorts each ZO feature into `zo` or `ns` by its
    `_cls`, so a tap never lists a hidden monument; the colour comes from the ZO legend.
  - [`map_layers_store.dart`](../lib/data/map_layers_store.dart): remembered as before (TB-40), plus `nsSplit: true`.
    A file from v1.16.0 or older that had ZO on gets *Naravni spomeniki* on too, so the update hides nothing.
- **Tests:** 14 new — `zos_render_style_test` (the filter per active set, a theme id per half, each split set through
  the renderer with no warning and no layer lost), `obmocja_store_test` (a monument hits as `ns` only when `ns` is on;
  the rest of ZO never as `ns`; the monument's legend colour) on a new real tile `z15-17797-11596.mvt` (Frajhajm,
  saved 2026-11-12 from the live archive, version `106b1f98a980`, the fixtures' own), `map_layers_store_test` (the
  pre-split file, the post-split round trip). Each verified by removing the code it covers. Live drift guard
  (`ZOS_LIVE=1`) passes. Full suite 283 pass, 1 skipped (network).
- **On the A56 (2026-11-12, the real HomeScreen through a stand-in session, `misc/tb37-check/`, live VPS tiles):** ZO
  only — Cerknica tap lists Notranjski regijski park, the park is tinted; at Fram no monument dot, a tap lists nothing,
  *spomenik oblikovane narave* still drawn. Monuments only — the park gone and a Cerknica tap lists nothing; at Fram the
  orange dot, a tap lists *Morje – Jozefovičeva smreka* with the *Naravni spomenik* badge. Each choice saved to
  `map_layers.json` with `nsSplit: true` and restored after a reinstall.
  - **It found a bug the tests had missed:** the picker sheet overflowed by 3 px, cutting off *Mednarodno varovana
    območja* — the default sheet stops at 9/16 of the screen. Fixed in
    [`obmocja_picker.dart`](../lib/widgets/obmocja_picker.dart) (`isScrollControlled` + a scroll view); on the A56 all
    seven rows show and the last toggles. [`obmocja_picker_test.dart`](../test/obmocja_picker_test.dart), 2: every row
    on screen at the A56's size, and a 360 × 480 screen scrolls to the last row, which toggles. The second fails
    without the fix (overflow 177 px); the first does not, because the test font draws shorter rows than the phone.
    Suite 285 pass, 1 skipped. The release AAB was rebuilt with the fix (same 1.17.0+27, never uploaded).
- **Shipped:** **v1.17.0+27**, archived `~/Releases/terenska-beleznica-1.17.0+27.aab` (signed with the upload key);
  **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-13**.
- **Reporter informed 2026-11-13** (mail to Matjaž, sent by Alexis): natural monuments are their own row in v1.17.0; the
  next version makes *Zavarovana območja* a parent row over them (TB-60). Asked whether that matches what he meant, or
  whether he wants a filter by every ZO class like the web's (NV-84).
- **Reporter confirmed 2026-11-16** (his reply mail): checked on his phone, the monuments row works; he agrees with
  the TB-60 parent-row layout. No filter by every ZO class asked for, so the open reading above is settled.

### TB-38 · Forward a record to the head of supervision by e-mail (opt-in)
`✨ Enhancement` · `P2` · `Blocked` · Reporter: Matjaž · Updated: 2026-11-27
- **Want:** a tick box the observer sets before submitting. When it is set, an e-mail *Obvestilo o
  motnji* goes to the org's head of supervision with every attribute (šifra, observer, location,
  description, photo). For NRP the address is `nadzor@notranjski-park.si`. TB-15's reports also want
  to export "all forwarded records", so the choice must be **stored on the record**, not only acted on.
- **The server must send it, not the phone.** Records are often saved offline, and the phone has no
  mail transport. A `mailto:` or share-sheet hand-off would leave the app and lose the stored flag.
- **Design constraints found in triage:**
  1. **Photos land after the record.** `addRecord` POSTs the record and then uploads the photos one by
     one (§13). A mail sent on the record POST would usually go out without its photo. The send needs
     its own step once the photos have drained (a queued `notify` call), or a server job that waits
     for them.
  2. **The TB stack has no mail yet (re-checked 2026-11-24, after the cutover).** narcis-vibed's web
     source sends none (no nodemailer, sendMail or smtp). On the same VPS, Račun NarcIS (narcis-racun)
     does: nodemailer over SMTP to Oracle Cloud Email Delivery, signed as alittis.com, through one
     rate-limited sender (`web/src/lib/racun/posta.ts`) that knows only its own mail kinds (sign-up,
     reset, help). Its caps are 3 mails an hour and 10 a day per recipient address, so a single
     head-of-supervision address would hit them if this went through that sender as it stands. Whether
     narcis-vibed gets its own sender on that relay, or Račun's sender takes a new kind, is undecided.
     The 2026-10-12 route, an ORDS handler calling `APEX_MAIL`, is moot: since T0 (2026-10-15) records
     are written to Postgres by narcis-vibed, not by ORDS.
     **Sender scope (2026-11-27).** The owner asked for it (*"Scope the sender"*) after TB-39's mail. Nothing is
     decided or built. The scope was read from narcis-vibed and narcis-racun `origin/main`. One sender serves both
     consumers, TB-39's *Predlagaj* and this item, and each consumer is designed on its own.
     - **Recommended: narcis-vibed gets its own sender** rather than a new kind on Račun's. Račun's `posta.ts` is
       bound to its own database, its audit table (`racun.dogodek`) and five closed kinds, so a new kind there would
       mean a service-to-service endpoint on the identity service. The own sender copies only the transport:
       nodemailer over SMTP 587 STARTTLS to the same OCI Email Delivery relay (eu-frankfurt-1). narcis-vibed does not
       yet depend on nodemailer.
     - **Limits:** a small cap per signed-in sender plus a service-wide cap, not a port of Račun's limiter, which
       guards anonymous forms. A cap is still required: both apps sign as alittis.com, and Račun's resets are its way
       in when Oracle is down. The counts need a table in `beleznica` schema v4 (v3 is NV-622).
     - **Mail text:** *Predlagaj* sends a link to the record behind login, never record content or anything typed
       (Račun's RN-13 lesson). This item asked for the attributes in the mail. Whether it sends content or only a
       link is this item's own decision.
     - **Recipients are resolved on the server, never taken from the request.**
       - *Predlagaj* goes to the holders of `TERENSKA-BELEZNICA-ADMIN` in the proposer's org. Their addresses are in
         the VPS nightly mirror (`raw.narcis_uporabniki.email`, `raw.narcis_uporabniki_funkcionalnosti`). But
         `app_beleznica` holds grants on schema `beleznica` only, so the lookup needs its own path. ~~(a narrow grant or
         function)~~ `raw` asserts that no app role holds a grant (narcis-vibed NV-311), so the path is a served copy
         derived nightly, as TRŠCA's user picker is: `beleznica.skrbnik` (NV-642).
       - The mirror runs a day behind, so a grant made today is missed until the next load, as Matjaž's was on
         2026-11-25. ~~`email` can also be null.~~ Every NarcIS login is an e-mail (owner, 2026-11-27); the derive
         script already falls back to `app_user`, so every admin has an address.
       - The alternative is a per-org address set by hand, the same table as constraint 3.
       - This item: constraint 3's org → address table.
     - **Owner prerequisites:**
       - An approved sender in OCI: a new `…@alittis.com` address, or `prijava@alittis.com` reused.
       - An SMTP credential for it.
       - `deploy/scripts/setup-mail-env.sh` in narcis-vibed, the same shape as Račun's.
       - alittis.com's DKIM (selector `apex`) is in place (narcis-racun ARCHITECTURE). ~~Whether it signs a second
         approved sender too: unknown.~~ **It does (2026-11-27):** the test mail from `beleznica@alittis.com` carries
         `d=alittis.com`, `dkim=pass`, DMARC pass.
     - **Network:** VPS-82 (2026-11-10) found no egress restriction on any app unit, so narcis-vibed reaches the relay
       as Račun does. Recheck before the build.
     - **Privacy:** OCI Email Delivery becomes a processor for narcis-vibed's mail (recipients' addresses, the
       proposer's name). Which notice needs an edit: `STATUS: UNKNOWN – REQUIRES CONFIRMATION`.
     - ~~**For the owner to decide:**~~ **Decided (owner, 2026-11-27):**
       1. **Own sender** in narcis-vibed on the OCI relay; Račun is not touched.
       2. **A new From address** at alittis.com (e.g. `Terenska beležnica <beleznica@alittis.com>`), apart from
          `prijava@alittis.com`. The owner approves it in OCI; a test mail's headers settle the DKIM unknown above.
       3. ***Predlagaj*'s recipients come from NarcIS grants:** the holders of `TERENSKA-BELEZNICA-ADMIN` in the
          proposer's org, from the nightly mirror. It needs one narrow read path for `app_beleznica` (one org's admins'
          logins only). A right granted today counts from the next load.
       4. **Caps: 20 mails a day per user, 100 an hour for the whole service.**
       5. **The mail's link opens the record** (owner, 2026-11-27), as `?sloji=tb&motnja=<uuid>`.
       ~~Next: a narcis-vibed NV item.~~ **Built 2026-11-27 as narcis-vibed NV-642** and
       LIVE 2026-11-27 14:26:42 UTC as narcis-vibed NV-642 (`aebaa5cd`, schema v4; mail on 15:15:27 UTC, a test mail arrived; 3 admins in 2 orgs derived, Tomaž and Matjaž among them). NV-642 is canonical for the sender. TB-38 can send through
       `lib/beleznica/posta.ts`; its own recipient (constraint 3) is still its own decision.
  3. **There is no per-org recipient store.** A small org → address table is needed. Hide the tick box
     for orgs without a recipient rather than offer a choice that does nothing.
- **Schema (corrected 2026-11-24; the 2026-10-12 text targeted Oracle `TB_MOTNJE`):** a flag and a
  timestamp on `beleznica.motnja`, plus the recipient table, as a numbered block in narcis-vibed
  `deploy/postgres/beleznica_schema.sql`; the `/app/v1` disturbance GET/POST carry the flag.
  narcis-vibed shows the flag on the record and offers it as an export filter.
- **UX:** the tick box sits on the preview screen (TB-31) next to *Shrani zapis*, the moment the
  observer commits. The preview names the recipient (*Obvestilo bo poslano: …*).
- **Blocked on:** (a) a mail path for narcis-vibed (constraint 2; the 2026-10-12 blocker, `APEX_MAIL`
  from ORDS, is moot); (b) the recipients for orgs other than NRP.
- **Shipped:** —

### TB-39 · Hot spots (*vroče točke*) — recurring named points that collect records over time
`✨ Enhancement` · `P2` · `Doing` (phase 1 shipped: server half narcis-vibed NV-622 2026-11-25, phone half v1.20.0+30 rolled out 2026-11-26 and proved on production; position rule since TB-64; **phase 2 regrouping LIVE 2026-11-26 08:42:24 UTC as narcis-vibed NV-628**; ***Predlagaj* LIVE 2026-11-27 14:26:42 UTC as narcis-vibed NV-642 (`aebaa5cd`, schema v4; mail on 15:15:27 UTC, a test mail arrived; 3 admins in 2 orgs derived, Tomaž and Matjaž among them)**) · Reporters: Matjaž, Tomaž (proposal *Predlog »Vroča točka«*, 2026-08-27) · Updated: 2026-11-27
- **Want (Tomaž's proposal):** permanent named points (*Zapornica Nova Karlovica*, *Zadrževalnik
  Rešeto*, a dump site) where any warden adds a new record on each visit, instead of creating a new
  one-off point every time. Modelled on eBird hotspots.
  - **Created by** an authorised admin per org (NRP: Matjaž, initially Tomaž), plus ZRSVN generally.
  - **Proposed** via a *Predlagaj za vročo točko* button on a record, **desktop only**, which mails the
    admin (the "sito"). The admin gives each one a short name.
  - **Distinct on the map**, and shown when a record's location is chosen. Tapping one lists its
    records, newest first.
  - **Existing records are regrouped by hand** in the desktop edit, never automatically: authors their
    own, the org admin colleagues'. Proximity is not relation (Tomaž: a dump-site hot spot versus an
    unrelated "bike off the trail" record a few metres away).
- **Mostly back-office work.** Creating, naming, proposing and regrouping are all desktop
  (narcis-vibed). The phone shows hot spots and attaches a new record to one.
- **Already in place** (narcis-vibed, verified 2026-10-12, re-checked on the Postgres side 2026-11-24):
  - The org-admin role exists: `TERENSKA-BELEZNICA-ADMIN` already lets its holder edit and delete
    colleagues' records within the org (NV-222). Constant: `web/src/lib/auth/functions.ts`
    (`BELEZNICA_ADMIN_FUNCTION`).
  - The desktop edit handler `web/src/app/api/beleznica/motnje/[id]/zapis/route.ts` is where
    regrouping would go.
- **No cross-org (ZRSVN-wide) admin exists.** Every TB handler is org-scoped, and cross-org review is
  an open NV question. "ZRSVN may create anywhere" is therefore a separate decision.
- **UX recommendation (simplicity):** Tomaž's *first* option — hot spots drawn on the location picker
  and the home map, tap one to attach. **Not** a third entry button beside Foto/Šifrant: the speed dial
  holds two intents by design (ARCHITECTURE §14). Optionally, when "+" is tapped within ~50 m of a hot
  spot, the form offers it as a one-tap suggestion. Never auto-attached, given the proximity example.
- **Proposed phasing:**
  1. The admin creates hot spots on the desktop. The phone shows them, attaches records and lists a
     hot spot's records.
  2. *Predlagaj* + the mail to the admin, and regrouping in the desktop edit. **Needs a mail sender
     first** (see *Mail* below).
- **Data (corrected 2026-11-24; the 2026-10-12 text targeted Oracle `TB_MOTNJE`):** a new table in
  narcis-vibed's Postgres schema `beleznica` (id, org, name, lat/lon, creator) and a nullable FK on
  `beleznica.motnja`, added as a `v3` block at the bottom of `deploy/postgres/beleznica_schema.sql`
  with its `beleznica.schema_version` row (v2 is NV-615). `org_id` is a plain integer stamped from
  the session, as on the other tables (no FK leaves the schema). The field-app API
  `/api/beleznica/app/v1` needs a hot-spot list and must accept the hot-spot id on a record. The
  backup already dumps the whole schema (`pg_dump -n beleznica`), so it covers the new table. A
  record on a hot spot still stores its own lat/lon, so maps, exports and the web keep working
  unchanged. That lat/lon is the warden's own point, not a copy of the hot spot's (owner, 2026-11-25;
  this bullet said "copied from the hot spot" until then — see *Decided 2026-11-25* below).
- **Mail (corrected 2026-11-24):** phase 2 was to reuse TB-38's mail path, but TB-38 is blocked on
  `APEX_MAIL` from ORDS, which the cutover made moot. No outbound mail sender was found in
  narcis-vibed's web source on 2026-11-24 (searched nodemailer, sendMail, smtp; the lib files that
  mention mail only store addresses). Račun NarcIS on the same VPS does send mail; see TB-38's
  constraint 2. *Predlagaj*'s mail needs a narcis-vibed mail path first, as does TB-38.
- **Hidden scope in example (3)** (Rešeto: "2 boats, 5 anglers, 12 walkers…"): records have **no
  count per type**, since types are a plain multi-select. This is a separate question for
  Matjaž/Tomaž, not part of the hot-spot MVP.
- **Answers TB-9's open question.** "Per monitored point" is exactly a hot spot. A visit with nothing
  found becomes a hot-spot record with no disturbance — revisit TB-9 once phase 1 exists.
- **Sequencing (corrected 2026-11-24):** the 2026-10-12 text had narcis-vibed **NV-259** still to
  come. Its cutover (T0) ran on 2026-10-15: production serves Terenska beležnica from Postgres, and
  `TB_*` are frozen read-only (NV-259 D8). Hot spots are narcis-vibed Postgres work plus the phone,
  with no Oracle/ORDS change.
- **Decided (owner, 2026-11-24)** — the three questions this item was blocked on:
  1. **Phase 1 is the first cut.** The admin creates hot spots on the desktop; the phone shows them,
     attaches new records and lists a hot spot's records. *Predlagaj*, its mail and regrouping are
     phase 2, which also waits on TB-38's mail path.
  2. **Create right: `TERENSKA-BELEZNICA-ADMIN`, own org only.** ZRSVN-wide creation is not in scope; it
     would need a cross-org right that does not exist.
  3. **UX: hot spots drawn on the location picker and the home map; tap one to attach.** No third
     button on the speed dial. The ~50 m one-tap suggestion is not part of phase 1.
  Still open, outside phase 1: the count per type (example 3). Next: phase 1 needs a server half in
  narcis-vibed (table, desktop create, `/app/v1` list + the id on a record) before the phone side.
- **Reporters informed 2026-11-24** (mail to Tomaž and Matjaž, sent by Alexis): the two steps, the
  create right per org (none ZRSVN-wide), tap-to-attach and nothing attached automatically; no date
  given. Asked: (1) who at NRP gets the create right, (2) whether they need a count per type, and if
  so only on hot spots or on every record. **Question (1) answered 2026-11-25 (owner): Matjaž and
  Tomaž both get the create right** (`TERENSKA-BELEZNICA-ADMIN`). Checked by NV-622 against the VPS
  nightly mirror of NarcIS grants (2026-11-25, both NRP org 152): Tomaž (user 253) holds it; Matjaž
  (user 986) held only `TERENSKA-BELEZNICA` then. **He has function 642 (`TERENSKA-BELEZNICA-ADMIN`) since
  later on 2026-11-25** and sees *Nova vroča točka* (relayed by the owner; narcis-vibed NV-622, `0e62060a`).
  Question (2), the count per type, is still awaiting their answer.
- **Phase 1 server half: narcis-vibed NV-622, LIVE 2026-11-25 09:29:57 UTC** as `469504d5`
  (owner's go: "deploy NV-622"; schema v3 on production 09:09:28 UTC; backup 374 and the restore
  drill passed after it). Schema v3: table `beleznica.vroca_tocka` (uuid minted on the server, names
  unique per org case-folded) and nullable `motnja.vroca_tocka_id`, FK'd with `org_id` so a record can
  only name its own org's hot spot. Desktop: a *Vroče točke* tab with *Nova vroča točka* for
  `TERENSKA-BELEZNICA-ADMIN` (and SUPERADMIN), own org. NV-622 in narcis-vibed's BACKLOG is canonical
  for the contract; what the phone half needs from it:
  - `GET /api/beleznica/app/v1/hotspots` → `{"hotspots":[{"id","name","latitude","longitude",
    "createdAt","createdBy"}]}`, caller's org only, by name; same gate as every route (401/426/503).
  - `GET disturbances`: a record carries `hotspotId` (uuid string), absent when none. The phone lists a
    hot spot's records from this list.
  - `POST disturbances` may send `hotspotId` (absent, `null` or `""` = none); lat/lon stay required and are stored as sent.
    Unknown, another org's or malformed → **400 `{"error":"unknown_hotspot"}`**, decided after
    skip-if-exists. `_sendAndMarkSynced` (`lib/state/app_state.dart`) keeps a record queued on any
    `RemoteApiException`, so the phone must drop the link on that 400 and resend, or a hot spot lost in
    a restore strands the record.
  - No update call: PUT answers 405, so nothing on the wire can link or unlink a record after it is
    sent.
  - Proved on production later on 2026-11-25: the desktop create. The owner created *ARSO* (org 136, 14:01:55 UTC),
    **the owner's test hot spot, kept on purpose**: do not remove it, and do not count it as an org's real use
    (narcis-vibed `2f014a05`). NRP had no hot spot at 14:23 UTC. Not proved yet: a phone-linked record (0 linked at
    14:23 UTC; no released build sends `hotspotId`).
- **Decided 2026-11-25 (owner): a linked record keeps the warden's own position.** The link names
  the place; the record keeps where it was taken. The first live build (`469504d5`) stored the hot
  spot's lat/lon instead, reading the *Data* bullet's old "copied from the hot spot" literally; with no
  update call a dropped point could never be recovered. The server fix went live 12:28:51 UTC as
  `62e5d0df` (no schema change), and production held 0 linked records before it, so nothing was lost.
  **Phone half:** send the warden's own lat/lon on a linked record, exactly as for any record.
  **Reversed 2026-11-26 by the owner: a linked record is at the hot spot. See TB-64.**
- **Phone half built 2026-11-25** (`cf8ad19`; released in v1.20.0+30, see *Shipped*). Contract checked
  against narcis-vibed `origin/main` source, not this item's paraphrase: `vroce-tocke.ts` sends numbers as numbers and
  every field but `id` absent-on-null; `app.ts` answers `{"error":"unknown_hotspot"}` after skip-if-exists.
  - **Wire:** `Disturbance.hotspotId` / `RemoteDisturbance.hotspotId` (and `toLocal`), sent only when set, beside the
    warden's own lat/lon; `RemoteApi.fetchHotspots` (`GET hotspots`, entries without a name or coordinate skipped);
    `hotspots` added to `foldPath`'s resource names (TB-59 counts the route as `/hotspots`, not `/:id`).
  - **Sync:** the list cached in `hotspots.json`, pulled last in `syncAll`, kept on a failed pull, emptied at logout. On
    400 `unknown_hotspot` the record is unlinked and sent once more (`_unlinkUnknownHotspot`); nothing else unlinks.
  - **UI (the owner's UX, 2026-11-24):** diamonds in the web's `#C2410C` on the home map (with the Motnje layer) → a sheet
    with the name, its records newest first and *Foto* / *Šifrant*; diamonds in the Karta picker, a tap attaches without
    moving the pin; a removable chip in the form; a *Vroča točka* pill in detail and preview.
  - **Proof:** suite **341 passed + 1 skipped** (baseline 308 + 33 new in `test/hotspots_test.dart`); six guards proven
    by removal (the unlink, `toLocal`, the payload key, the logout wipe, the picker not moving the pin, the hot spot
    drawn above the pin). Found in review after the emulator run, where the pin was always placed away from the diamond:
    with the warden's fix AT the hot spot (the usual case) the picker's pin, drawn after the hot spots, took the tap and
    moved instead of attaching. Hot spots are now drawn last in both maps, above the pin and the blue GPS dot; the test
    for it failed before the change. The home map's order has no test (`HomeScreen` needs GPS, stores and the tile
    overlay) and was not seen on a device with a GPS dot. Five existing
    test stubs gained `GET hotspots`, as the live server answers it. `flutter analyze`: the 18 pre-existing infos, none
    new.
  - **Android emulator, 2026-11-25** (debug build, against a local stub of the NV-622 handlers and of Račun's browser
    step; screenshots, stub and log in gitignored `misc/tb39-check/`):
    1. Home map → *Zadrževalnik Rešeto* → *Šifrant* → Karta (pin placed away from the hot spot) → saved: POST carried
       `hotspotId` and the warden's own 45.78345, 14.35604 (the hot spot is at 45.7945, 14.3612) → 201; the sheet then
       listed it (*1 zapis*).
    2. "+" → *Šifrant* → Karta, tap on *Zapornica Nova Karlovica* (attached, pin unmoved), saved while the stub answered
       503 → queued; the stub then dropped that hot spot → sync: 400 `unknown_hotspot` → resent unlinked → 201, the
       device's copy `hotspotId: null`, the hot-spot cache down to one; TB-59 reported the 503 and the 400 (204).
    3. The form's chip × removes the hot spot. The run found the chip centred under *Lokacija*; now left-aligned.
    Location Accuracy was declined (privacy default), so the emulator had no GPS fix and positions were placed with
    Karta. Not done: the *Foto* entry from the sheet (same `_startPhotoFlow` as "+"), an A56 check.
  - **Choices made here (the owner may overrule):** the picker tap attaches without moving the pin; a dropped link is
    silent (counted in TB-59, no message to the warden); hot spots ride with the Motnje layer, not a chip of their own,
    and ignore the Motnje filter.
  - **Proved on production 2026-11-26** (after the v1.20.0+30 rollout; read-only query on the VPS, `narcis_spike` as
    `app_beleznica`): one phone-linked record on *ARSO* (org 136), observed 06:11 UTC, stored 15.7 m from the hot spot
    with *Natančna* accuracy, so the warden's own GPS position, not the hot spot's. *ARSO* is the owner's test hot
    spot, kept on purpose: not to be removed or counted as real use.
- **Shipped:** phase 1 in **v1.20.0+30** (built 2026-11-25, `~/Releases/terenska-beleznica-1.20.0+30.aab`, signer
  and manifest verified), **rolled out on the Closed testing track, confirmed by the owner 2026-11-26** (tested on the
  phone; commits `cf8ad19`, `9a4130a`). Privacy policy: no
  edit due. A hot-spot link is a choice from the org's list, like TB-42/43's fields, and the phone does not keep a hot
  spot's `createdBy`.
- **Kept open for phase 2 (owner, 2026-11-26)**, so `Doing` → `Todo`. Phase 2 is *Predlagaj za vročo točko* with its
  mail to the admin, which waits on a narcis-vibed mail path (as TB-38), and regrouping existing records in the
  desktop edit, which does not. The count per type (example 3) is still awaiting Matjaž and Tomaž.
- **Phase 2 decided (owner, 2026-11-26), so `Todo` → `Doing`:**
  - **Regrouping only.** *Predlagaj* and its mail stay parked until narcis-vibed has a mail sender.
  - **TB-64's position rule** holds on the desktop too: choosing a hot spot puts the record's location on its point,
    and moving the pin takes it off.
  - Built from this session in an isolated narcis-vibed worktree.
- **Phase 2 regrouping built 2026-11-26: narcis-vibed NV-628**, **LIVE 2026-11-26 08:42:24 UTC** as `1f9aa238` (rebased
  from `474abd42`; narcis-vibed DEPLOYMENT §3.6 NV-628). Not owner-accepted; no schema change. NV-628 is canonical for the server and the editor. In short:
  - The desktop *Uredi zapis* gets a *Vroča točka* select. Authors use it on their own records and the org admin on
    colleagues' (the existing `zapis` gate).
  - `zapis` takes an optional `hotspotId`. Absent leaves the link alone; `null` unlinks; anything but the org's own
    hot spot is 400 `unknown_hotspot`.
  - Checks: p3 writes 157/0, four guards proven by removal; p4 196/0; browser-checked against a scratch copy.
- **The phone needs no change for phase 2.** `_mergeRemoteIntoLocal` takes the server's copy of every synced record on
  each pull, the link and the coordinates included. So a desktop regroup reaches the phone on its next sync, and the
  hot spot's sheet lists the record then.
  - New test in `test/hotspots_test.dart`: *a desktop regroup reaches the phone on the next pull, both ways*. It goes
    red when the merge keeps the phone's copy.
  - Suite **345 passed + 1 skipped**; nothing to release.
  - Not checked on a device; the test pins the merge.
- **Deployed 2026-11-26** (the owner: *"deploy NV-628"*): build rc 0, restart 08:42:24 UTC, gates 401/405 without
  credentials. The `vroca_tocka_id` column comment was run as `narcis_owner`. Production then held 1,614 records, 1
  linked and 1 hot spot, the owner's test *ARSO*.
- **Proved on production 2026-11-26** (the owner: *"All went as predicted"*). The owner regrouped the *ARSO* test record
  (`2312051a…`, org 136) on the desktop: *Brez*, then *ARSO*, saved at 09:18:46 UTC.
  - A read-only query shows it on the hot spot's exact point (46.0652930, 14.5137000), *Približna*, linked. Its
    UREDITEV row keeps the old point, 15.7 m off with *Natančna*.
  - The owner reports the A56 showed it at the diamond after a sync. That is the phone's pull taking a desktop
    regroup, as the new test predicts.
  - Re-picking the same hot spot alone does nothing (narcis-vibed NV-628).
- **Blocked (2026-11-26):**
  - *Predlagaj za vročo točko* waits on a narcis-vibed mail sender, the same blocker as TB-38. The owner parked it.
    **The sender was scoped 2026-11-27**, in TB-38's constraint 2, and the owner decided it the same day: own sender, a
    new alittis.com From address, the org's `TERENSKA-BELEZNICA-ADMIN` holders as recipients, 20 a day per user and 100
    an hour in all. ~~Nothing is built; next is a narcis-vibed NV item.~~ **Built 2026-11-27 as narcis-vibed NV-642**
    and LIVE 2026-11-27 14:26:42 UTC as narcis-vibed NV-642 (`aebaa5cd`, schema v4; mail on 15:15:27 UTC, a test mail arrived; 3 admins in 2 orgs derived, Tomaž and Matjaž among them): the button in a record's detail, the mail to the org's admins
    with a link that opens the record, schema v4, the nightly admin list. NV-642 is canonical for the checks.
    **The phone needs no change:** *Predlagaj* is desktop only, and schema v4 touches no `/app/v1` route.
    ~~Live only after the owner's OCI steps and a deploy.~~ Not proven on production: a real proposal by a real warden.
    DKIM settled: the test mail is signed `d=alittis.com` and passes DKIM and DMARC (narcis-vibed NV-642).
    **Unsubscribe, 2026-11-27:** OCI's own one-click unsubscribe would land on its tenancy-wide suppression list and
    silently stop Račun's mails to that admin too. narcis-vibed NV-651 (the owner: *"Yes, fix it"*, the opt-out recorded)
    gives each mail its own `List-Unsubscribe`; a test through the relay proved OCI keeps it. **LIVE 2026-11-27
    16:06:59 UTC** (`04153dde`, schema v5); an opted-out admin is skipped, *Prijavi me znova* undoes it.
  - The count per type (example 3) still awaits Matjaž and Tomaž (asked again 2026-11-27).
  - ~~Still to do: tell Matjaž and Tomaž that existing records can now be regrouped in *Uredi zapis*.~~ **Told
    2026-11-27** (mail to both, sent by the owner). It covered:
    - regrouping in *Uredi zapis* (authors their own records, the admin colleagues'; the phone shows it after a sync);
    - TB-64's position rule (a record on a hot spot is at its point, *Približna*; changing the location drops the
      link; from app 1.21.0);
    - the desktop map's diamonds;
    - *Predlagaj* still waiting on mail.

### TB-40 · Remember map-layer settings across app restarts
`✨ Enhancement` · `P2` · `Done` (shipped v1.11.0+21; rolled out on the Play Closed testing track 2026-10-12, confirmed on device) · Reporter: Matjaž · Updated: 2026-10-12
- **Want:** the last-used layer setup (e.g. Natura 2000 off) survives a restart. Today every toggle is
  widget-local and resets: `_activeZos` defaults to N2k on (ARCHITECTURE §10.2), and the Motnje
  filter is explicitly not persisted (TB-6).
- **Persist:** basemap mode, the Območja selection (incl. TB-37's split), Parcele, and Motnje/Obhodi
  layer visibility.
- **Do not persist the Motnje filter's author/date/status window.** A date window remembered from last
  week silently hides every new record, and nothing tells the warden a filter is on. Remembering layers
  is safe; remembering filters is not.
- **Client-only.** The app has no `shared_preferences` dependency, but it already persists JSON through
  `path_provider`, so a small settings file needs no new package. Clear it on logout with the other
  user state.
- **Built 2026-10-12:**
  - [`map_layers_store.dart`](../lib/data/map_layers_store.dart): `MapLayers` is the basemap, the
    Motnje / Obhodi / Parcele visibility and the Območja set; `MapLayersStore` keeps it in
    `map_layers.json`, the same shape as `MapViewStore`.
    - Tolerant parsing: a damaged file, or an unknown or missing value, falls back to the defaults one
      field at a time.
    - An all-off Območja set stays off.
  - [`home_screen.dart`](../lib/screens/home_screen.dart): the fields start at `MapLayers.defaults`, and
    `_restoreLayers` applies the saved choice on start. Every layer change goes through `_setLayers`,
    which saves — grep confirms no other assignment site.
  - **The Motnje filter is not persisted** (the reason is above); the field comment now says so.
  - **Not cleared on logout — a change from the plan above.** Layer choices are device UI settings, not
    user data, like the map viewport in `map_view.json`, which logout does not clear either.
  - Tests: [`map_layers_store_test.dart`](../test/map_layers_store_test.dart), 6 tests, verified by
    removal. The home-screen wiring has no widget test, for the same reason as TB-19 (the map needs live
    tiles).
  - Privacy policy: `map_layers.json` holds no personal data. Mention it next to `map_view.json` at
    the TB-46 policy rewrite.
- **Shipped:** **v1.11.0+21**, archived `~/Releases/terenska-beleznica-1.11.0+21.aab` (signed with the upload key); **rolled out on the Play Closed testing track 2026-10-12** and checked on the A56 by the owner.

### TB-41 · Add *Sanirano* to the Ukrepanje options
`✨ Enhancement` · `P2` · `Done` (shipped v1.11.0+21 + narcis-vibed NV-419; rolled out on the Play Closed testing track 2026-10-12, confirmed on device) · Reporter: Matjaž · Updated: 2026-10-12
- **Want:** a new *Ukrepanje* value, *Sanirano*.
- **No DB change.** `TB_MOTNJE.UKREPANJE` is `VARCHAR2(50)` with no CHECK and no codebook table
  ([`disturbance_schema.sql`](../tools/ords/disturbance_schema.sql)).
- **Two hard-coded copies change together:** the phone dropdown
  ([`form_screen.dart`](../lib/screens/form_screen.dart) ~line 541) and narcis-vibed's `ACTION_TAKEN`
  (`web/src/lib/beleznica/types.ts`). The desktop editor tolerates an unknown value (it shows it as
  *obstoječa vrednost*), so deploy order is free — but ship both, or the desktop edit cannot set it.
- **Worth one sentence to Matjaž:** Ukrepanje is **single-select**, so a record cannot be both
  *Ustno opozorilo* and *Sanirano*. If that matters, *Sanirano* reads more as an outcome than an action.
- **Built 2026-10-12 (phone):** *Sanirano* sits before *Drugo* in the dropdown
  ([`form_screen.dart`](../lib/screens/form_screen.dart)).
  - Test in [`form_preview_flow_test.dart`](../test/form_preview_flow_test.dart): choose it, preview,
    save, and `actionTaken == 'Sanirano'`. Verified by removal.
  - **Web half: narcis-vibed NV-419, deployed 2026-10-12** (`5027a73`, BUILD_ID `LIv6970Z1fEzcot8f6qy7`).
    `ACTION_TAKEN` now has *Sanirano* before *Drugo*, so the desktop editor offers and saves it.
    Owner-accepted in the preview.
- **Reporter informed 2026-10-12** (mail to Matjaž, sent by Alexis): live on phone and desktop; Ukrepanje is
  single-select, so a record cannot be both *Ustno opozorilo* and *Sanirano*.
- **Shipped:** **v1.11.0+21**, archived `~/Releases/terenska-beleznica-1.11.0+21.aab` (signed with the upload key); **rolled out on the Play Closed testing track 2026-10-12** and checked on the A56 by the owner. Web half: narcis-vibed **NV-419**, deployed 2026-10-12.

### TB-42 · New field *Vplivi in posledice* (impacts and consequences)
`✨ Enhancement` · `P2` · `Done` (**v1.19.0+29 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-23**; server half narcis-vibed NV-615) · Reporter: Matjaž · Updated: 2026-11-23
- **Want:** a field directly under the šifrant in the form, with these options: (1) Splašene in
  vznemirjene živali · (2) Poškodovan habitat · (3) Poškodovana naravna vrednota · (4) Okrnjena krajina ·
  (5) Onesnaženje okolja · (6) Kršen varstveni režim · (7) Domnevna kršitev varstvenega režima ·
  (8) Posledice motenj drugo. The future export must be able to filter on it.
- **This touches every layer:**
  - schema (a junction table if multi-select) and ORDS GET/POST/PUT
  - `Disturbance`/`RemoteDisturbance`, the form, and the detail/preview
  - narcis-vibed: the detail view, the `zapis` edit handler, an export column and a filter facet
  - One ORDS deploy and one Flutter release — bundle with TB-43.
- **Questions for Matjaž:**
  - (a) One option or several? Recommend several, as chips: an off-lead dog can disturb animals *and*
    damage habitat.
  - (b) Required or optional? Recommend optional, so a quick entry stays quick.
  - If several are allowed, (6) and (7) exclude each other and the UI should enforce that. (8) needs
    no extra text field, because Opis covers it.
- **UX — keep the form the same length.** This field and TB-38's tick box both add to the form, and two
  existing controls do nothing useful:
  - The *Zakonska podlaga* dropdown is an always-empty placeholder (`items: const []`).
  - The create-time *Status obravnave* dropdown sets a value the back office now owns. That is the
    open question in TB-25/TB-32, and the cause of TB-2's "locks its own record" edge.
  - Proposal: remove both in the same release (needs the maintainer's yes).
- **Decided (owner, 2026-11-23), unblocking it:**
  - (a) several, as chips;
  - (b) optional;
  - (6)/(7) exclusive, enforced in the UI;
  - **both dead controls stay** (*Zakonska podlaga* and the create-time *Status obravnave*), so the form grew by one
    section.
- **Built 2026-11-23 (app, uncommitted until the owner's OK):**
  - The form: a *Vplivi in posledice* section of `FilterChip`s directly under the šifrant.
  - `Disturbance.impacts` and `RemoteDisturbance.impacts`. `toLocal` carries it, and so does the pull, which
    rebuilds every synced record from `toLocal`.
  - The wire key is `impacts`, sent only when non-empty. `DetailScreen` shows one pill per impact, the preview
    included.
  - The list lives in `kDisturbanceImpacts`, the exclusive pair in `kExclusiveImpacts`, the helpers in
    `lib/models/option_lists.dart`.
- **Server half:** narcis-vibed **NV-615**.
  - Schema v2 puts it in `motnja.vplivi text[]`; the old plan's ORDS change no longer applies, because the phone's
    server has been narcis-vibed since TB-46.
  - The web's detail, editor checkboxes, export column and summary tally, and a filter facet.
- **Tests:**
  - `test/vplivi_sredstva_test.dart`: order, the exclusive pair, the stores, the wire both ways.
  - `form_preview_flow_test.dart`: the pair and the saved order; nothing chosen saves none.
  - The negative control (`toLocal` without `impacts`) goes red.
  - The taller form pushed the description field and the *Karta* button below the test viewport's fold. The
    form-flow and location-picker harnesses now scroll each target fully into view before tapping (`_reveal`,
    `ensureVisible`).
  - **Narrow phone, large text** (320 dp, text scale 1.3) found two overflows on this change's path, both fixed:
    - `_Pill` in `detail_screen.dart`: the long impact pills. Its text is now `Flexible`, so it wraps.
    - The form's `_section` title Row: the new *Vplivi in posledice* title, and one existing title. The title is
      now `Flexible`.
  - Tests: the preview with the longest impacts, and `EndWalkSheet` with every mode ticked.
  - Already there before this change (the same probe on unchanged code): the *Ukrepanje*, *Zakonska podlaga* and
    *Status obravnave* dropdowns and the *Tipi motnje* tile header. They overflow at that size in the test font,
    which draws every glyph a full em wide. Whether they overflow on a real phone: `STATUS: UNKNOWN – REQUIRES
    CONFIRMATION`. Not changed here.
  - Suite **308 passed**; analyze adds nothing.
- **On the A56 (2026-11-23, owner, Play build v1.19.0+29):** the check in TB-43's rollout step 2 passed (two impacts with the exclusive pair, then both in
  the web's details). Never run on the emulator; see TB-43.
- **Open with Matjaž:** option (8)'s label is stored as written, *Posledice motenj drugo*. Confirm the wording before
  the first production record, since a later rename leaves the old string in stored data. **Asked by mail
  2026-11-23** (sent by the owner; it also covers the decisions and the drone note): **awaiting Matjaž's answer.** A
  rename changes `kDisturbanceImpacts` and narcis-vibed `MOTNJA_VPLIVI` together. `Done` does not close this question: a
  rename, if he asks for one, is a new item.
- **Shipped:** **v1.19.0+29**, archived `~/Releases/terenska-beleznica-1.19.0+29.aab` (signed with the upload key);
  **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-23**. No Data safety change.

### TB-43 · Means of transport for a patrol (*sredstvo obhoda*)
`✨ Enhancement` · `P2` · `Done` (**v1.19.0+29 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-23**; server half narcis-vibed NV-615) · Reporter: Matjaž · Updated: 2026-11-23
- **Want:** when ending an obhod, choose how it was done (peš, avto, kolo, čoln, konj, dron), more
  than one allowed. Filter and export by it later.
- **Shape:** a chip row in the existing end-walk sheet (`_EndWalkSheet`,
  [`home_screen.dart`](../lib/screens/home_screen.dart) ~line 1480, today *Ime* + *Opombe*). No new
  screen.
- **Wire:** a walk is POSTed once, at walk end, so the value rides on that POST. It needs one new
  `TB_OBHODI` column, returned by GET. The walks PUT stays name/notes-only, so the value is set once.
  Existing walks read as "unknown".
- **Display, filter and export:** shown on the walk detail. Filtering and export belong in
  narcis-vibed's export (Obhodi sheet) and its facets. Bundle the ORDS change with TB-42.
- **Recommendation:** required, one tap, **no preselection**. If it is optional, most walks will carry
  nothing and the filter Matjaž wants will be incomplete. A remembered default saves the tap, but is
  silently wrong whenever it is stale.
- *Dron:* the recorded track is the pilot's position, not the drone's. Say so in the reply.
- **Decided (owner, 2026-11-23):** the recommendation above — required, no preselection, several allowed.
- **Built 2026-11-23 (app, uncommitted until the owner's OK):**
  - `EndWalkSheet` (made public, with `EndWalkResult`, for its test) leads with a *Sredstvo obhoda* chip row.
    *Shrani* stays disabled until one is chosen, and the sheet scrolls when the keyboard is up.
  - `endWalk(transportModes:)`, `Walk.transportModes` and `RemoteWalk.transportModes` (`toLocal` carries it).
  - The wire key `transportModes` rides on the walk's only POST.
  - The walk detail shows *Sredstvo obhoda: …*. Walks from before read as not stated.
  - `endWalk` is the only path that saves a walk (checked: its only UI caller is the sheet), so "required" has no
    side door.
- **Server half:** narcis-vibed **NV-615**.
  - Schema v2 puts it in `obhod.sredstva_obhoda text[]`.
  - The walk detail on the web, an Obhodi export column, and a summary tally.
  - **A walk filter in the web is not built**: walks have no facet surface there yet; filed as narcis-vibed
    **NV-616**. The Excel column can be filtered meanwhile.
- **Tests:** `test/vplivi_sredstva_test.dart`.
  - The sheet: nothing preselected, *Shrani* disabled until a tap, disabled again after the last untick, and the
    result in list order.
  - The walk store and the wire both ways.
  - The negative control (*Shrani* always enabled) goes red.
- **Rollout order:**
  1. ~~narcis-vibed NV-615 live (schema v2 first, then the build)~~ — **done 2026-11-23**: v2 at 09:10:21 UTC, the
     restart at 09:12:57 UTC (narcis-vibed DEPLOYMENT, NV-615 record);
  2. ~~then the release carrying TB-42/43, with TB-61 in the same upload~~ — **done 2026-11-23**: v1.19.0+29 rolled out,
     confirmed by the owner. On the A56 (owner, 2026-11-23), **passed**: end a walk (nothing preselected, *Shrani*
     disabled until a tap), save a record with two impacts (the exclusive pair), then see both in the web's details.
  3. ~~**Owner decision once Play shows that build live:** raise narcis-vibed's `BELEZNICA_APP_MIN_BUILD` to its build
     number, or leave it off.~~ — **decided 2026-11-23 (owner): raised to 29.**
     - `BELEZNICA_APP_MIN_BUILD=29` appended to the box's `web/.env.local`; `narcis-vibed.service` restarted 12:28:15 UTC.
       Rollback: delete the line, restart. The copy of the file taken before was deleted after the check, since the file
       holds the app's secrets (narcis-vibed DEPLOYMENT §3.5b).
     - Checked through Caddy: `…/app/v1/walks` and `POST …/app/v1/prijava` answer 426 `update_required` (`minBuild`
       29) with no `X-App-Build` and with 28, and 401 with 29.
     - "Required" holds only for walks saved by the new build. The server accepts a walk without `transportModes`
       (it has to, for older builds), so a phone still on 1.18.0+28 keeps saving walks that read *ni navedeno*.
     - Raising the minimum shows older phones the blocking update screen (426); their unsent work stays queued on
       the phone (ARCHITECTURE §9.0).
     - narcis-vibed's rule is to raise it only after the build is live on Play (its DEPLOYMENT, the TB-46 minimum
       build). Off until 2026-11-23.
  A build released earlier would lose every walk's transport for good: the old server drops the key, and walks
  have no update call.
- **On the A56 (2026-11-23, owner, Play build v1.19.0+29):** rollout step 2's check passed. **Never run on the emulator:** since TB-58 an emulator run needs a local Račun NarcIS
  (`RACUN_ISSUER`, DEPLOYMENT §2), narcis-vibed redeeming its codes, and the owner's yes to Chrome's first-run terms.
  Both halves are pinned by contract tests instead: narcis-vibed p4 168/0, and this repo's wire tests.
- **Shipped:** **v1.19.0+29**, archived `~/Releases/terenska-beleznica-1.19.0+29.aab` (signed with the upload key);
  **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-23**. No Data safety change.

### TB-44 · Search the šifrant by its explanation (*pojasnilo*), not only by name
`✨ Enhancement` · `P3` · `Done` (shipped v1.11.0+21 + narcis-vibed NV-419; rolled out on the Play Closed testing track 2026-10-12, confirmed on device) · Reporter: Matjaž · Updated: 2026-10-12
- **⚠️ Matjaž's mail lists this as already done. It is not, in either app.**
  - Phone: TB-12 chose type + group name and explicitly left notes out
    ([`disturbance_type_search.dart`](../lib/data/disturbance_type_search.dart)).
  - Web: narcis-vibed's `TipiPicker` (`MotnjaDetail.tsx`) matches name, code and group. It displays the
    note but does not search it, and does not fold č/š/ž.
- **Fix:** on the phone, also match `type.note` in `searchDisturbanceTypes`, with a test (a one-line
  change). The web needs the same in `TipiPicker`.
- **Expectation to set:** only ~15 of 172 types carry an explanation today, so the gain is small until
  more are written. The phone codebook is hard-coded and kept in step with the seed by hand
  (ARCHITECTURE §8), so new explanations also need an app release.
- **Built 2026-10-12 (phone):** `searchDisturbanceTypes` also matches `type.note`, accent-folded like
  the rest ([`disturbance_type_search.dart`](../lib/data/disturbance_type_search.dart)).
  - Search results now show the note under the group name, as the browse view already did. A hit found
    only through its note would otherwise look unrelated.
  - Tests: a note-only match (*okostj* → Kadaver), folding (*zivalskih*), the widened every-hit
    invariant, and a widget test that the note is shown. Both new tests verified by removal.
  - **Web half: narcis-vibed NV-419, deployed 2026-10-12** (`5027a73`, BUILD_ID `LIv6970Z1fEzcot8f6qy7`).
    `TipiPicker` folds č/š/ž with the module's `fold` and matches the note; every row already shows the
    note after the name. Owner-accepted in the preview.
- **Reporter informed 2026-10-12** (mail to Matjaž, sent by Alexis): live on phone and desktop; only ~15 of
  172 types carry an explanation, and new ones need an app release (the phone codebook is hard-coded).
- **Shipped:** **v1.11.0+21**, archived `~/Releases/terenska-beleznica-1.11.0+21.aab` (signed with the upload key); **rolled out on the Play Closed testing track 2026-10-12** and checked on the A56 by the owner. Web half: narcis-vibed **NV-419**, deployed 2026-10-12.

### TB-45 · Logout silently discards unsynced records and walks
`🐞 Bug` · `P1` · `Done` (shipped v1.11.0+21; rolled out on the Play Closed testing track 2026-10-12, confirmed on device) · Reporter: Claude (found while planning the Postgres cutover, NV-259) · Updated: 2026-10-12
- **Problem:** *Odjava* on the Profil screen calls `state.logout()` straight away, with no confirmation
  ([`profile_screen.dart`](../lib/screens/profile_screen.dart) ~line 144). `AppState.logout()`
  ([`app_state.dart`](../lib/state/app_state.dart) ~line 148) then:
  - overwrites both local stores with empty lists (`_records = []`, `_walks = []`), **including rows
    still marked `pendingSync` or `pendingDelete`**;
  - stops and clears any active walk.
  So a record or walk captured offline and not yet synced is gone the moment the warden logs out. Its
  photo files stay on disk as orphans that nothing points at (the code comment says so), and a queued
  delete never reaches the server. Nothing warns the user.
- **Why the wipe exists, and why it must stay in some form:** it stops the next user on the same device
  from seeing the previous user's data (the cross-account bleed fixed 2026-05-22). The defect is not the
  wipe; it is wiping **unsent** work without asking.
- **Why P1 now:** the Postgres cutover (NV-259) makes every user log in again on the new backend. "Log
  out and back in" is the natural thing to try when sync looks stuck, and during the cutover window
  writes are deliberately held back, so queues will be longer than usual. **This fix must ship before
  the cutover**, in the release before it.
- **Contrast — the 401 path is already safe:** `_handleSyncException` drops only the token and the
  offline cache; queued records stay until the next online login. Only the explicit logout loses data.
- **Fix shape:**
  1. Before logging out, count pending work: `pendingSync`/`pendingDelete` records, `pendingSync`
     walks, and the active walk.
  2. If there is any and the device is online, run `syncAll` first and recount.
  3. If work is still pending, show a dialog that says what would be lost (*N zapisov, M obhodov še ni
     poslanih*). The default is *Prekliči*; a separate destructive action *Odjavi in zavrzi* remains,
     because handing a device to someone else sometimes needs it.
  4. No pending work: log out as today.
  Test with the booted-`AppState` harness (`record_delete_test.dart`). Per TB-35, verify the guard by
  removal.
- **Related edge — split out to [TB-48](#tb-48--after-a-rejected-session-a-different-user-can-send-the-previous-users-queued-records-as-their-own)**
  after the code confirmed it.
- **Built 2026-10-12 — client-only, no server change:**
  - `AppState.unsentWork` ([`app_state.dart`](../lib/state/app_state.dart)) breaks down the work the sync
    badge already counts:
    - `records` — `pendingSync`, or with a photo still uploading;
    - `deletes` — `pendingDelete`;
    - `walks` — `pendingSync`;
    - `activeWalk` — not in `_walks` yet, so the badge never counted it, but `logout()` discards it too.

    `records + deletes + walks == pendingPushCount` is asserted, so the dialog cannot disagree with the
    number the user has been looking at.
  - `AppState.sendUnsentBeforeLogout()` runs `syncAll` when there is something to send and the device can
    send it, then returns what is left.
  - [`LogoutTile`](../lib/widgets/logout_tile.dart) replaces the plain *Odjava* row:
    - it sends first, with the row disabled and *Pošiljam neposlane podatke…* shown, so a second tap
      cannot start a second flow;
    - it logs out directly if nothing is left;
    - otherwise `showUnsentWorkDialog` lists only the kinds actually pending, says they will be lost,
      and adds *Obhod pred odjavo zaključite* when a walk is recording.
    - *Prekliči* and a tap outside keep everything. *Odjavi in zavrzi* (filled, error colour) proceeds.
    - The dialog is `scrollable` for small screens with large text.
  - **Tests:** [`logout_guard_test.dart`](../test/logout_guard_test.dart), 11 of them. It uses a trimmed
    copy of the booted-`AppState` harness, with seedable walks and a mock server that lists what it
    accepted.
    - `logout()` itself is not called: it reaches the foreground-service and secure-storage plugins, so
      the tile gets a recording callback.
    - **Each guard was verified by removal** (TB-35's rule):
      - without the tile's dialog check, *Prekliči keeps it* and *a tap outside also keeps it* fail;
      - without the send-first `syncAll`, *online: sends the queue first* fails;
      - without `scrollable`, the 320 dp / 1.6× text test fails on overflow.
    - Suite **159/159**; `flutter analyze` at the documented 10 pre-existing info lints.
  - **Verified on device 2026-10-12** (owner, A56, v1.11.0+21): an offline record makes *Odjava* list
    *zapisi: 1*, and *Prekliči* keeps it.
- **Shipped:** **v1.11.0+21**, archived `~/Releases/terenska-beleznica-1.11.0+21.aab` (signed with the upload key); **rolled out on the Play Closed testing track 2026-10-12** and checked on the A56 by the owner.

### TB-46 · Move the app to the Postgres backend on the VPS (phone side of narcis-vibed NV-259)
`🔧 Chore` · `P1` · `Done` (**released 2026-10-15 08:44 local: `1.14.0 (24)` live on the closed track**, at the narcis-vibed NV-259 T0 cutover; ~~`Doing` (built 2026-10-13, P4 gate met and owner-accepted on an emulator; built into v1.14.0+24 2026-10-14, pending upload with managed publishing on, held until the T0 cutover)~~) · Reporter: Alexis (owner direction, 2026-10-12) · Updated: 2026-10-15
- **2026-10-15 — T0 done; the build is live.** narcis-vibed served the field-app API from Postgres from 06:10:41 UTC
  (`BELEZNICA_SOURCE=postgres`; Oracle `TB_*` frozen, assert 52/52, owner-accepted on production), and the owner pressed
  *Publish changes* in Play: `24 (1.14.0)` *Available to selected testers*, released 08:44. `BELEZNICA_APP_MIN_BUILD` is
  still unset (owner's call, narcis-vibed OPERATIONS §21.9 A3). The first updated phone (T0.10) is being watched from the
  server; details in narcis-vibed BACKLOG NV-259, 2026-10-15.
- **Decision (owner, 2026-10-12):** the field notebook's data leaves Oracle/ORDS for Postgres on the
  VPS **before** the server-side wishlist items (TB-36, 38, 39, 42, 43), so each is built once, on the
  new backend. The move is a **pure copy** — no new fields — and the map-layer swap is separate (TB-47).
- **Plan:** narcis-vibed
  [`project/NV-259-BELEZNICA-PLAN.md`](../../narcis-vibed/project/NV-259-BELEZNICA-PLAN.md). Its D1–D9
  are the owner's decisions. The ones that shape the phone are D1 (freeze, not overlap sync), D3 (the
  new API mirrors the ORDS wire contract), D4 (the vibed token) and D6 (the dataset-generation guard).
- **Decisions (owner, 2026-10-12):** D1–D8 as the plan recommends, recorded in its §4 table. D6 changed
  the phone's guard (below). **D9: ARSO agreed** (to the owner, 2026-10-12; no formal request needed). The
  privacy policy rewrite below is still owed before the cutover.
- **What the phone needs (D1/D3/D4/D6 decided):**
  - **Base URL** from `--dart-define`, default `https://narcis.alittis.com/api/beleznica/app/v1/`.
    Today it is hard-coded in `remote_api.dart` ~258/260 and `auth_service.dart` ~85.
  - **Auth:**
    - `Authorization: Bearer <vibed token>` replaces `X-Narcis-Auth`, and login goes to `prijava`.
    - The `not_authorized` reason is rendered as guidance, which closes TB-28.
    - An old stored TB token sends the user to login **without touching the queue**.
  - **The dataset-generation guard (D6).** `_mergeRemoteIntoLocal` deletes every synced local record the
    server does not list, so an incomplete migration or a server restore would wipe the phones' copies.
    - The list GETs send `X-Beleznica-Generation`. The phone persists the last value it saw. Oracle sends
      none, so the cutover counts as the first change.
    - On a value it has not seen, the phone **re-queues** (`pendingSync = true`) its own synced records
      and walks that the server does not list, instead of evicting them. The idempotent POST puts them
      back, photos included. "Own" is the existing `isAuthoredByCurrentUser` /
      `isWalkAuthoredByCurrentUser`. Other users' rows are evicted as today.
    - Then it stores the new value. Ordinary pulls are unchanged.
    - This **replaces the draft's one-time no-evict flag**, which only delayed the eviction by one pull
      and did not cover a restore.
    - To verify while building: that a synced walk keeps its points locally, so it can be re-POSTed.
    - Test: a restore on a scratch backend (new generation) is followed by the phone re-sending its own
      lost records, while a teammate's are evicted.
  - **The sync engine stays untouched** — the point of mirroring the wire contract. The existing
    `remote_api_test.dart` contract tests move to the new auth header and otherwise still apply.
- **Ordering constraints:**
  - **TB-45 ships first**, in the release before — testers will be told to log in again, and *Odjava*
    currently wipes unsent work.
  - This release is submitted with Play **managed publishing on**, approved, and **held** until the
    server cutover (plan §11).
  - Old builds are cut off server-side. Oracle writes are frozen with triggers, so they answer 500 and
    keep their queue. They must never answer 401, 404 or an empty 200 (plan D1).
- **Docs at ship time:**
  - ARCHITECTURE §2, §9, §9bis, §12, §13, §16;
  - DEPLOYMENT, OPERATIONS, and `STATE.json` `external_services` / `auth`;
  - the **privacy policy**. **Rewritten 2026-10-12, in two versions** (`Alittis/alittis.github.io`,
    GHP-3):
    - `main`: today's production. It replaced the policy dated 20 May 2026, which still described the
      pre-token login and missed the gallery picker, EXIF data, Nominatim, the GURS and GeoServer
      layers, deletion and the web review.
    - Branch `ghp-3-post-cutover-policy`: the Postgres version — the data on the Alittis VPS in
      Frankfurt, with the journal and backups in NarcIS (plan D9; ARSO agreed 2026-10-12). **At T0:**
      fill in its four `[DATUM PREHODA]` placeholders, re-check §2.1, §2.9 (§2.10 before GHP-4)
      and §3 against what was built, merge it to `main`, push.
    - Keep the two in step: a change to `main` before T0 is made on the branch too;
  - Play Data Safety, and PLAY_CLOSED_TEST.
- **Built 2026-10-13 (narcis-vibed NV-259 P4).** Server side, runbook and the gate's measurements: narcis-vibed
  OPERATIONS §21.8. Here:
  - **The wire** (ARCHITECTURE §9.0): `kBeleznicaApi` from `--dart-define=BELEZNICA_API`, default production, URLs built
    without a trailing slash (the host 308s one); `Authorization` replaces `X-Narcis-Auth`; login `POST prijava`, logout
    `POST odjava`. `fetchRecords`/`fetchWalks` return `RemoteList` with the generation.
  - **The token** under `narcis_vibed_token`; the ORDS-era `narcis_auth_token` is deleted on start, the queue untouched.
  - **TB-28 half 2:** the server's `reason` (`not_authorized`, `no_org`) picks the hint; a wrong password gets none.
  - **The generation guard** (ARCHITECTURE §13): only on a generation not merged yet, own unlisted records and walks are
    re-queued and own photos the server lost go back with them (owner, 2026-10-13, on a surviving record too); stored only
    once both lists merged. *To verify while building* — a synced walk keeps its points locally: yes, `copyWith` keeps them
    and the merge preserves `local.points`; a walk without local points is re-sent without them, so its records can link.
  - **Minimum build (owner, 2026-10-13):** `X-App-Build` = `kAppBuild` (`lib/app_version.dart`, held equal to pubspec by a
    test); 426 → `UpdateRequiredScreen` at the root, sync stopped, session and queue kept.
  - **Debug builds** may reach a scratch backend over HTTP (`src/debug` network config only).
  - **Tests:** suite **228/228** (204 before; +24); `flutter analyze` at the documented 10 infos. New:
    `dataset_generation_test.dart` (8, the real `AppState` against a stateful fake server), `app_version_test.dart`, and
    field-API cases in `remote_api_test` / `auth_service_test` / `login_access_hint_test`. **Checked by removal:** no
    re-queue → 2 red; the generation stored after the walks alone → 3 red; the surviving record's photo not re-sent → 1
    red; 426 not stopping sync → 1 red.
  - **Gate on an Android emulator** (debug build `si.terenska.beleznica.dev`) against narcis-vibed's scratch copy: queue
    drained; first pull under a new generation evicted 0 of 1,373; after a restore, the own lost record came back with a
    byte-identical photo and a colleague's was evicted; 426 → the update screen. **Owner-accepted 2026-10-13.**
  - **Found:** TB-55 (a record on a discarded walk can never be sent).
- **Before the release:** bump pubspec **and `kAppBuild`** — **to `1.14.0+24` / `24`**: the `1.13.0+23` AAB (2026-10-13 10:33) predates this item (narcis-vibed NV-259, 2026-10-14); `+23` was released 2026-10-14 (owner), so `+24` may now be uploaded. Build per `flutter-release`; submit with managed publishing on,
  held until T0 (plan §11). Leave narcis-vibed's `BELEZNICA_APP_MIN_BUILD` unset at T0.
- **Shipped:** — built into **v1.14.0+24** (2026-10-14, archived `~/Releases/terenska-beleznica-1.14.0+24.aab`, signed with the upload key; release notes PLAY_CLOSED_TEST §3.3); ~~**not yet uploaded**~~ **uploaded 2026-10-14, managed publishing on; review passed the same day** (owner) — held under *Changes ready to publish*. Publish only at T0 step 9 (narcis-vibed OPERATIONS §21.9). **Upgrade path proven 2026-10-14** (narcis-vibed B14): a queue made in 1.10.1 and in 1.13.0 survives the in-place update and drains after the forced re-login; walks not covered. Flips to `Done` when the release is live after T0.

### TB-47 · Read the Območja layers from the VPS instead of the NarcIS GeoServer
`✨ Enhancement` · `P2` · `Done` (shipped v1.15.0+25; rolled out on the Play Closed testing track, confirmed by the owner 2026-11-05) · Reporter: Alexis (owner direction, 2026-10-12) · Updated: 2026-11-05
- **Want:** drop the dependence on `narcis.gov.si/ows` (ARCHITECTURE §10.2) and draw the protected-area
  layers from the data narcis-vibed already holds in Postgres. The web serves them as a static vector
  tileset (`zos.pmtiles` via `/api/layers/zos-tiles`, NV-400) with legends and facets. Once TB-46 puts
  the app's data on the VPS anyway, §10.2's reason for avoiding that host no longer holds.
- **Deliberately separate from the data cutover.** A failed data move can lose records; a failed layer
  swap can only make the map look wrong. In one release, a problem is harder to pin down and roll back,
  and GeoServer is not causing trouble today.
  - **2026-11-04: it is now.** `narcis.gov.si` has refused connections since ≈17:27 UTC 2026-10-29
    (VPS-56; refused on 80 and 443 from the Mac again 2026-11-04). The app still reads all five
    sublayers from `narcis.gov.si/ows/ows` (`basemap.dart` `_narcisOwsBase`, `obmocja_store.dart`
    `_owsBase`), so Območja draws nothing (no tile error handling) and a tap shows the network-error
    snackbar. Operator expects NarcIS back early on 2026-11-06.
- **What has to change on the phone:**
  - **Rendering:** WMS raster tiles become vector tiles drawn on the device.
  - **Styling:** replace `zosSymbol`'s SLD mirror with the web's legend.
  - **Tap-to-identify:** GetFeatureInfo is replaced by a lookup on the VPS (the web has
    `/api/layers/detail/[id]` and `/api/zos/obmocje/[id]`).
- **Spike first:**
  - **The map library.** The app is on `flutter_map` **6.2.1**. Check which vector-tile / PMTiles plugin
    exists for it, and whether the swap forces an upgrade to a current major (breaking changes across
    every map screen).
  - **Performance.** Does an A56 draw the dense layers smoothly? NVJ has ~14.7k points.
- **Spike, part 1 (2026-11-04).** Throwaway worktree, nothing committed; the harness and screenshots are
  local-only in `misc/tb47-spike/`.
  - **Library — answered.** No vector-tile plugin supports `flutter_map` 6; the swap forces a major.
    - What resolves today: `flutter_map` **8.3.2** + `vector_map_tiles` **9.0.0-beta.9** +
      `vector_map_tiles_pmtiles` **1.5.2** (`pmtiles` 1.3.0, `vector_tile_renderer` 6.1.0). The 9.x line
      is still beta (latest beta.13). It is held at beta.9 because `pmtiles` 1.3.0 pins `latlong2`
      ^0.9 and beta.10+ need ^0.10.1. Lock side effects: `archive` 4.0.9→3.6.1 and `image`
      4.8.0→4.3.0 (downgrades), plus new `sembast`, `idb_shim` and others.
    - Stable alternative, **untested**: `vector_map_tiles_pmtiles` 1.5.0 → `vector_map_tiles` ^8.0.0
      (stable, 2 years old) → `flutter_map` ^7.0.2.
    - Upgrade cost 6.2.1 → 8.3.2: `flutter analyze` 10 → 12 issues, no errors. The 2 new ones are
      `position.center` now non-null (`home_screen.dart` `onPositionChanged`). Unit tests were not run
      under 8, and the four map screens (home, location picker, walk detail, basemap) were not exercised.
  - **Tileset (VPS).** `/api/layers/zos-tiles` is public: 32.5 MB PMTiles v3, gzip MVT, z5–15, tippecanoe
    2.53.0.
    - Six source-layers `n2k zo epo nv nvj mvo` (`mvo` is not in the app today). Points and polygons
      share a layer (no `_PLG`/`_PNT` split).
    - Tile fields are only `IME_OBM`, `KODA_OBM`, `TIP_ZOS` and the class fields (`_cls`,
      `N2K_*`, `NV_*`, `ZO_*`).
    - Built with `--drop-rate=1 --no-feature-limit --no-tile-size-limit`, so **every feature is in every
      zoom**: z5/z6 tiles are ~1.3 MB with ~20k features (all 14,695 NVJ points), z7 up to 1.1 MB/16k,
      z8 up to 700 kB/10k.
    - Low zooms also hold axis-aligned square polygons (NV: 554 at z5, 76 at z7, 16 at z8), which draw as
      squares on the phone. Probably tippecanoe's tiny-polygon reduction; whether the web shows them:
      `STATUS: UNKNOWN – REQUIRES CONFIRMATION`.
    - The route sends a strong ETag, but Dart `pmtiles` 1.3.0 checks neither ETag nor Content-Range
      (`HttpAt`). An archive held open across a web *Objavi* would read the new file at the old offsets
      until reopened.
  - **Prototype on the emulator.**
    - **Polygons:** fills and outlines of all six layers draw over OSM, in both raster and vector
      layer modes.
    - **Points:** sprite icons did not draw here. Solved in part 3 below; the "still draws nothing"
      was stale cached tiles.
    - **Identify from the tile data works.** Decode the z15 tile under the tap, then point-in-polygon
      for areas and 50 m for points. At Cerknica that gave 9 hits across all six layers, with names
      and classes.
    - The MVT feature id is `NARCIS_ZOS.ID`: `/api/layers/detail/401` returned 200 with
      `x-zos-vir: register` (Postgres; it answers while NarcIS is down).
    - Two identify costs vs GetFeatureInfo: the z15 tile buffer is narrower than 50 m, so taps near a
      tile edge must also read the neighbouring tiles; and the detail attributes (`OPIS`, `POV_HA`, …)
      need one detail call per area.
    - `vector_map_tiles` logs unhandled `Cancelled` exceptions when panning cancels tile jobs
      (`caches_tile_provider.dart:63`). That is log noise, not a crash.
    - **Network** (pure Dart on the Mac): archive open 191 ms; tile fetch p50 38 ms, p90 110 ms;
      z5 tile decode 75–117 ms.
  - **Performance on the emulator — not answered.** It fell back to software GL (host memory
    pressure), so its frame times mean nothing: the basemap alone managed ~10 frames in 15 s.
- **Spike, part 2 (2026-11-04): A56 run — areas answered.** Galaxy A56 (SM-A566B, Android 16, ~120 Hz).
  Profile build of the harness as a separate app (`si.terenska.beleznica.spike`), uninstalled
  afterwards. The phone's Play app and its old `Beležnica dev` (1.4.0-dev, 74 records + 22 walks, all
  synced) were not touched. Raw lines are local-only in `misc/tb47-spike/a56-results.txt`.
  - **Scripted camera tour,** 17.5 s per phase from the z6.5 overview through Kras, Cerknica,
    Ljubljana and TNP. At ~120 Hz the frame budget is 8.3 ms.
    | phase | frames | p90 frame | over 16.7 ms | worst |
    |---|---|---|---|---|
    | OSM only | 2088 | 6.5 ms | 0.0 % | 15 ms |
    | overlay, raster mode, cold (301 tiles, 7.9 MB) | 1918 | 8.8 ms | 2.6 % | 89 ms |
    | overlay, raster mode, warm | 2005 | 6.8 ms | 1.0 % | 29 ms |
    | overlay, vector mode, warm | 1069 | 52.1 ms | 63 % | 136 ms |
    - **Raster mode** (the library default) is smooth; **vector mode is not usable.**
  - **Time to overlay, cold** (app data cleared): switching the overlay on at the z7 overview fetches
    2 tiles (1.5 MB, 328 ms average). The whole of Slovenia is drawn by the first screenshot after
    the switch, at +1.6 s.
  - **Identify on the A56:** 106 ms per tap (z15 tile fetch, decode and hit test), versus a WMS
    GetFeatureInfo round trip today.
  - **Not covered here:** points (no icons in this run); measured in part 3.
  - **File cache:** with `fileCacheTtl: Duration.zero`, a relaunch still drew the z7 tiles without
    calling the provider, from the disk cache of the previous run. Cause and fix: part 3.
  - **Low-zoom density is a readability issue, not a speed one:** at z7, all layers on, Slovenia is a
    solid blanket of NV outlines, and with points on (part 3) the caves turn it white. A per-layer
    `minzoom` and smaller icons in the phone theme can fix that without a lighter tileset.
- **Spike, part 3 (2026-11-04): points — solved and measured.**
  - **Two library quirks hid the icons.** A Mac-side `flutter test` (local-only:
    `misc/tb47-spike/tb47_icons_test.dart`) rendered a real Kras z12 tile through `vector_tile_renderer`
    directly. The icons drew there, with and without a `geometry-type == Point` filter:
    1. **An icon-only `symbol` layer needs a `paint` block** (e.g. `{"text-color": "#000000"}`).
       Without one the theme reader drops the layer ("layer has no paint").
    2. **vector_map_tiles caches rendered raster tiles on disk, keyed by theme `id` + `metadata.version`**
       (`StorageImageCache`), not by the style's content. Defaults are `default` / `none`, so every
       style change kept serving old images. The emulator's second try showed the first try's
       icon-less tiles.
       - TTL is enforced only by a periodic `applyConstraints()` sweep, never on read. That is why
         `fileCacheTtl: Duration.zero` did not stop the reuse.
       - **For the app:** set the theme `id` and bump `metadata.version` with every style change, and
         clear the cache when the tileset changes (web *Objavi*, see the ETag note in part 1).
    - No `circle` layer is needed: one dot sprite per layer colour, drawn by a runtime atlas, works.
  - **A56 with all points on** (14.7k caves plus ZO/EPO/NV points; raw lines local-only in
    `misc/tb47-spike/a56-results-points.txt`):
    | phase | p90 frame | over 16.7 ms | worst |
    |---|---|---|---|
    | overlay + points, raster mode, cold (302 tiles, 7.9 MB) | 8.9 ms | 2.9 % | 104 ms |
    | overlay + points, raster mode, warm | 6.8 ms | 0.6 % | 30 ms |
    | overlay + points, vector mode, warm | 52.3 ms | 65 % | 179 ms |
    - Points cost almost nothing in raster mode: cold p90 8.9 ms vs 8.8 ms without points.
    - **Time to overlay, cold, with points:** the whole z7 overview is drawn by +1.6 s, as without
      points.
    - Identify: 84–137 ms per tap.
- **Spike conclusion.** Every spike question has an answer, and nothing found blocks the swap.
  - **Library:** the swap forces a `flutter_map` major. 8.x compiles clean against the app.
  - **Performance:** areas plus every point draw smoothly on the A56 in raster mode.
  - **Identify:** works from the tile data, with details from the VPS register.
  - **Work the build carries:**
    - The point/class styling from the web's legend, with a `minzoom` for the caves.
    - The theme cache key.
    - An archive and cache refresh on ETag change.
    - Neighbouring tiles for identify near a tile edge.
    - The `mvo` layer is new to the app.
- **Option noted, not tried:** download the 32.5 MB archive once and read it with
  `PmTilesArchive.fromFile`, so the layer works offline in the field. WMS never could; it needs an
  ETag-based refresh.
- **The web's styles on the phone (2026-11-04, owner question) — yes, proven on the Mac.**
  - **Where they live:** the web has no style file. `zosLayerSpecs()` in narcis-vibed
    `web/src/components/MapLibreMap.tsx` builds the MapLibre layers in code from the `lib/map/zos.ts`
    tables (`ZOS_LAYERS`, `ZO_CLASSES`, `MVO_CLASSES`, `NV_POLY`, `EPO_POLY`, `N2K_STYLE`), keyed on
    the `_cls` the tiles already carry. Its icons (`tri-drzavni`, `tri-lokalni`, `cave-red`,
    `cave-yellow`, `pov-hatch-*`) are drawn on a canvas at runtime (`IMAGE_MAKERS`).
  - **What carries over to `vector_tile_renderer` 6.1.0 unchanged:** `fill`, `line`, `symbol`, `match`
    on `_cls`, `geometry-type`, `rgba()` colours, the layer order, the icon names.
  - **What does not:**
    - `circle` layers (N2k, ZO and MVO points) — there is no circle type. They become `symbol`
      layers with one circle sprite per class colour, drawn to the same radius, colour and stroke.
    - The N2k POV `fill-pattern` hatch (NV-438) — there is no pattern support; POV draws as its
      outline only.
    - The light/dark `tone` variants map onto the phone's OSM/Esri basemaps.
  - **Proof:** a line-by-line port of `zosLayerSpecs` (light tone) rendered over 3×3 blocks of real
    tiles (Cerknica z12, Kras z13, TNP z11). Every layer parsed; the web's class colours, triangles and
    cave domes all draw. Local-only: `misc/tb47-spike/tb47_webstyle_test.dart`,
    `webstyle-*.png`.
  - **Two ways to get them onto the phone:**
    - **(a) Port in the app:** Dart constants mirroring `zos.ts`. No cross-repo work, but it drifts as
      soon as the web changes a class or colour, exactly like today's `zosSymbol` SLD mirror.
    - **(b) Served from the VPS:** narcis-vibed emits its style as JSON (the `zosLayerSpecs` output
      plus the class labels for the legend) and its icons as a sprite sheet, next to `zos.pmtiles`.
      The phone loads both, turns `circle` into sprite symbols and drops the hatch at load time. Its
      `metadata.version` doubles as the theme cache key (contract below).
  - **Decision (owner, 2026-11-04): (b), served from the VPS.**
- **Style contract for (b): what the phone needs from narcis-vibed.** Checked against narcis-vibed
  `12473a11`. The NV item, route names and implementation are narcis-vibed's call.
  - **Style:** `GET /api/layers/zos-style?tone=light|dark`, a MapLibre style v8 JSON. Public, strong
    ETag, `cache-control: public, max-age=0`, as `/api/layers/zos-tiles`.
    - `layers`: `zosLayerSpecs(def, tone)` for the six `ZOS_LAYERS`, in that order, from the same
      function the web map uses. It sits in the client component `MapLibreMap.tsx` today, so it has to
      move to a shared module.
    - One vector source `zos` (the PMTiles URL), each layer's `source-layer` = its slug, as the web's
      tiles mode does.
    - Layers visible: the web specs start `visibility: none`, and `vector_tile_renderer` drops those.
    - The fill/line geometry filters baked in: the web adds `POLY_FILTER` / `NON_PT_FILTER` later
      (`syncFilters`), not in the specs.
    - Without the NV-op, highlight and legend-filter layers.
    - `id` = `zos-<tone>`; `metadata.version` changes whenever the style, the sprite or the tileset
      changes (e.g. a hash of the three). It is the phone's raster-cache key (part 3) and its signal
      to reopen the archive (part 1).
    - `metadata["narcis:legend"]`: per slug, the class rows `{key, label, color}` from `zos.ts`, for
      the swatches in the phone's Območje sheet.
  - **Sprite:** MapLibre sprite JSON + PNG at pixelRatio 2: `tri-drzavni`, `tri-lokalni`, `cave-red`,
    `cave-yellow`, `pov-hatch-light|dark`, from the same drawing code as `IMAGE_MAKERS`. Those draw
    with `document.createElement("canvas")` (browser-only), so the route needs a server-side raster.
  - **Tones:** the phone's OSM basemap takes `light`, its Esri satellite `dark` (the web's Satelit is
    dark-toned too).
  - **The phone's load step (TB-47 build):** `circle` → `symbol` with generated circle sprites; drops
    the `fill-pattern` layer (POV keeps its outline); adds a `paint` block to the icon-only symbols
    (re-checked 2026-11-04: an icon layer without one draws 0 px); keeps the last style and sprite on
    disk, so the layer still draws offline from cached tiles; swatches from the legend block, replacing
    `zosSymbol`'s SLD mirror.
  - **Drift guard (owner, 2026-11-04).** The renderer skips what it cannot draw without an error (an
    unknown layer type only logs a warning, off by default, and the layer is dropped:
    `theme_reader.dart:66`), so a later web style change could vanish on the phone unnoticed.
    - **narcis-vibed:** a verify check that fails when the served style goes beyond a declared phone
      subset (layer types, paint/layout keys, expression operators), with `circle` and the POV
      `fill-pattern` as named exceptions. Added to the narcis-vibed session's scope.
    - **Phone (TB-47 build):** a test that loads the live style into `vector_tile_renderer` and fails
      on any warning. This also catches the narcis-vibed subset going stale after a renderer upgrade.
- **Owner's calls (2026-11-04):** go with the swap; the beta `vector_map_tiles` 9.x + `flutter_map` 8
  line (the one measured here).
- **narcis-vibed: NV-546 — live on `narcis.alittis.com` 2026-11-04** (`3e9538e` at 15:29 UTC, version
  fix `dab16a8` at 16:00 UTC). Probed from the Mac 2026-11-04: both tones 200 with a strong ETag, 19
  layers each, sprite JSON and PNG 200, a bad tone 400.
  - `GET /api/layers/zos-style?tone=light|dark` (default light, anything else 400): 19 layers, source
    `zos` = `pmtiles://<origin>/api/layers/zos-tiles`, `sprite` = `<origin>/api/layers/zos-sprite/sprite`.
    `metadata["narcis:legend"]` rows carry `key` = `_cls`, `null` for single-class epo/nvj.
  - `GET /api/layers/zos-sprite/sprite@2x.json|png`: 162×32 sheet at pixelRatio 2, drawn server-side
    by `@napi-rs/canvas` from the same code the web map draws with.
  - `metadata.version`: the first 12 hex digits of a sha256 over the style (without URLs and version),
    the sprite and the tileset's **content** hash (`dab16a8`). It was the ETag at first, but the nightly
    republish (pipeline step 15) renames a byte-identical file into place, which would have changed the
    version, and so dropped the phone's tile cache, every night. Now it changes exactly when the file's
    bytes change. Live 2026-11-04: light `106b1f98a980`, dark `64de1082b87f`.
  - **For the TB-47 build:** an archive held open across a publish that does change the bytes still
    reads the new file at old offsets until the phone sees the new version. So re-check the style (a
    304 when unchanged) on app resume and whenever tile decoding fails.
  - Both public, strong ETag, `max-age=0`, 304 on If-None-Match.
  - Drift guard: `web/scripts/verify-zos-style-phone.ts` (one `PHONE` table read from
    `vector_tile_renderer` 6.1.0). It also allows `icon-allow-overlap` / `icon-ignore-placement`, at
    `true` only (the renderer ignores both and draws every icon). Re-run from this session 2026-11-04:
    22 passed, 0 failed.
- **Absorbs TB-37** (natural monuments): the web's ZO *Vrsta* facet (NV-84) already separates them, so
  if this lands within weeks, TB-37 should not be built on GeoServer first.
- **Stays external either way:** GURS parcels (WMS), the OSM and Esri basemaps.
- **Build (2026-11-04) — in the code, not released.** ARCHITECTURE §10.2, OPERATIONS §13, STATE.json
  `external_services`.
  - **Libraries:** `flutter_map` 6.2.1 → 8.3.2 (one fix: `position.center` is non-null now), plus
    `vector_map_tiles` 9.0.0-beta.9 (exact pin), `vector_map_tiles_pmtiles` 1.5.2, `pmtiles` 1.3.0,
    `vector_tile_renderer` 6.1.0, `vector_tile` 2.0.1. The suite passed unchanged under `flutter_map` 8
    (228/228) before any layer work.
  - **What changed:**
    - `obmocjaWmsLayers` and GetFeatureInfo are gone.
    - `ZosOverlay` (`lib/widgets/zos_layer.dart`) draws the six layers from the served style:
      `ZosStyleStore` loads it, `zosRenderStyle` converts it, `zosSpriteStyle` builds the atlas.
    - `ObmocjaStore.identify` reads the z15 tiles and the VPS detail.
    - The sheet's swatches come from the served legend.
    - `ZosKind.mvo` is new, so it has a picker row and a remembered choice.
  - **Found on the A56: a grid of lines at z16+.**
    - Cause: `vector_map_tiles`' raster-mode over-zoom clips the z15 tile exactly at each deeper
      tile's edge, with no buffer (`vector_tile_loading_cache.dart` `_createTile`). The outline layers
      then draw that cut, a 3 px line along every tile edge. Unchanged in beta.13 (source read).
    - Fix: the provider serves z16–18 itself. `zosOverzoomTile` scales the z15 ancestor without
      cutting anything, and the canvas trims it. A pixel profile at z18 shows the seams gone.
  - **Dropped with GeoServer:**
    - The ZO *Predpis* row (`CITAT` is not in the VPS detail).
    - NV *OP* outline-only areas (the web style draws NV areas alike).
  - **Verified 2026-11-04:**
    - Tests: suite 256 passed + 1 skipped (the live-style guard; it passes with `ZOS_LIVE=1`).
      `flutter analyze` is at the 10 info lints that were there before.
    - On the A56, a profile build of a login-free harness running the same code. The real login
      needs ORDS, which is down.
      - All six layers draw in both tones, with no renderer warning.
      - The picker shows six rows.
      - Identify at Cerknica: 9 areas in 677 ms cold, swatches from the legend, and the POV detail
        from the register.
      - z18 draws without seams.
      - The harness was uninstalled afterwards.
  - **Verified on the real app, 2026-11-05** (NarcIS back; profile build of `d082939` on the A56,
    logged in by the owner, `Beležnica dev`; no record created, *Za pošiljanje* stayed 0):
    - Home map at Cerknica: Natura 2000 by default, then all six layers through the picker (six
      rows); identify listed 7 areas with legend swatches.
    - Satellite switch → `[zos] dark style 64de1082b87f on`. After a force-stop and restart: the
      satellite basemap, the dark style and all six layers, `mvo` included, came back.
    - `flutter_map` 8 on the other screens: the location picker (*Karta* in the form) draws and pans;
      the walk-detail map (Kolpa) fits the track with its records over OSM.
    - The style versions were unchanged after the night's republish (light `106b1f98a980`, dark
      `64de1082b87f`), so NV-546's content-hash version holds and phones keep their tile cache.
  - **Not verified:**
    - The re-check on resume. It is wired in `didChangeAppLifecycleState`, but an unchanged style is
      a silent 304, so the device run cannot show it.
  - **Release size (v1.15.0+25 vs v1.14.0+24):** AAB 45.9 → 47.1 MB; arm64 `libapp.so` 7.14 → 8.06 MB
    uncompressed, `libflutter.so` unchanged. The 82–105 MB profile APKs were three-ABI profile builds,
    not the download.
- **At release:** the privacy policy (`~/Developer/alittis.github.io/terenska-beleznica/privacy/index.html`,
  `main`; the post-cutover version is live there, GHP-3 Done) still describes the GeoServer in §2.6.
  The edit is due at rollout, not before, because v1.14.0 still reads the GeoServer:
  - The *Sloj Območja* bullet: the layers come from the Terenska beležnica server
    (`narcis.alittis.com`), prepared there from NarcIS (ARSO) data. The app downloads that layer's
    tiles; a tap reads the tile under the tapped point and asks for each area's details by its id.
    **It no longer sends the tapped point's coordinates anywhere.**
  - The paragraph after it: drop *"tapnjeno točko"* from what providers receive. Only Nominatim
    still gets user input (the search text).
  - Bump the policy's last-change date, and `privacy_policy_last_change` in STATE.json.
  - Play Data safety: no change. No new data type is collected, and the only new host is the app's
    own server.
  - **Done 2026-11-05 (alittis.github.io GHP-5).** The paragraph after the bullet now lists *oznake
    prepoznanih območij* where it said *tapnjeno točko*: the detail request names the area by its
    id, so the server learns which area was tapped, though not the point.
- **Shipped:** — **v1.15.0+25** (2026-11-05, archived `~/Releases/terenska-beleznica-1.15.0+25.aab`,
  signed with the upload key). Uploaded, reviewed and released on the Play Closed testing track
  2026-11-05; the owner confirmed it is offered as an update on phones. Release notes in
  PLAY_CLOSED_TEST §3.3.

### TB-48 · After a rejected session, a different user can send the previous user's queued records as their own
`🐞 Bug` · `P2` · `Done` (shipped v1.12.0+22; rolled out on the Play Closed testing track, confirmed 2026-10-13) · Reporter: Claude (split from TB-45, 2026-10-12) · Updated: 2026-10-13
- **Problem (confirmed by reading the code, not reproduced on a device):** a sync 401 drops the token
  but deliberately keeps the queue (`_handleSyncException`), so a cold start lands on the login screen
  with the previous user's records still in the local store. Then:
  1. `AppState.init()` loads that store before anyone has logged in.
  2. `login()` sets `_currentUser` from whoever logs in, and never compares it with the owner of the
     queued work.
  3. `login()` then calls `syncAll`, which POSTs every `pendingSync` record with the new user's token.
  4. The server stamps `ustvarjen_od` from the caller, so **user A's records are filed as user B's**.
     The pull's eviction also drops A's synced rows from B's view if their orgs differ.
- **Why P2, not P1:** it needs a shared device, a rejected session and a different person logging in,
  in that order. It misattributes rather than loses data, and the Postgres cutover does not make it more
  likely (the cutover re-login is the same person).
- **Fix shape (to decide):** remember the account that owns the local store. If `login()` sees a
  different account while unsent work exists, do not sync. Ask instead:
  - log back in as the owner to send it; or
  - discard it — the TB-45 dialog, worded for this case.
- **Decided (owner, 2026-10-12):** ask, naming the owner's e-mail, with *Prekliči* and *Zavrzi in
  nadaljuj*. Rejected: hiding the e-mail (the new user would not know whom to ask), and refusing the
  login with no discard (the device is unusable until the owner turns up).
- **Fixed (2026-10-12):**
  - **No new stored state.** Every record and walk has been stamped `createdBy` at creation since the
    first release, so the owner of unsent work is read from the queue itself. `_unsentOwnerOtherThan`
    covers exactly what `unsentWork` counts: unsent records, photo uploads, deletes, walks and a walk
    still recording.
  - **`login()`** asks a `confirmDiscard` callback after the credentials check, before it takes over the
    session. `LoginScreen` answers with `showForeignUnsentDialog`.
  - **Refusing undoes the login.** `AuthService.login` has already stored the new user's token and
    offline credentials by then, and left in place the next cold start would restore that user over the
    queue. So the token is revoked and `clearCache()` runs. No callback counts as a refusal.
  - **Discarding** runs `_discardLocalData()`, the wipe `logout()` now shares, then completes the login.
  - **`init()`** refuses to restore a stored session that does not own the queue, which covers the app
    being killed while the dialog is open.
- **Verified:** `test/login_owner_guard_test.dart` (8 tests, the real `login()` and `init()` against fake
  auth, stores and server):
  - the owner logging back in, with different case, is not asked and the queue is sent with their token;
  - a different account is asked, with the owner and the counts; *Prekliči* sends nothing, keeps the
    queue, revokes the new token and clears its stored session;
  - with no callback the login is refused;
  - *Zavrzi in nadaljuj* empties both stores and the photo files and sends nothing of the old queue;
  - nothing unsent means no question;
  - a cold start with a foreign stored session restores nothing and sends nothing;
  - the dialog's two answers.
- **Checked by removal:** without the owner check in `login()` three tests fail; without the cancel's
  revoke and `clearCache()` the *Prekliči* test fails; without the `init()` check the cold-start test
  fails. Full suite 190/190; `flutter analyze` at the documented 10 info lints.
- **Not covered:** a row with no `createdBy` is not attributed to anyone. Every build has stamped it, so
  none should exist.
- **Still to check on a device:** the dialog, by forcing a 401 for one account (the operator revoke in
  ARCHITECTURE §12bis) and logging in as another.
- **Shipped:** **v1.12.0+22**, archived `~/Releases/terenska-beleznica-1.12.0+22.aab` (signed with the upload key); **rolled out on the Play Closed testing track**, confirmed by the owner 2026-10-13.

### TB-49 · Photo files stay on the device after logout
`🐞 Bug` · `P3` · `Done` (shipped v1.12.0+22; rolled out on the Play Closed testing track, confirmed 2026-10-13) · Reporter: Claude (found while rewriting the privacy policy, 2026-10-12) · Updated: 2026-10-13
- **Problem:** `AppState.logout()` empties the record and walk stores, but leaves every file under
  `<docs>/disturbance_photos/` on disk. The code says so (*"Photo files … become orphans … sweeping them
  is a follow-up"*). The files are in app-private storage and nothing in the app points at them any
  more, so the next user cannot see them. But they stay on the device until the app is uninstalled.
- **Why it matters:** the privacy policy (2026-10-12) now has to say *"ob odjavi se fotografije trenutno
  ne izbrišejo"*. A logout that removed them would let it say that logout clears the device.
- **Fix shape:** after the TB-45 dialog has confirmed the discard, delete the whole
  `disturbance_photos/` directory in `logout()`, next to the store saves. Then update policy §2.3, §5
  and §8, which say the photos survive a logout (both versions, GHP-3).
- **Fixed (2026-10-12):** `PhotoStorage.deleteAll()` removes the whole photo root, own and teammates'
  photos alike. `logout()` calls it after the two store saves; `logout()` runs only after the TB-45
  dialog, so unsent photos are deleted only once the user has confirmed discarding them. The next
  photo recreates the folder (`_recordDir` creates it recursively).
- **Verified:** `test/logout_photos_test.dart` runs the real `logout()`, with the foreground-task
  channel and the auth cache faked, and checks that both photo files and the root are gone. **Checked
  by removal:** without the `deleteAll()` call the test fails (*Expected false, Actual true*). Full
  suite 178/178; `flutter analyze` at the documented 10 info lints.
- **At release:** in both policy versions (GHP-3), §2.3, §5 and §8 must say that logout deletes the
  photos. Change the live one only once the release has rolled out: until then testers still run
  builds that keep them. **Done 2026-10-13** after the rollout, on both versions (alittis.github.io
  `4a52e51` on `main`, live; `0bbcab6` on the post-cutover branch).
- **Shipped:** **v1.12.0+22**, archived `~/Releases/terenska-beleznica-1.12.0+22.aab` (signed with the upload key); **rolled out on the Play Closed testing track**, confirmed by the owner 2026-10-13.

### TB-50 · Uploaded photos keep their EXIF metadata (GPS, phone make and model)
`🐞 Bug` · `P2` · `Done` (shipped v1.12.0+22; rolled out on the Play Closed testing track, confirmed 2026-10-13) · Reporter: Claude (found while rewriting the privacy policy, 2026-10-12) · Updated: 2026-10-13
- **Finding (read in the installed plugin source, not measured on a device):** every photo goes through
  `image_picker`'s resize, because `imageQuality: 85 < 100` makes `shouldScale` true. The resize then
  copies the original's EXIF onto the re-encoded file: `image_picker_android` 0.8.13+13,
  `ImageResizer.copyExif` → `ExifDataCopier`, whose list includes `TAG_GPS_*`, `TAG_MAKE` and
  `TAG_MODEL`. `PhotoStorage.savePicked` copies that file byte for byte, and the upload sends it as is.
  So a photo carries the phone's make and model and, when the camera tags location, GPS coordinates.
- **Why it matters:**
  - For a **gallery** pick, the GPS is where and when the photo was *taken*, which need not be the
    record's location — it can be anywhere, including someone's home.
  - PLAY_CLOSED_TEST §4.11 said the opposite (*"does not preserve EXIF GPS"*); corrected 2026-10-12.
  - The policy now discloses it (§2.3).
- **To decide:** strip all EXIF before saving (the record's own location is the declared one); strip
  only GPS and make/model; or keep it and leave the disclosure. Check on a device first which tags
  actually survive (camera intent versus the Android 13+ photo picker, which may already redact
  location).
- **Decided (owner asked for the fix, 2026-10-12):** strip everything except **Orientation**.
  - Orientation is the one tag the app cannot drop. `image_picker` decodes without rotating, and
    copies the tag across, so a portrait photo is upright only because viewers apply it — Flutter's
    decoder and the browsers in the web back office both do.
  - Capture time goes too. The record has its own `observedAt`, and for a gallery photo the EXIF time
    is the original shot's time, which is the same leak as its GPS.
- **Fixed (2026-10-12):** `lib/services/jpeg_metadata.dart` `stripJpegMetadata`, pure Dart, applied in
  `PhotoStorage.savePicked` — the one place a picked photo enters the app — so the stored file and the
  uploaded one are both clean.
  - **Dropped:** every APP1 (Exif *and* XMP, which can repeat the GPS), APP13 (IPTC), COM, and anything
    after EOI (Samsung's SEFT trailer).
  - **Kept byte for byte:** JFIF, the ICC profile, Adobe APP14, and the image data. Nothing is
    re-encoded.
  - If the original Exif gives an Orientation of 2–8, a 34-byte Exif carrying only that tag takes the
    original Exif's place.
  - A non-JPEG, or a JPEG that does not parse, passes through unchanged rather than losing the photo.
    `image_picker` writes JPEG unless the bitmap has alpha (then PNG, which carries no camera EXIF).
- **Verified:**
  - `test/jpeg_metadata_test.dart` (8 tests) runs on three Pillow-made fixtures in `test/fixtures/`.
    They carry Make/Model, a body serial number, DateTimeOriginal, GPS, XMP with GPS, a comment, an ICC
    profile and a trailer, in little- and big-endian Exif with and without Orientation. It also covers
    a PNG, a truncated file and idempotence.
  - **Cross-checked with an independent parser:** Pillow read the stripper's output, including a
    progressive JPEG and one with restart markers. Only tag 274 remains, with the right value; the
    ICC profile is kept; the decoded pixels are identical.
  - **Checked by removal:** without the call in `savePicked` the storage test fails (`samsung`
    survives).
- **Not covered:** a photo picked **before** the update and still queued uploads as it was saved,
  with its EXIF (once TB-51 ships, it uploads stripped too). Photos already on the server keep theirs too. That could be cleaned at the NV-259
  migration if wanted (not planned).
- **Still to do on a device:** take a photo on the A56 with location tagging on, sync it, and check
  the server copy for EXIF (for example `exiftool`) — the fixtures are camera-like, not from a camera.
- **At release:** in both policy versions (GHP-3), §2.3 changes from *"ostanejo v fotografiji"* to
  *"aplikacija jih pred shranjevanjem odstrani (ohrani le usmerjenost slike)"*, and the
  PLAY_CLOSED_TEST §4.11 note is updated to match. Change the live policy only once the release has
  rolled out. **Done 2026-10-13** after the rollout, on both versions (alittis.github.io `4a52e51` on
  `main`, live; `0bbcab6` on the branch). §1 changed too, since it listed photos *"skupaj z njihovimi
  metapodatki EXIF"*. The wording says photos saved before 1.12.0 *may* still carry EXIF, on the
  server too. §4.11 is updated.
- **Shipped:** **v1.12.0+22**, archived `~/Releases/terenska-beleznica-1.12.0+22.aab` (signed with the upload key); **rolled out on the Play Closed testing track**, confirmed by the owner 2026-10-13.

### TB-51 · A photo whose stripped copy could not be saved would upload with its EXIF
`🐞 Bug` · `P3` · `Done` (shipped v1.13.0+23; released on the Play Closed testing track 2026-10-14 (owner)) · Reporter: Claude (TB-50 follow-up, 2026-10-13) · Updated: 2026-10-14
- **Problem:** TB-50 strips a photo in `PhotoStorage.savePicked`. Its only caller,
  `AppState._materializePhotos`, catches any error from it and keeps the photo as the form built it:
  `localPath` on `image_picker`'s temp file, `pendingUpload: true` (`form_screen.dart` `initState` and
  `_addPhoto`). That temp file carries the EXIF `image_picker_android` copies across (TB-50), GPS and
  make/model included, and `_drainPendingPhotos` would upload it as it is. The stripper never throws, so
  only an I/O error in `savePicked` reaches this path: creating the folder or writing the copy, on a
  full disk for example. Rare, but it contradicts the privacy policy (§1, §2.3, live since 2026-10-13),
  which says photos are sent without EXIF.
- **Options weighed:**
  - *Strip the temp file in place.* It sits on the same storage as the stable copy, so the error that
    stopped `savePicked` can stop this write too, and it would need its own fallback. A rewrite that
    fails half-way can also truncate the only copy of the photo.
  - *Write a stripped copy elsewhere.* Same disk, same failure, same need for a fallback.
  - *Keep the original but hold its upload until a later materialisation succeeds.* Needs a new
    persisted photo state and a retry trigger. While the error lasts the photo never uploads and nothing
    tells the user, which is the silent drop this fix must avoid, only delayed.
- **Chosen: strip again at the upload, in memory.** `_drainPendingPhotos` is the one place any photo is
  read for upload. It now passes the bytes through `stripJpegMetadata` before `uploadPhoto`.
  - It writes nothing, so a full disk cannot stop it, and it does not depend on how the file came to be
    unstripped. The photo stays on the record and uploads clean. On an already clean file it changes
    nothing (stripping is idempotent, TB-50's test).
  - **Side effect:** a photo saved before 1.12.0 and still queued now uploads stripped too, which closes
    the gap TB-50 lists as *Not covered*. Photos already on the server keep their EXIF, so the policy's
    *"may still carry EXIF"* wording stays true. No policy change.
  - **Unchanged:** in the failure path the photo's local file is still `image_picker`'s unstripped temp
    file, in the app's private cache. The success path leaves that same temp file behind too, so nothing
    new stays on the device. The temp path does not survive the cache being cleared. If it is cleared
    before the upload, the photo is lost: `_drainPendingPhotos` skips an unreadable file and the next
    pull removes it from the record (TB-53). That risk predates this fix and is not addressed here;
    filed as TB-52.
- **Verified:**
  - `test/photo_upload_strip_test.dart` boots an online `AppState` against a `MockClient`. It gives the
    real `PhotoStorage` a root under a plain file, so `savePicked` fails with a real I/O error rather
    than a fake. `addRecord` then saves a photo made from the `exif_gps_le.jpg` fixture.
  - The test checks three things. The failure path ran: the photo still points at the temp file. The
    photo POST reached the mock (the TB-35 rule) and the photo was marked uploaded, not dropped. The body
    holds no `samsung`, `SM-A566B` or `xmpmeta`.
  - **Checked by removal:** without the strip in `_drainPendingPhotos` the test fails at the `samsung`
    check (*Expected: false, Actual: <true>*).
  - Full suite 200/200. `flutter analyze` is at the documented 10 info lints.
- **Shipped:** — built into **v1.13.0+23** (2026-10-13, archived `~/Releases/terenska-beleznica-1.13.0+23.aab`, signed with the upload key); ~~**not yet uploaded**~~ **uploaded to closed testing 2026-10-13; released on the Play Closed testing track 2026-10-14 (owner)**.

### TB-52 · A photo left on image_picker's cache file can vanish before it uploads
`🐞 Bug` · `P3` · `Done` (shipped v1.13.0+23; released on the Play Closed testing track 2026-10-14 (owner)) · Reporter: Claude (found during TB-51, 2026-10-13) · Updated: 2026-10-14
- **Problem:** when `PhotoStorage.savePicked` fails (TB-51), `_materializePhotos` keeps the photo on
  `image_picker`'s output file. `image_picker_android` 0.8.13+13 writes that file to the app's cache
  directory (`ImageResizer` → `context.getCacheDir()`). Android may delete cache files when it needs
  space, and a user can clear the cache from the app's settings. If either happens before the upload:
  - `_drainPendingPhotos` cannot read the file, and its bare `catch (_)` skips the photo without a word.
  - **Corrected 2026-10-13:** this item first said the photo then stays pending for good and the sync
    badge never clears. **That was wrong.** A probe (a temporary test, not kept) showed that the pull
    at the end of the same `syncAll` removes the photo from the record, because `_mergePhotos` keeps
    only the photos the server reports (TB-53). `pendingPushCount` goes to 0 and the badge clears. So
    today the photo is already dropped, silently.
  - The comment on that `catch` says the user *"can re-attach if they care"*. They cannot: nothing in
    `lib/` calls `AppState.updateRecord`, because editing on the phone (TB-32) is not built.
- **Why it may be likelier than it looks (reasoning, not measured):** low storage is the likeliest
  reason `savePicked` fails, and low storage is also when Android clears caches. The two conditions
  tend to come together.
- **Scope:** only the TB-51 failure path. Normally the photo lives under `<docs>/disturbance_photos/`,
  which Android does not clear. The risk predates TB-50 and TB-51, and neither changed it.
- **Decided (owner, 2026-10-13): drop the photo with a one-time notice**, not a placeholder.
  - When the drain finds the file gone, it removes the photo from the record itself, on purpose, rather
    than leaving the pull to do it as a side effect. The record stops counting as pending.
  - The user is told once that a photo of the record could not be kept. The form of the notice
    (snackbar or dialog, and its wording) is settled when this is built.
  - **Build together with TB-53.** Once the merge keeps pending photos, the pull no longer removes this
    one, and the badge *would* then stick for good. This drop is what clears it, so TB-53 must not ship
    without it.
- **Fix shape:**
  1. **Retry the save.** At the start of `_drainPendingPhotos`, re-run `savePicked` for any
     `pendingUpload` photo whose `localPath` is outside the photo root, and repoint it on success. That
     narrows the window to the next sync, but does not close it.
  2. **Drop a missing file deliberately**, as decided: once the file is gone, remove the photo from the
     record, save, and raise the one-time notice. Replace the bare `catch (_)` and its comment.
  3. Optional: say so at save time when `savePicked` fails, while the photo still exists and the user
     can free space.
- **Fixed (2026-10-13)** in `_drainPendingPhotos`, before a pending photo is read:
  - **Retry:** `PhotoStorage.isStored` says whether the photo's stable copy exists. If it does not,
    `savePicked` runs again from the photo's current path, and on success the photo is repointed to the
    copy. Any error leaves the photo as it was.
  - **Drop:** if the file the photo points at no longer exists, `_dropLostPhoto` removes it from the
    record and notes it for `AppState.takeLostPhotos`, which hands the drops over once. The bare
    `catch (_)` and its *"can re-attach"* comment are gone. A file that exists but cannot be read
    stays pending.
  - **Notice:** `HomeScreen` listens to `AppState` and, after the frame, shows `showLostPhotosDialog`
    ([`lost_photos_dialog.dart`](../lib/widgets/lost_photos_dialog.dart)). `HomeScreen` stays mounted
    under every pushed screen, so the dialog appears over whatever is open. It also checks once after
    its first frame, for a drop made before it existed.
  - **Wording (one photo):** title *"Fotografije ni bilo mogoče poslati"*, then *"Fotografije ni bilo
    več v telefonu, ko jo je aplikacija poskušala poslati, zato je ni mogoče obnoviti. Zapis je shranjen
    brez nje:"*, each record as `dd.MM.yyyy HH:mm · types`, and a *Razumem* button. A plural form
    (*"Nekaj fotografij …"*) covers several photos.
  - **Not built:** step 3, the notice at save time (optional).
- **Verified:** in `test/pending_photo_test.dart`.
  - *A photo whose copy failed is copied once storage works again.* The real `savePicked` fails on a
    root under a plain file. The file is removed before the sync, and the photo ends up under the root
    and uploaded.
  - *A photo whose file is gone is dropped and announced once, and nothing is sent.* The copy fails and
    the temp file is deleted before the sync. The record POST reaches the mock, no photo POST is sent,
    the record has no photos and `pendingPushCount` is 0. `takeLostPhotos` returns that one photo on
    that record, and nothing on a second call.
  - *The notice names the record:* the dialog's title, the record line and its dismissal.
  - **Checked by removal:** without the retry the photo stays on the temp path (*Actual:
    '…/image_picker_temp.jpg'*). Without the drop it stays on the record (*Expected: empty, Actual:
    [Instance of 'DisturbancePhoto']*).
  - **Not run by any test:** the `HomeScreen` listener that opens the dialog. No test pumps
    `HomeScreen` (map, location and tile plugins), so that wiring was checked by reading only.
  - Full suite 204/204. `flutter analyze` is at the documented 10 info lints.
- **Shipped:** — built into **v1.13.0+23** (2026-10-13, archived `~/Releases/terenska-beleznica-1.13.0+23.aab`, signed with the upload key); ~~**not yet uploaded**~~ **uploaded to closed testing 2026-10-13; released on the Play Closed testing track 2026-10-14 (owner)**.

### TB-53 · A photo whose upload fails is dropped from its record by the next pull
`🐞 Bug` · `P2` · `Done` (shipped v1.13.0+23; released on the Play Closed testing track 2026-10-14 (owner)) · Reporter: Claude (found while recording the TB-52 decision, 2026-10-13) · Updated: 2026-10-14
- **Problem:** for a record both sides know, `_mergeRemoteIntoLocal` takes the server's fields and calls
  `_mergePhotos(local, remote)`. That returns the **server's** photo list and only copies cached
  `localPath`s across. A local photo the server does not have yet (`pendingUpload: true`) is not in that
  list, so the merge removes it. This dates from `d68a999` (2026-04-26), when photo sync was introduced.
  - `syncAll` drains photos and then pulls. So if a photo's upload fails with anything but a 401 (a 5xx
    or a timeout, say) and the GET that follows succeeds, the same sync removes the photo from its
    record.
  - Nothing tells the user. `pendingPushCount` drops to 0, so the sync badge turns green and the TB-45
    logout dialog no longer lists the record. The file stays under
    `<docs>/disturbance_photos/<motnja_id>/`, referenced by nothing, until the record is deleted or the
    user logs out (TB-49).
  - A 401 does not trigger it: `_handleSyncException` clears the credentials, so the pull is skipped. A
    link that is down for both calls does not either, because the pull must succeed.
- **Verified (probe, a temporary test not kept):** an online `AppState` booted against a `MockClient`.
  The photo is stored normally, the photo POST answers 500, and the GET list reports the record without
  photos. After `addRecord` the photo is pending. After one `syncAll` the record has no photos,
  `pendingPushCount` is 0, and the file is still on disk.
- **How often it happens in the field:** **STATUS: UNKNOWN – REQUIRES CONFIRMATION.** It needs a failed
  photo POST followed by a successful GET in the same sync. No missing photo has been reported, but a
  dropped photo leaves nothing the user would notice unless they look for it.
- **Fix shape (proposed):** in `_mergePhotos`, also keep every local photo with `pendingUpload: true`
  that the server's list lacks. The next drain then retries it. Server photos are handled as now.
  - **Build together with TB-52.** Kept pending, a photo whose file is gone would stay pending for good;
    TB-52's deliberate drop is what clears it.
- **Fixed (2026-10-13):** `_mergePhotos` returns the server's photos, with cached `localPath`s as before,
  plus every local photo with `pendingUpload: true` whose id the server does not report. A photo the
  server does report comes back as the server's version, so an upload whose response was lost settles
  as uploaded.
- **Verified:** `test/pending_photo_test.dart`, *a photo whose upload fails stays on its record through
  the pull, and uploads later*.
  - Two uploads fail, and the test asserts that a GET ran after the second one (TB-35). The photo is
    still on the record and pending, and `pendingPushCount` is 1.
  - With uploads answering 201, the next sync uploads it and the server's list reports it. It is no
    longer pending, and the count is 0.
  - **Checked by removal:** without keeping pending photos, the photo is gone after the pull
    (*Expected: not null, Actual: <null>*).
- **Not recovered:** photos already lost this way stay lost. Their record no longer points at them,
  though the file may still be on the phone until the record is deleted or the user logs out (TB-49).
- **Shipped:** — built into **v1.13.0+23** (2026-10-13, archived `~/Releases/terenska-beleznica-1.13.0+23.aab`, signed with the upload key); ~~**not yet uploaded**~~ **uploaded to closed testing 2026-10-13; released on the Play Closed testing track 2026-10-14 (owner)**.

### TB-54 · Photos are ~650–850 KB, not ~200–500 KB — should they be smaller?
`❓ Needs discussion` · `P3` · `Blocked` · Reporter: Claude (from the NV-259 P0 probe, 2026-10-13) · Updated: 2026-10-13
- **Problem:** the docs said the phone compresses each photo to ~200–500 KB before upload. Production
  says ~650–850 KB. The capture settings are unchanged: `image_picker` with `maxWidth: 1600,
  imageQuality: 85` in [`form_screen.dart`](../lib/screens/form_screen.dart) (~177) and
  [`home_screen.dart`](../lib/screens/home_screen.dart) (~442).
- **Measured** (read-only probe on production Oracle, 2026-10-13 08:22 UTC; narcis-vibed
  `ords/beleznica_p0_probe.sql` S4/S5, recorded in narcis-vibed `project/NV-259-BELEZNICA-PLAN.md` §3):
  - `TB_MOTNJE_FOTO`: 1,071 photos, all `image/jpeg`, 961 MiB. Mean 919 KiB, median 892 KiB, largest
    2,318 KiB; 306 are over 1 MiB. These totals include the legacy import.
  - Monthly mean of photos the phone created: Jun 2026 642 KiB · Jul 739 · Aug 840 · Sep 786 · Oct 809.
    May's 1,133 KiB is the legacy import of 2026-05-22, not phone output.
  - Growth: 111 / 194 / 112 MiB of photos in Jul / Aug / Sep 2026. After the NV-259 move this lands
    on the Postgres backend and in its backups.
- **Unknowns:**
  - Why the monthly mean rose from Jun to Aug: **STATUS: UNKNOWN – REQUIRES CONFIRMATION.**
  - Nearly every measured photo predates v1.12.0+22, so it still carries its EXIF. TB-50's strip drops
    metadata and keeps the image data, so it trims some bytes per photo. How many:
    **STATUS: UNKNOWN – REQUIRES CONFIRMATION.** Re-running S4/S5 over photos created after the
    v1.12.0+22 rollout would separate the two effects.
- **What the decision weighs:**
  - *For smaller photos:* faster uploads on weak field connections, which the old listing promised,
    and slower storage and backup growth on the new backend.
  - *Against, and the counterweight: evidence quality.* Photos back enforcement actions (*Zapisnik*,
    *Plačilni nalog*, *Prijava inšpekciji*, *Prijava policiji*). The app keeps and uploads only the
    resized copy, so what resizing loses is lost for good. A larger file costs bytes; an unreadable
    detail cannot be recovered.
  - No warden has reported slow photo uploads. The VPS had 42 GB free on 2026-10-05 (NV-259 §3).
- **Options:**
  1. Keep `1600 / 85`. The docs are now correct, and nothing else changes.
  2. Lower `imageQuality`, `maxWidth`, or both.
  - Neither the size nor the legibility effect of any setting is measured. Before choosing 2, shoot the
    same test scenes on a field phone at each candidate setting and compare file size against
    legibility of the details that matter (plates, signs, small objects).
- **Done under this item (2026-10-13), docs only:** ARCHITECTURE §9.3, OPERATIONS (photo storage notes)
  and the PLAY_CLOSED_TEST.md §3.1/§3.2 listing copy now give the measured ~650–850 KB. Two SQL comments
  still say ~200–500 KB / < 500 KB and were left alone:
  - `tools/ords/disturbance_schema.sql` §6, a header comment.
  - `tools/ords/disturbance_endpoints.sql`, inside the deployed photo-upload handler. Editing it would
    make the repo differ from the deployed handler source.
- **Owner step, outside the repo — done 2026-10-13:** the owner pasted the corrected *Fotografije* /
  *Photos* bullet into the live Play listing (Full description, `sl` and `en-US`), and the lag note in
  PLAY_CLOSED_TEST.md §3 was removed.
- **Discussion:** open. This is an owner decision, and the capture settings stay as they are until it
  is taken.

### TB-55 · A record captured during a walk that is then discarded can never be sent
`🐞 Bug` · `P2` · `Done` (**v1.17.0+27 rolled out on the Play Closed testing track, confirmed by the owner 2026-11-13**) · Reporter: Claude (found in the NV-259 P4 gate, 2026-10-13) · Updated: 2026-11-13
- **Problem:** `addRecord` stamps a record with the active walk's id (`obhodId: record.obhodId ?? _activeWalk?.id`,
  [`app_state.dart`](../lib/state/app_state.dart) ~491). If that walk is then discarded — *Zavrzi* in the end-walk sheet, or
  the automatic *Obhod brez točk — zavržen* when GPS gave no points — `cancelWalk()` drops the walk but leaves the id on the
  record. The walk never reaches the server, so the record's POST fails the walk FK: **500 for ever**, on Oracle (ORA-02291)
  and on the new backend alike. It stays in the queue, counted as unsent, until a logout discards it.
- **Seen:** on the emulator during the P4 gate. The emulator's fused location gave the walk service no points, the walk was
  auto-discarded, and the record made during it stayed queued with `motnja_obhod_id_fkey` errors on every sync.
- **Fix shape (to decide):** when a walk is discarded, clear `obhodId` on the records that carry it (they stay as ordinary
  records), or ask whether to keep them. Test with the booted-`AppState` harness; verify by removal.
- **Decided 2026-11-12 by Claude while building (overrule freely):** clear the link, keep the records, no question asked —
  a discarded walk is the warden's choice about the track, not about what they recorded.
- **Built (2026-11-12):** [`app_state.dart`](../lib/state/app_state.dart) `_unlinkFromDiscardedWalk`, called from
  `cancelWalk` (*Zavrzi*) and from `endWalk`'s discard of a walk with no points: clears `obhodId`
  (`Disturbance.copyWith(clearObhodId: true)`), saves, and sends the unsent records at once when online; offline, the
  next sync does. ARCHITECTURE *A discarded walk lets go of its records*.
- **Tests:** [`walk_discard_test.dart`](../test/walk_discard_test.dart), 6, against a mock server that refuses a record
  naming a walk it has not received (as `motnja_obhod_id_fkey` does): *Zavrzi* online, the no-points discard, offline
  then the next sync, other walks' records keep their link, a saved walk keeps its records linked (control), copyWith.
  Each discard path verified by removing its call.
- **Not repaired:** records already stranded by an older build keep the dead id. None is known outside the emulator;
  TB-59's counts would show them as `http_5xx` on `/api/beleznica/app/v1/disturbances`.
- **Discussion:** closed.
- **Shipped:** **v1.17.0+27**, archived `~/Releases/terenska-beleznica-1.17.0+27.aab` (signed with the upload key);
  **rolled out on the Play Closed testing track, confirmed by the owner 2026-11-13**.

### TB-56 · The `tools/ords` test scripts put the login credentials and the bearer token in curl's argv
`🐞 Bug` · `P3` · `Done` · Reporter: Claude (VPS-71 follow-up, 2026-11-03) · Updated: 2026-11-03
- **Problem:** `tools/ords/test_auth_login.sh`, `test_disturbances.sh`, `test_walks.sh` and `verify_tb26.sh`
  passed `-H "X-Narcis-Auth: Basic <base64 of e-mail:password>"` to curl. `test_auth_login.sh` also passed
  `-H "X-Narcis-Auth: Bearer $TOKEN"`. A command line is readable by every user on the host (VPS-71 in
  `~/Developer/VPS`). The scripts run on the Mac only, from `APP_AUTH_EMAIL` and `APP_AUTH_PASSWORD` or a hidden
  prompt.
- **Done 2026-11-03:** every header reaches curl as a config line on stdin (`printf 'header = "…"' | curl -K -`).
  With no credentials, the config is empty and no header is sent, as before. Request bodies still come from
  `--data` or a file, so nothing else wants curl's stdin.
- **Tested 2026-11-03** against a mock ORDS, HEAD against the new code, under macOS bash 3.2:
  - Both versions sent the same 41 requests with the same outcomes: 25 with accepted Basic credentials, the 4
    deliberate wrong-credential probes, 3 bearer calls, and the no-header probes.
  - Both versions exited the same way (1, 7, 5 and 2), on the content checks the mock does not satisfy.
  - No new curl argv held a credential, the token, `Bearer` or `Basic `. HEAD put a secret in 28 lines.
- **Shipped 2026-11-03:** `3e3b509`, pushed. Mac-only scripts, so nothing to deploy. They have not run against the
  real ORDS, which is down (VPS-56).
- **Discussion:** none.

---

## Done

### TB-1 · Persistent login (don't ask for credentials every launch)
`✨ Enhancement` · `Done` · Reporters: Tomaž, Matjaž
- **Was:** App required username + password (same as NarcIS) on every launch; reporters noted
  it as time-consuming and low-risk to relax.
- **Shipped:** Bearer-token persistent login — token minted at login, stored in
  `flutter_secure_storage`, restored on cold start (30-day sliding expiry). `v1.2.0+7`
  (`880ebbe`), backend deployed + 7/7 smoke-tested against narcis.gov.si 2026-05-28.
  See ARCHITECTURE §9.1b / §12bis, OPERATIONS §8.

### TB-5 · Kolofon — LIFE Tršca funding attribution
`✨ Enhancement` · `Done` · Reporter: Tomaž
- **Was:** As a LIFE Tršca project deliverable, the app must show a funding colophon with the
  required statement and the three project logos.
- **Shipped:** `FundingFooter` renders a single composite logo strip
  (`assets/images/funding_logos.png`) at the bottom of the Profil page, plus the required
  sentence. `v1.2.1+8` → `v1.2.3+10` (`c62e55b`, `e8fdb15`, `ec37013`). The composite was
  authored manually after row-of-three layouts looked unbalanced (STATE.json `bundled_assets`).
  - Required statement: *Projekt LIFE TRSCA (št. 101114184 — LIFE22-NAT-SI-LIFE TRSCA)
    sofinancirata Evropska unija iz programa LIFE in Ministrstvo za naravne vire in prostor.*

### TB-7 · Shrink recent-entry dots to match old entries
`✨ Enhancement` · `Done` · Reporter: Tomaž
- **Was:** Red dots for recent disturbances were larger than the blue dots for old entries.
- **Shipped:** Recent-entry discs shrunk to the old-entry size; youngest rendered on top.
  `97b5421` ("Markers: shrink discs + render youngest on top").

### TB-11 · Color own walks distinctly from teammates' on the map
`✨ Enhancement` · `Done` · Maintainer-initiated
- **Was:** The home-map Obhodi layer drew every walk in the org — own and teammates' — in the
  same blueGrey, so a supervisor couldn't tell which tracks were their own.
- **Shipped:** Own walks now render orange (alpha 0.8, stroke 4) and draw on top; teammates' stay
  blueGrey (alpha 0.55, stroke 3) underneath; the active recording track is unchanged (green).
  Per-walk split via `state.isWalkAuthoredByCurrentUser` in `_buildPolylines`
  ([`home_screen.dart`](../lib/screens/home_screen.dart)) — no backend/sync/model change.
  ARCHITECTURE "Historical walks layer" note updated. `flutter analyze` clean. Committed (`73edf9a`);
  ships in **v1.3.0+11**, the closed-test build.

### TB-10 · "Območja s statusom" map overlay (5 sublayers)
`✨ Enhancement` · `Done` · Maintainer-initiated
- **Was:** The field map had no protected-area context. Wanted the `narcis-vibed` "Območja s statusom"
  layers — Natura 2000, zavarovana območja, EPO, naravne vrednote, jame — as toggleable overlays with
  tap → list → detail.
- **Shipped:** All five ZOS sublayers as server-rendered WMS tiles from the production NarcIS GeoServer
  (`narcis.gov.si/ows/ows`, `SI.NARCIS:ZOS_*`) + tap-to-identify (GetFeatureInfo), a per-sublayer layer
  picker (N2k default), and a list ⇄ detail sheet whose swatches mirror each layer's SLD — colour +
  shape (filled/outline areas, ZO circles, NV triangles, jame cave glyph), matched on
  `tip`/`ZO_VRSTA`/`NV_POMEN`/`NV_STATUS` + geometry. `obmocja_store.dart`, `obmocja_picker.dart`,
  `obmocje_sheet.dart`, `basemap.dart`, wired in `home_screen.dart`; `proj4dart` removed; suite 43/43.
  `d5a41b3` → `b139558` → `773e43f` → `477b7d2` → `3209a2b` (release `104784a`). Shipped in **v1.3.0+11**,
  rolled out live on the Play **Closed testing** track 2026-06-15. See ARCHITECTURE §10.2. Follow-ups
  (separate): on-map legend; tune point-layer (jame/NV/EPO) tap tolerance.

### TB-25 · TB_MOTNJE gained three columns this repo does not create — record that, and who owns the status
`🔧 Chore` · `P3` · `Done` · Updated: 2026-08-26

- **Context:** narcis-vibed **NV-220** taught its Terenska beležnica backoffice to record a case-review
  decision — `STATUS_OBRAVNAVE` plus a new internal note and audit stamp — against the live `TB_MOTNJE`
  rows this app writes. That needed three new columns: `OPOMBA_URADNA`, `OBRAVNAVAL`, `OBRAVNAVANO`.
- **Where the migration lives, and why not here:** in that repo, `ords/vibed_trsca_ddl.sql`, because the
  web review surface is the **only** writer of those three columns. But
  [`tools/ords/disturbance_schema.sql`](../tools/ords/disturbance_schema.sql) is the authority on this
  table's shape, so without a note it would quietly misdescribe production — and a clean rebuild from it
  would drop three columns the web module SELECTs and UPDATEs, whose absence surfaces only as an opaque
  HTTP 555 on that module's first request.
- **Done (2026-08-26, commit `dea297d`):** a comment block in the schema header naming the three columns,
  their owner and the rebuild dependency. **Comment only** — no schema change, no behaviour change, no
  release.
- **The other half: `STATUS_OBRAVNAVE` is now owned by the web.** This app still *displays* it and still
  sets an initial value on **create**, but it never updates an existing row — `AppState.updateRecord` and
  `AppState.deleteRecord` have **no callers**, the create `POST` is skip-if-exists rather than an upsert,
  and `FormScreen` is create-only. So the two writers cannot collide and **no release was needed** for
  NV-220. ⚠️ If an edit path is ever wired up here, `PUT /disturbances/:id` needs a **precondition**
  first — today it is a full-record replacement with none, which would silently overwrite a reviewer's
  decision.
- **Open question for the product owner (not a blocker):** the create form still offers the full status
  dropdown, so an inspector can file a record already marked *Zaključeno*. Now that case handling is a
  back-office act, that may be worth removing — a one-line change in `remote_api.dart` plus the dropdown,
  on this app's own release cycle.

### TB-57 · The old ORDS modules `app-auth`, `disturbances`, `walks` retired with 410 (narcis-vibed NV-548) — Done 2026-11-05
- **Why.** The APEX team (2026-11-05): our ORDS logins never count a wrong password. `app-auth/login` (PKG_TB_AUTH) took
  passwords with no counting, and `disturbances/` and `walks/` accepted Basic on every handler. Since 1.14.0 the app signs
  in through narcis.alittis.com (`/api/beleznica/app/v1/prijava`) and never calls these modules (grep of `lib/`,
  2026-11-05); only older builds did, with their writes frozen since T0.
- **Done.** The owner ran narcis-vibed `ords/nv548_tb_umik.sql` in APEX SQL Workshop (~21.35 UTC); from the VPS every
  handler answers 410 *"… is retired (NV-548). Install Terenska beleznica 1.14.0 or later."* (narcis-vibed DEPLOYMENT
  §3.6zzzc). Ahead of D8, by the owner's decision; D8 still deletes the modules, `TB_*`, `TB_AUTH_TOKENS` and `PKG_TB_AUTH`.
- **Guard.** `tools/ords/auth_login.sql`, `disturbance_endpoints.sql`, `disturbance_endpoints_debug.sql` and
  `walks_endpoints.sql` now open with a do-not-re-run banner: each one recreates its module.
