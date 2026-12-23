# Foldmark

A quiet one-thumb paper-folding puzzle for iPhone and iPad, built with Godot 4.8.

**Core rule:** fold a strip of punched paper so every hole ends up in one stack.

## Current state: M2 content complete

- 6 chapters × 15 levels = 90 solver-verified strips (1–4 folds, 4–14 panels, 2–5 holes, total par 285)
- Every level and the whole 366-strip daily pool replay to a solved state in tests
- Tap a crease to fold the shorter side; tap a side on equal halves to choose direction
- Drag across a crease to choose fold direction; the paper shortens and stays centred
- Undo, Reset, Hint (exact shortest-path safe next move), Next Fold
- Menu → chapter list → 15-letter grid → play, with chapter progress and unlock gates
- Daily Fold: one strip per local date, SHA-256 of the date seed picks from a 366-strip pool;
  local streak only, no network, no accounts
- Four synthesized paper sounds (fold / place / stamp / thread), WAV parsed at runtime
- Local-only v2 save with v1 migration; no account, network, ads, IAP, or tracking
- Paper-white / ink / vermilion / indigo palette, DejaVu fonts bundled (free)
- 360×640 portrait, GL Compatibility

iOS export preset is in place and verified (project-only export of `com.lixing.foldmark`,
min iOS 16.0, portrait, 1024 icon + 16 generated sizes, `UIApplicationSceneManifest` present).

Not yet done: real-human 5-second first-screen test, 200 px thumbnail review, 15–30 s preview
video, signed archive + upload, store pages, ASC record, difficulty calibration against real
Lantern Depths data.

## Run

```bash
godot --path . --import
godot --headless --path . --script tests/test_rules.gd
xvfb-run -a godot --path . --resolution 360x640 --script tests/smoke_ui.gd
xvfb-run -a godot --path . --resolution 360x640 --script tools/capture_shots.gd
```

Screenshots are written to `shots/`.

## iOS export

```bash
mkdir -p build/ios
godot --headless --path . --export-release "iOS" build/ios   # needs 4.8.stable ios export templates
# -> build/ios.xcodeproj + build/ios.pck + build/ios/ (Info.plist, AppIcon, launch screen)
```

The Xcode project is written to the parent of the path you pass. `.ipa` packaging and archive
happen on a macOS `xcode-27` runner; see `docs/PLATFORM_PLAN.md` for the full pipeline and the
web-only ASC steps.

## Content generation

```bash
python3 prototype/campaign_gen.py --report   # regenerates 90 levels + daily pool (~3 min)
python3 prototype/make_audio.py              # regenerates the four WAVs
```

`prototype/fold_core.py` holds the exact solver; `prototype/campaign.json` records the
chapter statistics and the dual-seed distribution check.

## Layout

- `scenes/Foldmark.tscn` — main scene
- `scripts/rules.gd` — pure fold state machine
- `scripts/solver.gd` — exact shortest-path solver + hint
- `scripts/levels.gd` — generated 90 levels and 366 daily strips (with verified solutions)
- `scripts/daily.gd` — date seed, hashed pool pick, countdown
- `scripts/save.gd` — local JSON save (v2, migrates v1)
- `scripts/audio.gd` — runtime WAV parsing + sound kit
- `scripts/main.gd` — screens, input, rendering
- `tests/` — rules/campaign/daily/save tests and the UI smoke test
- `tools/capture_shots.gd` — deterministic screenshot driver
- `tools/make_icon.py` — renders `assets/icon.png` (1024, RGB, no alpha)
- `export_presets.cfg` — iOS preset (bundle `com.lixing.foldmark`)
- `.github/workflows/ci.yml` — import, boot smoke, rule test, UI smoke, captures
- `prototype/` — Python solver, campaign generator, audio synthesis, first-screen mock
- `docs/M2_REPORT.md` — measured results and open items
- `docs/PLATFORM_PLAN.md` — iOS export/archive pipeline and ASC checklist
- `GDD_v0.2.md` — updated design spec