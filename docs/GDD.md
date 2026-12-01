# Chaos Ballistics

Team: _(names)_        Platform: Android        Orientation: landscape

## 1. Pitch (one sentence)

A turn-based artillery game where the player drags back to aim, reads the wind and remembers each shot, to hit a cartoon rival with ridiculous projectiles before the rival hits back.

## 2. Genre and target players

Turn-based physics artillery / party game. For casual-to-competitive players aged 10+ who like short duels on one phone or between two phones.

## 3. Core mechanic and touch controls

Every few seconds the player drags back from anywhere on the screen like a slingshot. The drag length sets the **power** (0–100%) and the drag direction sets the **angle** (0–180°). Releasing fires. While the signature projectile flies, a **tap** triggers its special. The player can hold **< >** to walk a short distance first. The game never shows the previous angle or power, so players must remember and adjust. Explosions dig craters and knock fighters back, which changes the next shot.

## 4. Goal, win condition, lose condition

- **Goal:** reduce the opponent's HP to 0. Then take the free FINISH THEM shot (headshot = Fatality, direct hit = Brutality, bounce or special = Style Shot) for bonus coins.
- **Win:** the opponent reaches 0 HP and the finishing shot has resolved.
- **Lose:** your fighter reaches 0 HP (lava burns, self-splash and knockback count). If both reach 0 HP it is a draw, which counts as a loss in the campaign.

## 5. Level plan

| Lvl | Arena | Goal | What is new or harder | Enemy / AI / HP |
|---|---|---|---|---|
| 1 | Recess Rumble (school) | Defeat Pip the Brave | Learn to aim. Calm wind. Desks and lockers block shots | Pip / Easy / 80 |
| 2 | Dune Sea | Defeat Robin Hood | **Strong wind** (up to 9) | Robin / Easy / 90 |
| 3 | Magma Peak | Defeat Thor | **Lava** burns, blasted cliffs **collapse**, high central mountain | Thor / Normal / 100 |
| 4 | Cell Block C | Defeat the Prison Butcher | **Steel walls ricochet** shots, no wind | Butcher / Normal / 100 |
| 5 | Coral Deep | Defeat Sunny Gills | **Underwater**: lower gravity and heavy drag | Sunny Gills / Normal / 110 |
| 6 | Sunken Atlantis | Defeat Poseidon | **Currents** push shots sideways | Poseidon / Hard / 110 |
| 7 | Neon Jackpot | Defeat Vex Nocturne | **Slot machines** block shots and pay coins | Vex / Hard / 115 |
| 8 | Crater Moon | Defeat Morpheus | **Very low gravity**, so power must drop a lot | Morpheus / Hard / 120 |
| 9 | Red Mesa | Defeat Max Alloy | Reduced gravity, wind and cliffs | Max Alloy / Brutal / 125 |
| 10 | Solar Flare | FINAL BOSS: defeat Zeus | **Heat columns** lift shots, plasma sea, floating platforms | Zeus / Brutal / 140 |

There is no time limit per level. Offline turns have an optional 30-second timer (on by default in Settings, always on online).

## 6. Unlocking rule

Level 1 is open. Clearing level *n* unlocks *n+1* and saves at once, before the result screen. Stars: 3★ means you won with at least 70% HP, 2★ at least 35%, 1★ any win. The best stars are kept. Each campaign boss becomes a playable fighter after it is beaten. Two more fighters can be bought with Chaos Coins.

## 7. Offline mode

The solo campaign is played against a computer opponent that gets stronger every level. The AI tests real shots in an invisible copy of the physics and then adds aiming error that depends on difficulty. Quick Match is you vs the computer with any arena and difficulty. Local 2P is two players passing one phone. Everything works in airplane mode.

## 8. Online mode

Turn-based **versus** on two phones on the same Wi-Fi or hotspot, using Godot ENet with one phone as host. Only events are sent: turn start with a state snapshot, shot inputs (weapon, angle, power, position), the special's trigger frame, walking position and the result. The host is authoritative for turns and for the winner. Online results don't affect campaign unlocking. Details: `docs/MULTIPLAYER.md`.

## 9. Screens list

Title, Main menu (offline/online mode selection), Level select (world map with locks and stars), Level briefing, Character select, Quick Match / Local 2P setup, Battle (HUD), Pause, Result (stars, coins, Retry/Next/Menu), Lobby (create/join/room), Weapons codex, Shop (trails, skins, challenges), Settings, How to play, Credits.

## 10. Art and sound style + asset sources and licenses

The art style is premium retro arcade pixel art inspired by 2D fighting games. It renders at a native 640x360 with integer scaling and nearest filtering. It has detailed fighter sprites with frame-by-frame animation, layered animated stages, sprite-sheet effects, hit-stop and impact frames, and a metallic arcade HUD. All art is original and was authored with `tools/pixel_art/`. The audio is a dark, high-energy fighting-game soundtrack (menu, battle, boss, victory and defeat themes) plus heavy impact effects, synthesized by `tools/gen_audio.py` (original, CC0). The fonts are Press Start 2P and Silkscreen (SIL OFL). See `docs/CREDITS.md`.

## 11. Risks and simpler fallbacks

| Risk | Fallback used |
|---|---|
| Physics differing between phones online | Deterministic fixed-step simulation, plus a host snapshot every turn that corrects any drift |
| School Wi-Fi blocks device-to-device traffic or broadcasts | Manual IP entry, or a phone hotspot |
| Too much content to draw by hand | Parametric procedural character renderer: one function draws all 18 fighters |
| Low-end phone performance | Compatibility renderer, heightmap terrain mesh rebuilt only on change, pooled particles and projectile views, no GPU particles |
| Aiming too hard for new players | Short trajectory-dot guide (adjustable in Settings), a tutorial hint in level 1, easy first levels |
