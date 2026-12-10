# Playtest kit – Chaos Ballistics

Goal: at least **5 players outside the team** play for 15–20 minutes each. The team collects feedback with the forms below, fixes the top problems, and retests with at least 2 new players.

## Procedure

1. **Prepare:** a charged phone with a fresh install (Settings → Reset all progress), a second phone for online, and copies of the forms below (printed, Google Form, or `docs/playtest/*.csv` in LibreOffice Calc). Get consent first. Testers under 18 need a parent's or guardian's consent.
2. **Brief in one sentence only:** "Please play as you normally would and say out loud what you are thinking." Don't explain the controls.
3. **Play:** campaign Levels 1–3 offline, then one online match against a team member.
4. **Observe silently** and fill in the observation sheet. Help only if the player is stuck for more than 2 minutes, and write down that you helped.
5. The player fills in the feedback form right after playing.
6. Use codes (T1, T2, …). Never record names, faces or phone numbers (RA 10173, Data Privacy Act).

## Observation sheet (team)

| Tester | Level | Cleared? (yes/no) | Attempts to clear | Time to clear (min:sec) | Where they got stuck or confused | Quotes said out loud | Bugs seen | Helped? |
|---|---|---|---|---|---|---|---|---|
| T1 | 1 | | | | | | | |
| T1 | 2 | | | | | | | |
| T1 | 3 | | | | | | | |
| T1 | Online | | | | | | | |

Also note: Did they find drag-to-aim without help? Did they discover the mid-air special tap? Did they react to the wind arrow?

## Player feedback form

**Tester information:** Age range ☐ under 18 ☐ 18–24 ☐ 25+   How often do you play mobile games? ☐ Daily ☐ Weekly ☐ Rarely

**Part A – Rate each statement** (1 = Strongly Disagree, 2 = Disagree, 3 = Neutral, 4 = Agree, 5 = Strongly Agree)

| # | Measure | Statement | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|---|---|
| 1 | Enjoyment | The game was fun to play. | | | | | |
| 2 | Ease of learning | I understood the goal of each level without help. | | | | | |
| 3 | Aiming difficulty | Aiming (drag back and release) was easy to learn. | | | | | |
| 4 | Aiming difficulty | Remembering and adjusting my angle/power felt fair and satisfying. | | | | | |
| 5 | Difficulty | Each level felt a little harder than the last, but fair. | | | | | |
| 6 | Replayability | Unlocking the next level and fighters made me want to keep playing. | | | | | |
| 7 | UI clarity | The win/lose result screen clearly showed how I did. | | | | | |
| 8 | UI clarity | Text, buttons, HP, wind and power were easy to read and tap. | | | | | |
| 9 | Character appeal | The characters were funny and appealing. | | | | | |
| 10 | Terrain variety | The arenas felt different from each other and changed how I played. | | | | | |
| 11 | Offline | Offline mode worked smoothly. | | | | | |
| 12 | Multiplayer | Joining an online match was easy. | | | | | |
| 13 | Multiplayer | The online match felt responsive (little or no lag). | | | | | |
| 14 | Polish | The graphics, sound and effects fit the game. | | | | | |
| 15 | Stability | The game ran without crashes or freezes. | | | | | |
| 16 | Replayability | I would play this game again. | | | | | |
| 17 | Overall satisfaction | I would recommend this game to a friend. | | | | | |

**Part B – Open questions**

1. What did you enjoy most?
2. What was confusing?
3. Which character was your favorite? Why?
4. Which terrain/arena was your favorite? Why?
5. Was aiming difficult? What would make it easier or more satisfying?
6. Which level was too easy or too hard? Why?
7. Did anything not work as you expected (bugs, glitches)?
8. What would you improve?
9. Overall rating: ☆ ☆ ☆ ☆ ☆ (circle 1–5 stars)

## Analysis

1. Average and standard deviation per statement. Report as *M = 4.1, SD = 0.7, n = 7*. **Any item below 3.5 is a problem area.** Interpretation: 4.20–5.00 strongly agree, 3.40–4.19 agree, 2.60–3.39 neutral, 1.80–2.59 disagree, 1.00–1.79 strongly disagree.
2. Per level: completion rate (cleared ÷ tried) and average attempts. A level cleared by fewer than 60% of players, or needing more than 4 attempts on average, is probably too hard, unless it is the final boss.
3. Group open answers into themes (controls, difficulty, clarity, bugs, online, art/sound, characters) and count the mentions.

## Action plan (fill in)

| Issue found | Testers who reported it (of 5+) | Severity (Critical / Major / Minor) | Planned fix | Fixed? | Result after retest |
|---|---|---|---|---|---|
| _example_: didn't know you can tap mid-flight for the special | 4 | Major | Bigger pulsing TAP! chip + tutorial page | Yes | 2 of 2 new testers used a special |
| | | | | | |
| | | | | | |

Severity guide: **Critical** means a crash, lost progress, or a level that can't be finished. **Major** means a confusing goal, unfair difficulty, or online failing often. **Minor** means cosmetic issues, typos, or small sound issues.

## Tuning knobs for fixes (where to change things)

| Problem | Change |
|---|---|
| Aiming too hard | `aim_guide` default in `save_manager.gd`, frames in `battle.gd::_update_aim`, `MAX_DRAG` in `battle.gd` |
| A level too hard | `ai` / `enemy_hp` in `GameDB.CAMPAIGN`, `ERRORS` in `ai_brain.gd` |
| A weapon too strong | its `.tres` in `resources/characters/` or `resources/weapons/` |
| Wind too strong | `wind_max` in `resources/arenas/*.tres`, `WIND_ACCEL` in `sim_world.gd` |
| Stars too strict | `DamageCalc.stars_for_hp` |
