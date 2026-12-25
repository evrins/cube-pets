# CubePets

English | [简体中文](README.md)

A 3D blocky pet that lives on your macOS desktop. Uses all 45 models from **Kenney Cube Pets 3.0**, rendered natively with AppKit + SceneKit in a transparent, borderless floating window. No Dock icon — just a small icon in the menu bar.

![CubePets: pet picker, desktop pet, and menu bar menu](docs/hero.png)

## Quick Start

Download the latest installer from [Releases](https://github.com/evrins/cube-pets/releases/latest) (currently v1.2.0):

```bash
curl -L -O https://github.com/evrins/cube-pets/releases/download/v1.2.0/CubePets-1.2.0.dmg
open CubePets-1.2.0.dmg
```

Open the DMG and drag `CubePets.app` into Applications.

Requires macOS 14+ on Apple Silicon. The app is ad-hoc signed; if Gatekeeper blocks the first launch, right-click `CubePets.app` and choose Open, or click "Open Anyway" in System Settings → Privacy & Security. On first launch it appears in the bottom-right corner of the screen under the mouse, and a little blocky face icon shows up in the menu bar.

Or run directly from source:

```bash
swift run
```

## What It Does

| Action | Effect |
| --- | --- |
| Click the pet | Pet it: happy hop, floating hearts, a line of dialogue, mood +9 |
| Double-click the pet | Play with it: bouncing ball, the pet hops along, stars, mood +14, energy −7 |
| Drag the pet | Pick it up (legs dangle), drag it to any screen, release to drop it to the bottom of that screen with a bounce |
| Right-click the pet | Opens the same menu as the menu bar icon |
| Menu bar icon | Status panel, pet, feed, play, put to sleep / wake up, change pet, back to bottom of screen, size (small/medium/large), always on top, hide in fullscreen apps, hide/show, quit |

The pet also lives its own life:

- **Idle / wander / nap**: when idle it randomly strolls left and right along the bottom of the screen, looks around, follows the mouse with its eyes, blinks now and then, and occasionally says something. It also wanders across adjacent screens on its own (walking off a lower screen drops it down; walking back steps it up).
- **Feeding**: a little red bowl of blocky kibble appears, the pet lowers its head and chews, fullness +32.
- **Energy & sleep**: when energy runs low it falls asleep on its own with `Zzz`, and wakes up fully rested; you can also put it to sleep or wake it up manually.
- **Stats change over time**: mood, fullness, and energy drift slowly and are shown as three bars in the menu panel; while the app is closed the pet rests but gets a little hungry.
- **Remembers you**: pet species, the three stats, position, size, and always-on-top setting are saved in `UserDefaults`, so it picks up where it left off next launch.
- **Speech bubble anchored to the pet**: the bubble is positioned at the current model's actual highest point and follows jumps, pet changes, and size changes — never floating at the top of the window.
- **45 companions**: in "Change Pet…" search by Chinese name, English name, or pinyin, and click to switch instantly. Every pet renders independently — legs, tail, wings, and eyes are separate parts.
- **Multilingual**: UI, menus, pet speech, and CLI help support Simplified Chinese / English, defaulting to the system language and switchable from the "Language" menu.

| Petting | Feeding |
| --- | --- |
| ![Petting](docs/pet-happy.png) | ![Feeding](docs/pet-feed.png) |

| Playing | Sleeping |
| --- | --- |
| ![Playing](docs/pet-play.png) | ![Sleeping](docs/pet-sleep.png) |

![Change pet](docs/picker.png)

## Building

Requirements: macOS 14+, Xcode 15+ (Swift 5.10+). No third-party dependencies.

```bash
# Debug run
swift run

# Run the 21 behavior/resource/localization unit tests
swift test

# Build dist/CubePets.app (release, copy resources, ad-hoc sign)
./scripts/build_app.sh release

# Build the dist/CubePets-<version>.dmg installer (runs build_app.sh release internally)
mise run dmg

# Re-render the app icon (SceneKit offscreen render -> AppIcon.icns)
./scripts/make_icon.sh
```

Development CLI flags:

```bash
CubePets --render-icon out.png            # 1024×1024 app icon
CubePets --render-snapshots out-dir       # transparent-background snapshots of each state and multiple pets
CubePets --help
```

`docs/states/` contains sample output generated with `--render-snapshots`.

## Implementation Notes

```
Sources/
  PetCore/                 Pure logic, unit-testable
    PetCatalog.swift       45 pets: Chinese name, English name, pinyin, and asset lookup
    PetBrain.swift         Behavior state machine (idle/wander/sleep/happy/eating/playing/dragging/falling) + stat decay
    ScreenLayout.swift     Multi-display geometry: screen chains, walking limits, cross-screen landing
    Localization.swift     Chinese/English string tables, language preference, system language resolution
    Resources/             45 OBJ + MTL, shared texture, 45 preview images, Kenney license
  CubePets/                Desktop app
    Rendering/OBJLoader.swift   Parses OBJ g groups, merges each into its own SCNGeometry
    Rendering/PetScene.swift    Camera, lights, shadows, food bowl, ball, and fully procedural animation
    PetWindowController.swift   Transparent floating window, drag/fall physics, mouse interaction, state persistence
    UI/Overlay.swift            Speech bubble, heart/star/zzz particles
    UI/StatusMenuController.swift Menu bar icon, status panel, and menu
    UI/PetPickerView.swift      SwiftUI pet picker (candy-colored block cards tinted from preview images)
    main.swift / AppDelegate.swift Entry point, offscreen rendering, app lifecycle
Tests/PetCoreTests/         21 XCTest cases
Resources/Info.plist        LSUIElement (no Dock icon), app icon config
scripts/                    Build and icon scripts
```

A few implementation trade-offs:

- **OBJ instead of GLB**: Kenney's OBJ keeps the `g` groups (`body`, `tail`, `eyes`, `eyes-closed`, `pupil-*`, `leg-*`, `wing-*`), so blinking, leg movement, tail wagging, and wing flapping can be animated procedurally per part; GLB offers no extra benefit here. The OBJ parser is a small dependency-free file in the project that builds `SCNGeometry` directly and fixes the V-axis flip from OBJ (bottom-left origin) to SceneKit texture coordinates.
- **Transparent window**: `NSWindow` is borderless with `isOpaque = false` and a clear background; `SCNView` is transparent too. Shadows use a radial-gradient texture for a soft shadow, avoiding real-time shadow compositing issues on transparent backgrounds.
- **Camera nudges while eating/playing**: the look-at target moves down slightly so the food bowl and ball always stay fully inside the transparent window; the feet still align with the ground line at the bottom of the window.
- **No Dock icon**: `LSUIElement = true` + `NSApp.setActivationPolicy(.accessory)`; the app activates temporarily only while the pet picker is open.
- **Hand-drawn status bar icon, bubble, and particles**: no extra image assets; pet thumbnails and models all come from the Kenney asset pack.

## Assets & License

- Models and previews: **Kenney — Cube Pets 3.0** (<https://kenney.nl/assets/cube-pets>), licensed under **CC0 1.0**, free for personal/educational/commercial use; full license text at `Sources/PetCore/Resources/Kenney-License.txt` and in the original folder `kenney_cube-pets_3.0/License.txt`. The original asset pack is unmodified.
- Thanks to **Kenney** (<https://kenney.nl>) for sharing the Cube Pets assets for free; this project only builds the desktop integration and animation on top of them.
- Assets used: all 45 `.obj` and `.mtl` files under `Models/OBJ format/`, `Textures/colormap.png`, and the 45 preview images under `Previews/` (copied into `Sources/PetCore/Resources/` and bundled with the app).
- The app icon is rendered in real time by this project with SceneKit from `animal-cat.obj`.
