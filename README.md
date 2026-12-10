# CHAOS BALLISTICS – ITSD 85 Lab

**Team:** _(full names and roles)_  **Section:** _(section)_  **Platform:** Android (landscape)  **Engine:** Godot 4.7.2 (GDScript)

## About the game

Chaos Ballistics is a turn-based physics artillery duel. Two cartoon fighters stand on a destructible battlefield and take turns firing ridiculous projectiles — tidal tridents, cheese wedges, bass-speaker bombs, Olympic boulders. You drag back to aim, read the wind, and remember your last shot, because the game won't. Explosions dig craters and knock fighters around, so every hit changes the next shot.

There are 18 fighters from mythology, legend and original cartoon archetypes, 10 arenas that each bend the physics in a different way (low gravity on the Moon, water drag in the Coral Deep, currents in Atlantis, ricochet walls in prison, heat columns on the Sun), a 10-level campaign, a quick match against the computer, two players on one phone, and an online duel between two phones on the same Wi-Fi.

![Title](docs/screenshots/title.png)
![Battle](docs/screenshots/battle_volcano.png)

## Look and sound

The game uses **arcade pixel art** in the style of classic 2D fighting games. It renders at a true 640x360, then scales up by whole numbers with nearest-neighbour filtering, so every pixel stays sharp on every phone. The project's own tool (`tools/pixel_art/`) authors all art as real pixel art:

- **Fighters:** 34 frames each. The sheet covers breathing idle, walk, 5 aim poses, a 3-frame throw, hit and headshot recoil, knockback tumble, victory, defeat, dazed and special. Every fighter also has a 64x64 portrait with form shading.
- **Stages:** each has its own layered backdrop and animated details (neon flicker, fluorescent lights, embers, bubbles, fish, fireworks, dust storms, solar flares), plus pixel terrain textures.
- **Effects:** sprite-sheet explosions, hit sparks, square pixel particles, hit-stop, impact flash frames and pixel screen shake.
- **Interface:** an arcade HUD and menus in the Press Start 2P pixel font, with metallic panels and a roster-style fighter select.
- **Soundtrack:** original synthesized fighting-game music. The menu track is dark synth, battle is electronic rock, the final stage gets an orchestral-electronic boss theme, and victory and defeat have short themes. Sound effects are heavy arcade impacts. Music, effects and voices each have their own volume control, tracks crossfade, loops are seamless, and music ducks under big hits.

## Features

- **Turn-based artillery** with drag-to-aim. Power runs 0–100%, angle 0–180°.
- **Deterministic 2D physics**: gravity, launch speed, wind, water drag, currents, heat lift, bounces and ricochets. The physics runs at a fixed 60 Hz with 4 substeps per frame.
- **Headshots**: each fighter has real head, body and leg hitboxes. A headshot deals 2× damage, shows HEADSHOT!, plays a sound and pays bonus coins.
- **Knockback**: explosions push fighters away, so you have to recalculate your next shot.
- **Destructible terrain**: craters persist for the whole match, volcano cliffs collapse, and Circe's spell can raise hills.
- **18 unique fighters**, each with their own look, idle, attack, victory and defeat animation, voice pitch, signature weapon and **mid-air special** (tap during flight).
- **3 shared weapons**: Chaos Bomb, Boing Grenade and Spark Bolt.
- **10 arenas**: Recess Rumble (school), Dune Sea, Magma Peak, Cell Block C, Coral Deep, Sunken Atlantis, Neon Jackpot, Crater Moon, Red Mesa, Solar Flare.
- **FINISH THEM!**: at 0 HP the winner gets one free shot. A headshot is a Fatality, a direct hit is a Brutality, and a bounce or special hit is a Style Shot. All finishers are cartoon (the loser twinkles away as a star) with no gore.
- **Campaign** of 10 levels. Each level unlocks the next, and you earn 1–3 stars depending on how much HP you keep.
- **Chaos Coins** for wins, headshots, finishers, special hits, jackpot slot machines, level clears and challenges. Spend them on trails, skins and fighters. There are no real-money purchases.
- **Offline-first**. Campaign, quick match vs AI (4 difficulties), local 2-player, saving and settings all work in airplane mode. The menu shows OFFLINE MODE instead of an error.
- **Online multiplayer** for two phones over Wi-Fi or a hotspot: create or join a room, ready check, fighter and arena select, synced turns, shots, specials, damage, terrain and victory, plus disconnect handling.
- **Local save** with ConfigFile at `user://save.cfg`.
- **Mobile UI**: big buttons, a pause menu, a sound toggle, and handling for the Android back gesture.
- **Tests**: 155 automated unit tests plus end-to-end autotests (AI match, touch input, two-instance network match).

## How to play (controls)

| Action | Touch control |
|---|---|
| Aim and fire | Put your finger **anywhere** on the battlefield and **drag back** like a slingshot. The farther you drag, the more POWER. The drag direction sets the ANGLE. **Release** to fire. Drag back to your start point to cancel. |
| Use the special | **Tap anywhere** while your signature projectile is flying. The chip at the bottom shows when a special is ready. Specials recharge every other turn. |
| Change weapon | Tap one of the 4 weapon buttons at the bottom. |
| Walk | Hold **<** or **>** at the bottom left. Walking uses fuel, which refills every turn. |
| Pause | **II** button at the top, or the Android back gesture. |

**Goal:** bring the enemy to 0 HP, then land the FINISH THEM shot for bonus coins. The game never shows your previous angle or power. Watch where each shot lands and adjust.

**Unlocking:** level 1 is open from the start. Clearing level *n* unlocks level *n+1* and saves at once. Beating a level's boss also unlocks that fighter. Stars: 3★ means you won with at least 70% HP, 2★ at least 35%, 1★ any win.

## Offline and online modes

- **Offline** (no internet needed): Campaign, Quick Match (vs AI: Easy, Normal, Hard, Brutal) and Local 2P (pass the phone).
- **Online** (two phones on the same Wi-Fi, or one phone's hotspot):
  1. Phone A: **MULTIPLAYER → CREATE ROOM**. It shows `Room IP: 192.168.x.x`.
  2. Phone B: **MULTIPLAYER**. Tap Phone A's room in the list, or type the IP and tap **JOIN**.
  3. Both players pick a fighter and tap **READY**. The host picks the arena and taps **START MATCH**.
  4. The screen always shows **YOUR TURN**, **OPPONENT'S TURN** or **WAITING FOR OPPONENT…**.

  With no network, the menu shows **OFFLINE MODE** and the online screen explains what is needed. A failed join or a dropped connection shows a clear message and returns to the menu. The app never crashes or freezes. See [docs/MULTIPLAYER.md](docs/MULTIPLAYER.md) for the architecture.

## How to build

### Requirements (all free / open source)

| Software | Version used | Why |
|---|---|---|
| Godot Engine (standard, not .NET) | 4.7.2-stable | Game engine |
| Godot export templates | 4.7.2 | Android export |
| OpenJDK (Eclipse Temurin) | 17 | Android signing/export |
| Android SDK (platform-tools, build-tools 34+, platform 34+) | from Android Studio | Android export |
| Python 3 + numpy, scipy, Pillow *(optional)* | 3.11 | Regenerate art (`tools/pixel_art/*.py`) and audio (`tools/gen_audio.py`) |
| Git | 2.46 | Version control |

### Run on a computer

1. Open Godot 4.7 → **Import** → choose this folder's `project.godot` → **Import & Edit**.
2. Press **F5**. With *Emulate Touch From Mouse* on, the mouse drag works like a finger.

### Export the Android APK

1. In Godot: **Editor → Manage Export Templates → Download and Install** (once).
2. **Editor → Editor Settings → Export → Android**. Set the **Java SDK Path** (JDK 17) and the **Android SDK Path**. Godot uses a debug keystore for test builds.
3. **Project → Export → Android** (the preset is already configured in `export_presets.cfg`: package `com.itsd85.chaosballistics`, landscape, arm64 + armv7, INTERNET / NETWORK / WIFI permissions).
4. **Export Project** → `build/ChaosBallistics.apk`.

Command line (same result):

```bash
godot --headless --export-debug "Android" build/ChaosBallistics.apk
```

### Install on an Android phone

- **Copy the APK** to the phone (USB, Google Drive, Bluetooth), open it, and allow **Install unknown apps** when asked. Or:
- **USB**: enable *Developer options → USB debugging*, connect the phone, then run `adb install -r build/ChaosBallistics.apk`, or click the Android icon at the top-right of the Godot editor.

## Download

_Link to the v1.0 GitHub release APK._ (Don't commit the APK. Attach it to the release.)

## Project structure

```text
project.godot / export_presets.cfg / icon.svg
scenes/
  main/boot.tscn            first scene (loads save, routes autotests)
  menus/                    title, main_menu, level_select, character_select, quick_match,
                            weapons, shop, settings, how_to_play, credits, result
  gameplay/battle.tscn      battlefield (Background, Terrain, Ambient, Characters, AimGuide,
                            Projectiles, FX, Camera, HUD)  + hud.tscn, pause_menu.tscn
  characters/character.tscn reusable fighter (with HealthComponent)
  projectiles/projectile.tscn reusable projectile view (pooled)
  terrain/terrain.tscn      reusable destructible terrain view
  multiplayer/lobby.tscn    online lobby
scripts/
  core/        game_db (registry + campaign), session (match setup), audio_manager,
               scene_router (fades + back button), boot
  data/        WeaponData, CharacterData, ArenaData (Resource classes, @export properties)
  gameplay/    sim_world (deterministic physics), damage_calc, turn_manager, rewards,
               ai_brain, fighter_state, battle (scene controller), battle_camera, aim_guide
  characters/  character (sprite-sheet view), fighter_sprites (frame table), health_component
  projectiles/ projectile_state, projectile_view
  terrain/     terrain_gen, terrain_view, obstacle_state, arena_background, arena_ambient
  save/        save_manager (ConfigFile in user://)
  networking/  net_manager (ENet host/join, LAN discovery, RPC events)
  ui/          ui_theme (theme + widget factory), hud, pause_menu, every menu screen,
               components/ (ArcadeBackdrop, CharacterPortrait, WeaponIcon, HealthBar, WindIndicator, StarRow, ...)
  effects/     fx_layer (pooled particles, rings, lightning, floating text)
resources/
  characters/*.tres  18 fighters (each with its signature WeaponData)
  weapons/*.tres     shared weapons
  arenas/*.tres      10 arenas
assets/
  characters/        <id>_sheet.png (34 frames, 56x56) + <id>_portrait.png (64x64)
  terrain/           <arena>_bg/_fx/_fill/_crust.png + obstacles/
  projectiles/       one sprite per weapon
  effects/           explosion, spark, dust, smoke sprite sheets
  ui/                9-slice panels, buttons, icons, logo, fonts (Press Start 2P, Silkscreen - SIL OFL)
  audio/*.wav        original synthesized SFX + music (tools/gen_audio.py)
  shaders/           fighter palette shader (skins, hit flash, locked silhouette)
tests/               unit tests, test runner, touch probe, screen tour
tools/gen_audio.py   music + sound synthesizer
tools/pixel_art/     pixel-art generator (pixkit.py, fighters.py, stages.py, props.py)
docs/                GDD, credits, multiplayer, testing, playtest kit
```

Autoloads: `GameDB`, `SaveManager`, `Session`, `AudioManager`, `UITheme`, `Net`, `SceneRouter`.

## Testing

```bash
godot --headless res://tests/test_runner.tscn             # 155 unit tests
godot --headless -- --autotest=ai_match                   # full AI-vs-AI match
godot --headless -- --autotest=touch                      # injected touch aiming
godot --headless -- --autotest=host &                     # two-instance online match
godot --headless -- --autotest=client --ip=127.0.0.1
```

Details and the manual device checklist are in [docs/TESTING.md](docs/TESTING.md).

## Playtest results

_Top 3 findings and fixes go here after the Week 5 playtest. Use [docs/PLAYTEST.md](docs/PLAYTEST.md) and `docs/playtest/`._

## Credits

See [docs/CREDITS.md](docs/CREDITS.md). Short version: the engine is Godot (MIT). The fonts are Press Start 2P and Silkscreen (SIL OFL). All code, pixel art and audio are original to this project.

## Paper

[docs/paper.pdf](docs/paper.pdf) (IEEE format). The source and build steps are in [docs/paper/](docs/paper/).
