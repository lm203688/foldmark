# Foldmark — iOS platform plan (stage 0: export preset + pipeline)

Status: export preset verified on Linux, and the whole archive lane has already produced a
**signed App Store IPA** end to end on the `xcode-27` runner. Nothing has been uploaded and no ASC
app record exists yet, so build 1 stops at the IPA and waits for the web-only record step.

## 1. Identity

| Field | Value |
|---|---|
| Working name | Foldmark (store name not yet checked for availability) |
| Bundle id | `com.lixing.foldmark` |
| Team id | `98KA35Y747` |
| Min iOS | 16.0 |
| Devices | iPhone only (`targeted_device_family=0`), portrait |
| Price (proposed) | 2.99 USD, matching Lantern Depths / Hidden Ones line |
| Regions | all except mainland China (174 of 175) |
| Privacy | Data Not Collected |

## 2. Export preset (`export_presets.cfg`, preset 0, name `iOS`)

Verified fields:

```
application/app_store_team_id="98KA35Y747"
application/bundle_identifier="com.lixing.foldmark"
application/short_version="1.0"
application/version="1"
application/min_ios_version="16.0"
application/targeted_device_family=0
application/export_project_only=true
architectures/arm64=true
```

`export_project_only=true` matters: without it Godot runs its own `xcodebuild archive` and dies on
signing in CI. `exclude_filter` drops `tests/`, `tools/`, `shots/`, `prototype/`, `docs/`, `.github/`
and all `*.md`/`*.html` so the shipped `.pck` carries only runtime files.

## 3. What the export actually produces (measured 2026-12-24, Godot 4.8.stable, Linux)

Command: `Godot_v4.8-stable_linux.x86_64 --headless --path . --export-release "iOS" build/ios`

Godot writes the Xcode project to the **parent** of the given path, so the output is:

- `build/ios.xcodeproj` — scheme/target `ios`
- `build/ios.pck` — 1,269,160 bytes (90 levels + daily pool + fonts + 4 WAVs)
- `build/ios/` — `ios-Info.plist`, `Images.xcassets/AppIcon.appiconset` (16 sizes from
  `assets/icon.png`), `Launch Screen.storyboard`, `dylibs/`, `PrivacyInfo.xcprivacy`,
  `ios.entitlements`, `export_options.plist`
- `build/*.xcframework/` — MoltenVK, AccessKit, ios, libgodot_camera.* (staged by the template)

Checks that passed:

- `UIApplicationSceneManifest` present with `UIApplicationSupportsMultipleScenes=false`
  (required on iOS 27, per the Godot iOS export notes)
- `IPHONEOS_DEPLOYMENT_TARGET = 16.0`, `DEVELOPMENT_TEAM = 98KA35Y747`,
  `PRODUCT_BUNDLE_IDENTIFIER = com.lixing.foldmark`
- `UISupportedInterfaceOrientations = [Portrait]`
- App icon rendered from `assets/icon.png` at 16 sizes, source PNG is RGB (no alpha)

Linux can build the project but cannot produce an `.ipa` — that warning is expected and is why
the archive step runs on the macOS `xcode-27` runner.

## 4. CI lanes

- `.github/workflows/ci.yml` (ubuntu): import → assert project/preset invariants → boot the real
  main scene (`--quit-after 3`, the step that catches a missing `run/main_scene`) → rule test →
  UI smoke under xvfb → regenerate icon + 10 captures → upload artifacts.
- Archive lane (lives in `followdeck-ios`, same pattern as lanterndepths / lowtide / deadmound):
  check out this repo, install Godot 4.8 macOS + templates, `--export-release "iOS" build/ios`,
  mint an `IOS_APP_STORE` profile for `com.lixing.foldmark` over REST, archive scheme `ios` with
  `CURRENT_PROJECT_VERSION=<build> MARKETING_VERSION=1.0`, export with
  `method=app-store-connect`, upload with `xcrun altool --upload-app`.

## 5. Still web-only (cannot be done over the ASC API)

1. Create the app record (name / SKU / bundle) — `POST /v1/apps` returns 403.
2. App privacy questionnaire — Data Not Collected.
3. Availability — 174 territories, mainland China off.
4. Screenshots upload is REST-able, but the version record must exist first.

Order of operations once the record exists: metadata → price → availability → privacy →
screenshots → archive+upload build 1 → attach build → submit.

## 6. Dry run result (2026-12-24, followdeck-ios run 51448370962)

`foldmark-ios-archive.yml` dispatched with `upload=false, build=1`. Every step green:

| Step | Result |
|---|---|
| Select newest Xcode | `Xcode 27.3` (`/Applications/Xcode_27.3_Release_Candidate.app`), SDK major ≥ 27 guard passed |
| Install Godot 4.8 + templates | ok, `ios.zip` present |
| Export iOS Xcode project | ok |
| Prepare signing material | p12 imported into temp keychain, distribution identity found |
| Register bundle id + profile | bundle resource `3VFP5P9P8R` for `com.lixing.foldmark`, `IOS_APP_STORE` profile `7a695553-8245-438f-9502-35af5c6119ff` |
| Archive (Release, manual signing) | ok |
| Export IPA (`method=app-store-connect`) | ok |
| Verify IPA | see below |
| Upload to App Store Connect | **skipped on purpose** (`upload=false`, no ASC record yet) |
| Keep signed IPA artifact | ok, 14 days |

IPA verification, measured on the runner:

- `CFBundleIdentifier = com.lixing.foldmark`, `CFBundleShortVersionString = 1.0`,
  `CFBundleVersion = 1`, `MinimumOSVersion = 16.0`
- `UIApplicationSceneManifest` present, `UIApplicationSupportsMultipleScenes = false`
  (the iOS 27 launch-crash class of bug is ruled out)
- `Authority=Apple Distribution: Xing Li (98KA35Y747)`, `TeamIdentifier=98KA35Y747`
- `Payload/ios.app/ios`: Mach-O 64-bit arm64, `Payload/ios.app` is 53 MB

Repo CI (`foldmark-ci`) went green on the first push: project invariants, main-scene boot smoke,
1738 rule checks, 81 UI checks, icon + 10 captures.

## 7. Store pages and frames (2026-12-24)

- GitHub Pages enabled on `lm203688/foldmark` (main, root). Verified 200:
  `https://lm203688.github.io/foldmark/` (8,667 B), `/privacy.html` (4,820 B),
  `/support.html` (5,658 B), `/store/iphone-01.png` (577,746 B).
- `tools/make_store_shots.py` composes eight 1320×2868 frames from the ten captures, in the game's
  own paper palette (paper ground, ink bezel, vermilion accent, no fake UI). Output in `store/`.
- Copy on the pages states only shipped behaviour: one-time purchase, iPhone + iOS 16, portrait,
  offline, Data Not Collected, no accounts, four paper sounds. The support page deliberately carries
  no Reduce Motion claim — the build has no such toggle.

## 8. Known open items

- Store name `Foldmark` is a working name; check ASC name availability before creating the record.
- Price stays 2.99 until Lantern Depths' first-week ASC data lands (G5-1 gate).
- Real-device performance: the 14-cell 4-fold hint takes 708 ms cold on desktop GL. Measure again
  on an iPhone before submitting; if it exceeds ~1 s, add IDDFS pruning in `scripts/solver.gd`.