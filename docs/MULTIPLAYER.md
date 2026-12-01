# Multiplayer architecture

Chaos Ballistics uses **Godot's high-level multiplayer API with `ENetMultiplayerPeer`** (MIT, built into Godot). It follows *Option A – Host & Join* from the lab guide. There is no dedicated server: one phone hosts and the other joins over the same Wi-Fi or a phone hotspot.

## Components

| Piece | File | Role |
|---|---|---|
| `Net` autoload | `scripts/networking/net_manager.gd` | Creates and joins rooms, finds rooms on the LAN, syncs the lobby, sends match events with RPCs, and detects disconnects |
| Lobby screen | `scripts/ui/lobby_screen.gd` | Create/Join UI, room list, manual IP, fighter and arena pick, ready states, start |
| Battle | `scripts/gameplay/battle.gd` | Sends and receives turn events and runs the shared simulation |
| `SimWorld` | `scripts/gameplay/sim_world.gd` | Deterministic physics. Both phones simulate the same shot from the same inputs |

All RPC methods live on the `/root/Net` autoload, which exists at the same path on both phones. Scenes listen to `Net` signals, so changing scenes can never break an RPC path.

## Connection flow

```text
HOST                                   GUEST
CREATE ROOM -> ENet server :7777
broadcast "chaos_ballistics" room      listens on UDP :7778 -> room list
  every 1 s on UDP :7778               (or types the host IP)
                                       ENet client -> host:7777  (6 s timeout)
                <- _rpc_hello(name, fighter, protocol)
version check / room full check
_rpc_lobby(lobby) ->                   (both see players, fighters, READY, arena)
             <- _rpc_choice(fighter, ready)
set_arena(id) -> _rpc_lobby
both READY -> START
_rpc_start({seed, arena, chars, names}) -> both load the battle scene
```

## Match synchronization (what is sent)

| Event | Direction | Data | Channel |
|---|---|---|---|
| `turn_begin` | host → both | `{slot, turn, wind, finish, victim, snap}`. `snap` holds HP, positions, status, obstacle HP and terrain heights | reliable |
| `shot` | shooter → other | `{turn, w (weapon index), a (angle), p (power), x (walk position)}` or `{skip:true}` | reliable |
| `ability` | shooter → other | `(turn, frame)`, the flight frame when the special triggers | reliable |
| `move` | walker → other | `(slot, x, facing)` about 12 times per second while walking | unreliable ordered |
| `match_over` | host → both | `{winner, finish}` | reliable |

The game **does not send projectile positions every frame.** Both phones run `SimWorld` (fixed 60 Hz steps, 4 substeps each) from the same shot inputs and see the same flight. Mid-air specials are scheduled at an exact flight frame, 3 frames ahead of the tap, so both phones trigger them on the same frame.

**Host authority.** When a shot settles, the host decides the next step with `TurnManager.decide_after_shot` (next turn, FINISH THEM, or match over). It then sends `turn_begin` with a full **snapshot**: about 2 KB with terrain heights, HP, positions and status effects. The guest applies it, so even a tiny floating-point difference between phones can never pile up. The host alone decides the winner. If a guest's animation is still running when a host message arrives, the message is queued and applied after the animation.

## Disconnects and errors

| Situation | What the player sees |
|---|---|
| No Wi-Fi when opening Multiplayer | Main menu badge **OFFLINE MODE** and an explanation dialog. No error spam |
| Wrong or invalid IP | "is not a valid IP address" message |
| Host not reachable (6 s) | "Cannot reach the host. Check that both phones are on the same Wi-Fi…" |
| Versions differ / room full | The guest is told why and returned to the join screen |
| Opponent leaves mid-match | **CONNECTION LOST** dialog → main menu |
| Host leaves | "The host closed the room or lost connection." → main menu |

## Ports and permissions

- TCP/UDP **7777** carries the ENet game traffic. UDP **7778** carries the room broadcast. Some school and guest Wi-Fi networks block device-to-device traffic. If so, use a phone hotspot.
- The Android permissions `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE` and `CHANGE_WIFI_MULTICAST_STATE` are set in `export_presets.cfg`.

## Testing it

- Automated: `godot --headless -- --autotest=host` and `godot --headless -- --autotest=client --ip=127.0.0.1` play a complete AI-vs-AI online match between two separate processes. Both must print the same `AUTOTEST OK: winner=… hp=[…]` line.
- Unit tests (`tests/test_network.gd`): snapshot round-trip through `var_to_bytes`, identical results from identical inputs (lockstep), same seed gives the same map, message sizes, and invalid IP handling.
- On phones: follow the checklist in [TESTING.md](TESTING.md).

## Limitations (student-project scope)

- LAN only (same Wi-Fi or hotspot). Internet matchmaking (Option B, Nakama) is not included.
- Two players per room. No spectators. No reconnecting to a match in progress.
- Online results do not affect offline campaign unlocking (as the lab guide suggests).
