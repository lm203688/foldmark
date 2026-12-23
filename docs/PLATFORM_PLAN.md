# Foldmark — iOS platform plan (stage 0: export preset + pipeline)

Status: export preset verified by a real iOS project-only export on Linux Godot 4.8.stable.
Nothing has been uploaded, nothing has been created in App Store Connect yet.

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

## 6. Known open items

- Store name `Foldmark` is a working name; check ASC name availability before creating the record.
- Price stays 2.99 until Lantern Depths' first-week ASC data lands (G5-1 gate).
- Real-device performance: the 14-cell 4-fold hint takes 708 ms cold on desktop GL. Measure again
  on an iPhone before submitting; if it exceeds ~1 s, add IDDFS pruning in `scripts/solver.gd`.