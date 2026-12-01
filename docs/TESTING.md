# Testing

## 1. Automated unit tests (155 checks)

```bash
godot --headless res://tests/test_runner.tscn
```

The runner prints `PASS`/`FAIL` per suite and exits with code 0 only if everything passed. It uses a separate save file (`user://test_save.cfg`), so real progress is never touched.

| Suite | What it proves |
|---|---|
| `test_damage.gd` | Zone multipliers (head 2×, body 1×, legs 0.7×), splash falloff, self-damage halved, knockback direction and strength, a real knockback moves the fighter, star thresholds |
| `test_headshot.gd` | Hitbox geometry (head circle at -80 radius 14, body -66..-40, legs -40..0, matching the pixel sprites at 1 px = 2.5 units; miss). Projectiles fired at head, body and leg height produce the right zone and damage. A HEADSHOT event is emitted |
| `test_projectile.gd` | Terrain collision and craters, bouncing, wind changes the landing point, more power goes farther, Moon gravity goes farther, **determinism**, split special, special cooldown, Transmutation raises terrain, volcano collapse, lava damage, slot machines block shots and pay coins, steel ricochet |
| `test_progression.gd` | Only level 1 is unlocked at start. Clearing *n* unlocks *n+1*. A locked level can't be completed. Best stars are kept. There is a cap at the last level. A boss unlocks its fighter. Buying fighters |
| `test_save.gd` | Save → wipe memory → load restores levels, stars, coins, fighter, settings, cosmetics and stats. The file exists in `user://`. A missing or corrupted file falls back safely |
| `test_rewards.gd` | Coin totals for win and loss, headshots, specials, finishers, level first clear vs replay, slot machine coins, finisher classification, spending, challenges |
| `test_turns.gd` | Turn order and signals, phases, next/finish/over decisions, double KO, host-forced turns |
| `test_network.gd` | A snapshot survives `var_to_bytes` and applies exactly. The same seed gives the same map. Identical inputs with a special frame give identical worlds (lockstep). Message sizes. An invalid IP gives an error instead of a crash. The network check is safe offline |
| `test_ai.gd` | AI plans are valid. Brutal AI hits a target at 600 px in at least 3 of 4 tries |

Latest result: **155 passed, 0 failed.**

## 2. End-to-end autotests

| Command | Checks |
|---|---|
| `godot --headless -- --autotest=ai_match` | A full AI-vs-AI match on Magma Peak runs to the end, including the FINISH THEM phase, with no script errors. Prints `AUTOTEST OK: winner=… finish=…` |
| `godot --headless -- --autotest=touch` | Injects real touch events. A tap on the pause button doesn't fire. Drag-and-release fires with the right angle and power. A mid-air tap triggers the special. The turn passes |
| `godot --headless -- --autotest=host` **and** `godot --headless -- --autotest=client --ip=127.0.0.1` | Two separate game processes connect over ENet, ready up, start and play a full online match. Both print the **same** winner and HP |
| `godot --resolution 1280x720 -- --autotest=tour --shots=<folder>` | Opens every screen and every arena and saves screenshots for visual review |

### Android emulator smoke test (done during development)

The debug APK was installed on an Android 16 emulator (Pixel-class AVD, 2400×1080, ARM translation, host GPU). It installed, launched in landscape, rendered the title screen, opened the main menu with a tap, detected the network (`ONLINE READY`), and loaded Campaign Level 1 with its goal card.

- **Bug found and fixed:** the title screen ignored taps on Android. The full-screen animated background swallowed the touch. The fix: `MenuBackground` now uses `MOUSE_FILTER_IGNORE`, and the title listens in `_input`.
- Note: the emulator's software GPU (SwiftShader) can't link Godot's GLES3 shaders and shows a blank screen. Use `-gpu host` or a real phone.
- The emulator runs ARM code through translation, so it is very slow. Judge performance only on a real phone.

## 3. Manual device checklist (fill in on real phones)

| Test | Phone 1 (model, Android) | Phone 2 (model, Android) |
|---|---|---|
| App installs and opens | | |
| Layout fits the screen, nothing cut off (notch / rounded corners) | | |
| Drag-to-aim, mid-air tap, walk buttons respond | | |
| Clear level 2, force-close the app, reopen: level 3 still unlocked (R5) | | |
| Airplane mode: launch, campaign, quick match, local 2P (R6) | | |
| Main menu shows OFFLINE MODE with Wi-Fi off. Multiplayer shows a message, not a crash (R8) | | |
| Online match between the two phones, result on both (R7) | | |
| Turn off Wi-Fi on one phone mid-match: the other shows CONNECTION LOST (R8) | | |
| Android back gesture opens pause / goes back | | |
| Sound on/off and volume work | | |
| Frame rate smooth (no visible stutter) | | |
| Battery / heat fine after 10 minutes | | |

## 4. Requirement → evidence map (lab R1–R10)

| Req | Where |
|---|---|
| R1 ≥5 levels, each harder or different | 10 campaign levels (`GameDB.CAMPAIGN`), see GDD §5 |
| R2 Goal shown on level start | Battle intro card: "LEVEL n: … GOAL: …" plus the arena mechanic |
| R3 Win/lose + result screen + Retry/Next/Menu | `result_screen.gd` |
| R4 Locked levels show a lock and can't be opened | `level_select.gd` (padlock, disabled button), `SaveManager.complete_level` guard, tests |
| R5 Progress survives closing the app | `save_manager.gd` (ConfigFile in `user://`), `test_save.gd` |
| R6 Offline in airplane mode | No network code runs offline. Campaign, Quick, Local 2P |
| R7 Two phones play one match | `net_manager.gd`, `lobby_screen.gd`, two-instance autotest |
| R8 Offline/Online selection + clear error | Main menu sections and badge, connection error dialogs |
| R9 Real phone, fixed orientation, touch | Landscape APK, drag/tap controls |
| R10 Title, pause, sound toggle, readable text | Title screen, pause menu (sound toggle), Settings (large text) |
