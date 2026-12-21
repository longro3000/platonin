# Chapter 4 Prison Depths Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build chapter 4's piece 1: the deeper prison mazes 4-6 and 4-7, the Super Guard semi-boss at 4-8 (two phases, only a Hook from above hurts him, his phase-2 charges crumble the ledges), and Kasumi, who is freed from his cage and retraces Hopmaru's steps to the exit.

**Architecture:**
- The Super Guard is a `Boss` like the Gate Warden and Kagari. His fight logic lives in a pure `SuperGuardBrain`, and his guard lives in a pure `SuperGuardRules`. His body is a `CharacterBody2D` scene with a hookable hurtbox.
- Kasumi is a sprite node driven by a pure `FollowTrail`. The trail replays Hopmaru's recorded position, facing and motion pose 0.5s late.
- 4-6 and 4-7 are text-grid mazes from `tools/levels/make_chapter4.py`. New Python route rules make them deep.
- 4-8 is a hand-built scene, as 3-7 is. Its `BossArena` frees a cage instead of teaching a skill.

**Tech Stack:** Godot 4.7 GDScript, GUT 9.7.1 (unit + integration), Python 3 unittest for the level generator, and headless e2e scripts. All of them run through `./run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-20-chapter-4-prison-depths-design.md`. It extends `docs/superpowers/specs/2026-12-10-chapter-4-temple-prison-design.md`; every prison rule there still binds 4-6 and 4-7.

## Global Constraints

**Files and code style**
- Every code file starts with two `# ABOUTME: ` lines. Comments are evergreen. Never remove a comment unless it is provably false. No names with "new", "improved" or "enhanced".

**Tests**
- Strict TDD: a failing test first, then the code.
- Test output must be pristine. An expected error is captured and asserted, never left printed.
- No mock modes: tests use real scenes, real input events and real resources.

**Commits**
- Conventional imperative commits ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Commit and push to `main` after each task once its tests pass.
- NEVER use `--no-verify`, `--no-hooks` or `--no-pre-commit-hook`.
- Implementers never dispatch subagents.

**Art**
- Text pixel grids in `art/*.pxl`, registered in `scripts/sprite_builds.gd`, then built with `godot --headless -s res://tools/build_sprites.gd`. All art is original.
- Kasumi has **no ponytail and no yellow ribbon**.

**The Super Guard's numbers** (all in `resources/super_guard_tuning.tres`)
- `max_hp` 16. Phase 2 at half his maximum (`Boss.PHASE_TWO_AT` 0.5 of the current max).
- Stagger after a Hook strike from above: 1.0s.
- Shuriken chip him for 1.
- Display name "Super Guard". The `called` field is "the Super Guard", so the lost-run banner reads "Run lost - the Super Guard grows stronger".

**What his guard blocks**
- Blocked from every side: slash, spin, dash slash, spear charge, dive strike, and a Hook from the side. Each blocked hit shows the monk's block flash (`GuardAura.block`) and does no damage.
- "From above" means Hopmaru's position when the Hook caught him was higher than the top of the Super Guard's helmet.
- The stagger never opens his guard.

**Phase 2 and the ledges**
- He charges the wall under Hopmaru's ledge whenever Hopmaru stands on a ledge.
- The first charge into a ledge cracks it; the second crumbles it.
- Of the 5 ledges, the highest never breaks. A charge into its wall only shakes it.
- A crumbled ledge stays gone until a lost run or a reset.

**Kasumi**
- Plays 0.5s behind Hopmaru and stops about 20px behind him when he stands still.
- Never collides, is never hit, and is never a Hook target. She draws behind Hopmaru.
- Blinks back in a smoke puff when Hopmaru teleports.
- Freed with the card text "Kasumi joins you!". In piece 1 she follows only in 4-8.

**The Hook**
- `hook_reach` 260 and `hook_cone_degrees` 50 do not change. The 4-8 geometry fits them.

**Chapter rules**
- `foe_pace` stays 0.65.
- Never fewer enemies than the level before, with boss-fight levels excepted. 4-8 counts as a boss-fight level.
- `chapter_4.tres` `boss_level` stays `""`.

**Darkness and size**
- 4-6 darkness 0.75, 4-7 darkness 0.9. 4-8's arena is lit by braziers.
- 4-6 and 4-7 stay within 4-4/4-5's size range: about 4.5-5 screens wide by 3-4.5 tall.

**Deeper mazes (4-6 and 4-7)**
- The goal is unreachable with every iron gate shut.
- At least one lever the way on needs sits off the lantern path.
- The full route changes vertical direction at least 3 times and reverses horizontal direction at least twice.
- There is a loop: a lever or breakable wall opens a shortcut back to a passed junction.
- Every dead end holds a lever, a guard pack or a breakable wall.
- Lanterns light the full route, levers included.

## Review Focus

The five failures most likely to bite a player. Each one has a test in the task that owns the code:

1. **A Hook that catches him while Hopmaru stands level beside him, then pulls in.** It must be blocked, with no damage and no stagger, even though the pull ends at contact. Test: Task 2 `test_a_side_hook_is_blocked`.
2. **Hopmaru on a ledge as it crumbles.** He falls with it, takes no damage from the fall, and is not left standing on air. Test: Task 3 `test_standing_on_a_crumbling_ledge_drops_him`.
3. **Kasumi after a pit respawn mid-air, or a reset.** She must blink to him and must not walk the old path across the level. Test: Task 4 `test_a_teleport_blinks_her_to_him`.
4. **A lost run at 4-8.** The ledges come back, the cage is closed, Kasumi is gone and phase 2 is at half of the larger maximum. Test: Task 7 `test_a_lost_run_restores_the_arena`.
5. **The Super Guard's hurtbox joining the `enemies` group.** It must not break counts or scenery checks that assume every member is an `Enemy`. Test: Task 2 `test_level_enemy_checks_ignore_the_boss_hurtbox`.

---

### Task 1: The Super Guard's rules, brain and tuning

**Files:**
- Create: `scripts/super_guard_rules.gd`, `scripts/super_guard_brain.gd`, `scripts/super_guard_tuning.gd`, `resources/super_guard_tuning.tres`
- Test: `tests/unit/test_super_guard_rules.gd`, `tests/unit/test_super_guard_brain.gd`

**Interfaces:**
- Produces:
  - `class_name SuperGuardRules`, static:
    - `blocks(kind: StringName, hook_from_above: bool) -> bool`
    - `damage_for(kind: StringName, base_damage: int, hook_from_above: bool) -> int`
    - `staggers(kind: StringName, hook_from_above: bool) -> bool`
  - `class_name SuperGuardTuning extends BossTuning`. It adds:
    - `walk_speed`, `charge_windup`, `charge_speed`, `max_charge_time`, `wall_stun_time`
    - `thrust_trigger`, `thrust_windup`, `thrust_reach`, `thrust_active_time`, `thrust_recover`
    - `stagger_time` (1.0), `shuriken_damage` (1)
  - `class_name SuperGuardBrain`:
    - `enum State { WAITING, WALK, WINDUP, CHARGE, WALL_STUN, THRUST_WINDUP, THRUST, RECOVER, STAGGERED, ROAR, DEFEATED }`
    - `_init(tuning: SuperGuardTuning, lost_runs: int = 0)`
    - `max_hp() -> int`
    - `start()`
    - `tick(delta: float, x: float, player_x: float, player_ledge_side: int, hit_wall: bool) -> Array[StringName]`. `player_ledge_side` is 0 when Hopmaru is on the floor or in the air, -1 when he stands on a left-wall ledge, and 1 for a right-wall ledge. Events are `&"charge"`, `&"wall_hit"`, `&"thrust"` and `&"roar"`.
    - `speed_x() -> float`
    - `facing: float`
    - `state: State`
    - `phase: int`
    - `stagger()`
    - `on_hp_changed(hp: int, maximum: int) -> StringName`, which returns `&"roar"`, `&"defeated"` or `&""`
    - `charge_target_side() -> int`

- [ ] **Step 1: Write the failing rule tests** in `tests/unit/test_super_guard_rules.gd`:
  - `test_katana_attacks_are_blocked_from_every_side`: `blocks(k, false)` and `blocks(k, true)` are both true for `&"slash"`, `&"spin"`, `&"dash_slash"`, `&"spear_charge"` and `&"dive_strike"`.
  - `test_a_side_hook_is_blocked_and_one_from_above_is_not`: `blocks(&"hook", false)` is true; `blocks(&"hook", true)` is false.
  - `test_shuriken_chip_for_one`: `blocks(&"shuriken", false)` is false; `damage_for(&"shuriken", 1, false) == 1`.
  - `test_a_hook_from_above_does_full_damage_and_staggers`: `damage_for(&"hook", 2, true) == 2`; `staggers(&"hook", true)` is true; `staggers(&"shuriken", false)` is false.
- [ ] **Step 2: Write the failing brain tests** in `tests/unit/test_super_guard_brain.gd`. Use a tuning made in code from `SuperGuardTuning.new()`.
  - `test_waits_until_started`.
  - `test_charges_at_hopmaru_on_the_floor`: after the walk and wind-up, `state == CHARGE` and `speed_x()` has the sign of `player_x - x`.
  - `test_a_charge_ends_stunned_at_the_wall`: `tick(..., hit_wall=true)` during CHARGE emits `&"wall_hit"`, then `state == WALL_STUN`.
  - `test_in_phase_one_he_waits_under_a_ledge`: with `player_ledge_side = 1` in phase 1, ticking through several seconds never enters WINDUP or CHARGE, and he walks toward `player_x`.
  - `test_in_phase_two_he_charges_the_wall_under_the_ledge`: after `on_hp_changed(8, 16)` returns `&"roar"` and the roar ends, with `player_ledge_side = -1`, he winds up and charges with `speed_x() < 0`, and `charge_target_side() == -1`.
  - `test_thrusts_when_hopmaru_is_close_on_the_floor`: with `abs(player_x - x) < thrust_trigger` and side 0, the next move is THRUST_WINDUP.
  - `test_stagger_interrupts_and_lasts_stagger_time`: `stagger()` sets STAGGERED; after `stagger_time - 0.01`s he is still staggered; after `stagger_time` he is in RECOVER or WALK.
  - `test_phase_two_starts_at_half_of_a_raged_maximum`: with lost_runs 5, `max_hp() == 16 + roundi(16 * 0.1 * 5)` (that is, 24), and `on_hp_changed(12, 24) == &"roar"`.
  - `test_phase_two_windups_are_quicker`: the charge wind-up time in phase 2 equals the phase-1 time × `phase_two_windup_scale`.
  - `test_defeated_at_zero`: `on_hp_changed(0, 16) == &"defeated"` and `state == DEFEATED`.
- [ ] **Step 3: Run them to see them fail.** Run `godot --headless -s addons/gut/gut_cmdln.gd -gselect=test_super_guard`. Expected: they fail with `SuperGuardRules`/`SuperGuardBrain` not found.
- [ ] **Step 4: Implement** the three scripts and `resources/super_guard_tuning.tres`. Model them on `WardenBrain`, `WardenTuning` and `MonkGuard`. The tuning values:
  - `display_name = "Super Guard"`, `called = "the Super Guard"`, an epithet of your choosing (for example "Warden of the Deep Cells")
  - `max_hp = 16`, `skill = &""`, `damage = 1`
  - `stagger_time = 1.0`, `shuriken_damage = 1`
  - `max_rage = 10`, `rage_hp_per_run = 0.1`
  - the charge and thrust numbers are yours: the charge hits harder than a prison guard thrust, and the thrust reach is longer than the katana's
- [ ] **Step 5: Run the tests again.** Same command. Expected: all pass, output pristine.
- [ ] **Step 6: Commit.** `git add scripts/super_guard_* resources/super_guard_tuning.tres tests/unit/test_super_guard_*` then `git commit -m "feat: add the Super Guard's brain and guard rules"` and push.

### Task 2: The Super Guard's body, art and hookable hurtbox

**Files:**
- Create: `scripts/super_guard.gd`, `scripts/super_guard_hurtbox.gd`, `scenes/super_guard.tscn`, `art/super_guard.pxl` (registered in `scripts/sprite_builds.gd`), `assets/sprites/super_guard.png`
- Modify: `scripts/player.gd` (record where the Hook caught)
- Test: `tests/integration/test_super_guard.gd`

**Interfaces:**
- Consumes: Task 1's `SuperGuardBrain`, `SuperGuardRules` and `SuperGuardTuning`.
- Produces:
  - `class_name SuperGuard extends Boss`:
    - `signal wall_struck(side: int)`, where side is -1 for the left arena wall and 1 for the right. It is emitted on every charge's wall hit.
    - `brain: SuperGuardBrain`
    - `helmet_top() -> float`, the global y of his helmet's top
    - `set_player_ledge_side(side: int)`, which the arena calls every frame
  - `class_name SuperGuardHurtbox extends StrikeHurtbox`:
    - it is in group `"enemies"` while he is alive, so the Hook can pick him
    - `var health: Health` returns his parent's health
  - `Player.hook_caught_from() -> Vector2`: Hopmaru's global position at the moment the Hook last caught a ring or a foe.

- [ ] **Step 1: Write the failing integration tests.** Use a small test arena built in the test: floor, two walls, the Super Guard, and the real player scene. Hook strikes use real `hook` and `move_down` input events. Tests:
  - `test_a_hook_from_above_hurts_and_staggers`: Hopmaru stands on a platform 150px above and 40px beside him and presses Down + Hook. Health drops by 2, and `brain.state == STAGGERED`.
  - `test_a_side_hook_is_blocked`: Hopmaru stands on the floor 150px beside him and presses Hook. Health is unchanged, he is not staggered, and his `GuardAura.flash_amount() > 0`.
  - `test_katana_and_dive_strike_are_blocked`: a slash from behind and a dive strike from above each leave health unchanged.
  - `test_a_shuriken_chips_one`.
  - `test_a_staggered_guard_still_blocks_the_katana`.
  - `test_a_charge_into_a_wall_emits_wall_struck_with_its_side`.
  - `test_the_hook_never_picks_him_once_defeated`.
  - `test_level_enemy_checks_ignore_the_boss_hurtbox`: run the existing scenery and reset helpers that iterate the `"enemies"` group against a level holding a `SuperGuard`. They raise nothing. Adapt those helpers if they assume `Enemy`.
- [ ] **Step 2: Run them to see them fail.** Run `godot --headless -s addons/gut/gut_cmdln.gd -gselect=test_super_guard`. Expected: they fail with `super_guard.tscn` missing.
- [ ] **Step 3: Implement.**
  - **Player:** in `_fire_hook`, store `_hook_caught_from = global_position`.
  - **The hurtbox's `take_strike`:**
    - It computes `hook_from_above = player.hook_caught_from().y < guard.helmet_top()`, using the player from group `"player"` (or the way existing code finds him).
    - It calls `SuperGuardRules`. Blocked hits call `GuardAura.block`. Landed hits apply damage the way `GateWarden.take_hit` does: flash, damage number, sparks and shake.
    - A hit that `staggers` calls `brain.stagger()`.
    - A plain `take_hit` counts as `&"shuriken"`, as Kagari does it.
  - **The body:** follow the Gate Warden's scene layout: Visual/Sprite, AttackPivot with ChargeHitbox and ThrustHitbox as `Hazard`, and a Hurtbox.
  - **Art:** the art is original. He is a big prison guard in lacquered armour and blue cloth, with a tall crested helmet and a heavy spear, about the Gate Warden's size. Frames: idle, walk, windup, charge, wall_stun, thrust, stagger, roar, defeated.
  - **Build:** register the art in `SpriteBuilds.SHEETS` and run `godot --headless -s res://tools/build_sprites.gd`.
- [ ] **Step 4: Run the tests again.** Same command, plus `-gselect=test_sprite` (the PNG up-to-date check) and the existing Hook tests: `-gselect=test_hook`. Expected: all pass, output pristine.
- [ ] **Step 5: Commit.** Run `git commit -m "feat: add the Super Guard, hurt only by a Hook from above"` and push.

### Task 3: The cracking ledge

**Files:**
- Create: `scripts/cracking_ledge.gd`, `scenes/cracking_ledge.tscn`, `scripts/ledge_breaks.gd`
- Test: `tests/unit/test_ledge_breaks.gd`, `tests/integration/test_cracking_ledge.gd`

**Interfaces:**
- Produces:
  - `class_name CrackingLedge extends StaticBody2D` (a `@tool` script, so the editor shows its size live):
    - `@export var width: float`, `@export var wall_side: int` (-1 or 1), `@export var unbreakable: bool`
    - `enum State { SOLID, CRACKED, CRUMBLED }`
    - `state() -> State`
    - `strike()`: SOLID → CRACKED → CRUMBLED. On an unbreakable ledge it only shakes.
    - `restore()`
    - `signal crumbled`
  - `class_name LedgeBreaks`, static `pick(sides: Array[int], states: Array[int], unbreakable: Array[bool], struck_side: int, player_ledge: int) -> int`. It returns the index of the ledge a charge into `struck_side` strikes:
    - Hopmaru's ledge (`player_ledge`, -1 for none) when that ledge is on that side;
    - otherwise the lowest-index intact breakable ledge on that side;
    - otherwise -1.

- [ ] **Step 1: Write the failing tests.**
  - Unit, `LedgeBreaks.pick`:
    - `test_picks_hopmarus_ledge_on_the_struck_side`
    - `test_picks_another_intact_ledge_when_he_is_elsewhere`
    - `test_never_picks_a_crumbled_ledge`
    - `test_returns_minus_one_when_nothing_breakable_is_left`
  - Integration:
    - `test_two_strikes_crack_then_crumble` (the collision is disabled once CRUMBLED)
    - `test_an_unbreakable_ledge_never_crumbles` (5 strikes leave it SOLID)
    - `test_restore_brings_it_back`
    - `test_standing_on_a_crumbling_ledge_drops_him`: the real player stands on it, it is struck twice, and within 0.5s `player.is_on_floor()` is false and his health is unchanged.
- [ ] **Step 2: Run them to see them fail.** `-gselect=test_ledge_breaks` and `-gselect=test_cracking_ledge`.
- [ ] **Step 3: Implement.**
  - **The look:** a prison-stone ledge. The cracked state draws in the breakable-wall crack style with a dust puff. Crumbling shakes for about 0.3s, then drops rubble and disables the collision.
  - **Sharing code:** you may share code with `CrumblingFloor` or `BreakableWall`, but do not change their behaviour.
- [ ] **Step 4: Run the tests again.** Expected: pass, output pristine.
- [ ] **Step 5: Commit.** Run `git commit -m "feat: add ledges a charge cracks and crumbles"` and push.

### Task 4: Kasumi and her follow trail

**Files:**
- Create: `scripts/follow_trail.gd`, `scripts/kasumi.gd`, `scenes/kasumi.tscn`, `art/kasumi.pxl` (registered in `SpriteBuilds.SHEETS`), `assets/sprites/kasumi.png`
- Modify: `scripts/player.gd` (`motion_pose()`)
- Test: `tests/unit/test_follow_trail.gd`, `tests/integration/test_kasumi.gd`

**Interfaces:**
- Produces:
  - `class_name FollowTrail`:
    - `_init(delay: float = 0.5, stop_gap: float = 20.0, blink_distance: float = 48.0)`
    - `record(position: Vector2, facing_left: bool, pose: StringName, delta: float) -> bool`, which returns true when this sample is a teleport (more than `blink_distance` from the last), so she should blink
    - `position() -> Vector2`, `facing_left() -> bool`, `pose() -> StringName`
  - `class_name Kasumi extends Node2D`:
    - `follow(player: Player)`, which starts following and appears with a puff
    - `is_following() -> bool`
    - `blinked` signal
    - `caged_pose()`, which shows her sitting caged
  - `Player.motion_pose() -> StringName`: `PlayerAnimation.pick(velocity, is_on_floor(), &"", is_dashing(), wall sliding)`.

- [ ] **Step 1: Write the failing unit tests:**
  - `test_replays_his_path_half_a_second_late`: record 60 samples moving right at 2px per 1/60s. `position()` equals the sample from 30 frames back.
  - `test_stops_short_of_him_when_he_stands_still`: after he stops, she settles `stop_gap` (20px) behind him on the side she came from and never closer.
  - `test_keeps_pose_and_facing_from_the_same_moment`.
  - `test_a_teleport_blinks_her_to_him`: a jump of 200px in one sample returns true, and `position()` is then `stop_gap` behind the new spot. She never walks the old path.
  - `test_starts_at_him_with_no_history`.
- [ ] **Step 2: Write the failing integration tests:**
  - `test_follows_the_player_through_a_jump`: drive real input. Her y dips the same way his did, 0.5s later.
  - `test_she_never_collides_and_nothing_hits_her`: she has no collision objects or areas; a `Hazard` swept over her reports nothing; she is not in `"enemies"`.
  - `test_the_hook_never_picks_her`.
  - `test_she_draws_behind_hopmaru` (her `z_index` is below the player's).
  - `test_a_pit_respawn_blinks_her`: call `player.fall_into_pit(spot)`, and the `blinked` signal fires.
- [ ] **Step 3: Run them to see them fail.** `-gselect=test_follow_trail` and `-gselect=test_kasumi`.
- [ ] **Step 4: Implement.**
  - **Art:** a 16x16 cube kunoichi. Plum-purple top over a dark navy suit, gold sash, mist-grey scarf with long trailing tails, a short tuft of hair, kunai at her hip. Frames: `idle_0`, `idle_1`, `run_0`..`run_3`, `jump`, `fall`, `wall_slide`, `dash_0`, `dash_1`, `caged_0`, `caged_1`, `puff_0`..`puff_3` (mist grey).
  - **Poses:** she plays Hopmaru's motion pose by name. Any pose she lacks falls back to `idle`.
  - **Updates:** she reads her player in `_physics_process`, after the player moves (process priority or `call_deferred`).
- [ ] **Step 5: Run the tests again,** plus `-gselect=test_sprite`. Expected: pass, output pristine.
- [ ] **Step 6: Commit.** Run `git commit -m "feat: add Kasumi, who retraces Hopmaru's steps"` and push.

### Task 5: Deep-maze route rules and level 4-6

**Files:**
- Create: `tools/levels/maze_route.py`, `tools/levels/test_maze_route.py`
- Modify: `tools/levels/make_chapter4.py` (4-6 spec), `resources/chapter_4.tres` (6 levels and 6 map stops), `tests/e2e/routes.gd` (4-6 route), `tests/integration/test_chapter_levels.gd` (chapter 4's level count and darkness rules)
- Generated: `scenes/levels/level_4_6.tscn`

**Interfaces:**
- Produces (Python, pure, over a parsed `Maze`; the flood fill steps through any non-rock cell, and treats `I` cells as rock when `gates_shut`):
  - `reachable(maze, start, goal, gates_shut: bool) -> bool`
  - `path(maze, start, goal) -> list[cell]`, a shortest path with gates open
  - `full_route(maze, lever_order: list[int]) -> list[cell]`: S → each lever in that order → G
  - `vertical_reversals(route) -> int`, `horizontal_reversals(route) -> int`. A reversal is a change of sign among non-zero steps along that axis.
  - `off_path_levers(maze) -> list[int]`: the levers more than 2 cells from `path(S, G)`
  - A level spec may add `"lever_order"` (lever indices in reading order) and `"deep": True`. Deep specs are checked by `DeepMazeTest`.

- [ ] **Step 1: Write the failing Python tests** in `tools/levels/test_maze_route.py`, on small hand-written grids:
  - reachability with gates shut and open
  - reversal counting on a zigzag
  - an off-path lever detected
  - and `DeepMazeTest`, which checks every `"deep"` spec in `make_chapter4.LEVELS`:
    - `test_gates_shut_block_the_goal`
    - `test_a_needed_lever_is_off_the_lantern_path`
    - `test_the_route_turns_back` (vertical ≥ 3, horizontal ≥ 2)
- [ ] **Step 2: Run them to see them fail.** Run `python3 -m unittest discover -s tools/levels -p 'test_maze_route.py'`.
- [ ] **Step 3: Implement `maze_route.py`.** Then draw **4-6** in `make_chapter4.LEVELS`:
  - `"deep": True`, darkness 0.75, deeper than 4-5, and within the size range in the Global Constraints
  - **two levers in order**: lever 1 opens the gate to the branch holding lever 2; lever 2 opens the way on
  - a loop via a breakable wall or a lever
  - every dead end holds a lever, a pack or a breakable wall; write a grid comment listing each dead end and what it holds. This one is checked by the task review against that comment, not by a rule test: in a platformer grid, "dead end" has no reliable cell definition (plan ruling; the spec asked for a rule test)
  - lanterns on the full route
  - **the first ledge over a guard floor**: a one-way ledge `-` above a pack, with a ring `R` under the rock above, as the optional drop-and-swing
  - at least as many foes as 4-5
  - Then run `python3 tools/levels/make_chapter4.py`.
- [ ] **Step 4: Wire the level.**
  - Add `level_4_6.tscn` and its map stop to `chapter_4.tres`; the stop continues the descent, down and right.
  - Add its route to `routes.gd`. If the optional drop-and-swing isn't needed, the bot may go round.
  - Update `test_chapter_levels.gd` for chapter 4's level list.
- [ ] **Step 5: Run the checks.**
  - Python: `python3 -m unittest discover -s tools/levels -p 'test_*.py'`
  - GUT: `-gselect=test_chapter_levels`, `-gselect=test_grid`
  - The chapter e2e: `godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 4`, which must reach 4-6 and clear it with at least 3 of 5 hearts

  Expected: all pass, output pristine.
- [ ] **Step 6: Commit.** Run `git commit -m "feat: add 4-6, a deeper maze with levers in order"` and push.

### Task 6: Level 4-7, the loop taught

**Files:**
- Modify: `tools/levels/make_chapter4.py`, the grid generator (a `"hints"` spec key), `resources/chapter_4.tres` (7 levels), `tests/e2e/routes.gd`, `tests/e2e/route_bot.gd` (if it lacks Down + Hook onto a foe), `tests/integration/test_chapter_levels.gd`, `tools/levels/test_grid_level.py`
- Generated: `scenes/levels/level_4_7.tscn`

**Interfaces:**
- Consumes: Task 5's `maze_route` and `"deep"` checks.
- Produces: grid spec `"hints": [(col, row, template)]`. Each becomes a world-space `Label` with a `ControlText` child whose `template` is the given string, standing on that cell's floor.

- [ ] **Step 1: Write the failing tests.**
  - Python `test_a_hint_becomes_a_label_with_control_text` in `test_grid_level.py`, using a fixture spec.
  - GUT `test_4_7_has_a_pit_left_only_by_the_hook` in `test_chapter_levels.gd`. A "pit" is an open floor region holding a guard pack, whose walls rise more than the wall-jump-free climb height. Its only way up is a ring `R` within `hook_reach` of the pit floor. Express this the way the existing required-Hook-gap rule measures reach. Assert at least one such pit, and that the full route passes through it.
- [ ] **Step 2: Run them to see them fail.**
- [ ] **Step 3: Implement the hints key.** Then draw **4-7**:
  - `"deep": True`, darkness 0.9, the deepest level
  - the required pit holding a lever and a guard pack, left only by Up + Hook to a ring
  - two or more optional ledge-over-pack spots
  - a hint at the first required spot: `"{move_down} + {hook} from above, {move_up} + {hook} to get back up"`
  - every deep-maze rule from the Global Constraints
  - at least as many foes as 4-6
  - Regenerate the level.
- [ ] **Step 4: Wire the level.**
  - Add 4-7 to `chapter_4.tres` with its map stop.
  - Add its route. Teach `route_bot.gd` a step that does Down + Hook onto a foe from a ledge, or Up + Hook to a ring from the floor, if it can't already. Both must work heading left and heading right.
- [ ] **Step 5: Run the checks.** Python suite, GUT `-gselect=test_chapter_levels`, and `play_chapter.gd -- 4` clearing 4-7 with at least 3 hearts. Expected: pass, output pristine.
- [ ] **Step 6: Commit.** Run `git commit -m "feat: add 4-7, where the drop-and-swing is required"` and push.

### Task 7: The 4-8 arena: cage, ledges, chapter wiring

**Files:**
- Create: `scenes/levels/level_4_8.tscn` (hand-built, like `level_3_7.tscn`), `scenes/kasumi_cage.tscn`, `scripts/kasumi_cage.gd`, `art/kasumi_cage.pxl` and a brazier sprite (registered)
- Modify:
  - `scripts/boss_arena.gd` (the cage ending, and the ledge-break wiring when a `SuperGuard` is present)
  - `scripts/chapter.gd` (`semi_boss_levels`, `is_boss_fight`, `boss_fight_levels`)
  - `scripts/chapter_map.gd` (the boss marker by `is_boss_fight`)
  - `tests/integration/test_chapter_levels.gd` (`_without_boss` uses `is_boss_fight`)
  - `resources/chapter_4.tres` (8 levels, 8 stops, `semi_boss_levels = ["res://scenes/levels/level_4_8.tscn"]`)
- Test: `tests/integration/test_super_guard_arena.gd`, plus chapter and map tests

**Interfaces:**
- Consumes:
  - Task 2: `SuperGuard.wall_struck`, `set_player_ledge_side`
  - Task 3: `CrackingLedge`, `LedgeBreaks.pick`
  - Task 4: `Kasumi.follow`, `caged_pose`
- Produces:
  - `Chapter.semi_boss_levels: PackedStringArray`
  - `Chapter.is_boss_fight(path) -> bool`, which is `is_boss(path)` or `path in semi_boss_levels`
  - `Chapter.boss_fight_levels() -> PackedStringArray`, in play order
  - `KasumiCage`: `drop_and_open()`, `signal opened`, and `kasumi() -> Kasumi`
  - When its boss's `tuning.skill` is empty and it has a `KasumiCage` child, `BossArena` on defeat:
    - drops the cage;
    - once the cage has opened, calls `kasumi.follow(player)`;
    - shows the skill card with Title "Kasumi joins you!", the HowTo hidden, and no demo, for `skill_card_time`.

- [ ] **Step 1: Write the failing tests.**
  - `test_is_boss_fight_covers_semi_boss_levels`: `chapter_4.is_boss_fight(4-8)` is true; `is_boss(4-8)` is false; `boss_level == ""`.
  - `test_the_4_8_stop_wears_the_boss_marker`.
  - `test_beating_him_frees_kasumi_and_she_follows`: load 4-8 and drive his health to 0 through his hurtbox. Afterwards no skill was learned, the card title is "Kasumi joins you!", the cage is open, and Kasumi `is_following()`.
  - `test_phase_two_charges_crack_then_crumble_the_ledge_under_hopmaru`: put Hopmaru on a breakable ledge and push him to phase 2. The ledge cracks on the first charge and crumbles on the second.
  - `test_the_highest_ledge_never_breaks`.
  - `test_every_ledge_is_within_down_hook_reach_of_the_floor_below`, and `test_every_floor_spot_has_a_ring_in_up_hook_reach_leading_to_a_ledge`. Sample the floor every 32px at the post-strike bounce height and use `HookAim.pick` with the real `hook_reach` and `hook_cone_degrees`.
  - `test_a_lost_run_restores_the_arena`: lose a run after a ledge crumbled and Kasumi was freed. On reload, every ledge is SOLID, the cage is closed with Kasumi caged and not following, and phase 2 triggers at half the raged maximum.
  - `test_the_goal_sits_at_the_top_of_the_exit_stairs`.
- [ ] **Step 2: Run them to see them fail.** `-gselect=test_super_guard_arena` and `-gselect=test_chapter`.
- [ ] **Step 3: Implement and build the scene.**
  - **The pit:** a tall pit, wider than a screen, with prison-stone walls and braziers.
  - **Ledges:** 5 `CrackingLedge`s on the two walls, the highest `unbreakable`.
  - **Rings:** under the ceiling.
  - **The cage:** `KasumiCage` hangs over the middle, with `Kasumi` inside in the caged pose.
  - **Entry:** the entry is high on a ledge. The intro shows the name card, then pans to the cage.
  - **Exit:** a low exit gate leads to stairs up and a `Goal` at the top.
  - **The arena:**
    - Each frame it tells the guard which wall's ledge Hopmaru stands on.
    - On `wall_struck` in phase 2 it calls `LedgeBreaks.pick` and strikes that ledge.
    - Adapt `BossArena` for a tall arena (gate placement, `fight_limit_bottom` or the top limit) without changing the existing arenas. Their tests must stay green.
- [ ] **Step 4: Run the checks.** GUT in full (`godot --headless -s addons/gut/gut_cmdln.gd`). Expected: all pass, output pristine.
- [ ] **Step 5: Commit.** Run `git commit -m "feat: add the Super Guard's arena at 4-8 and free Kasumi"` and push.

### Task 8: The Super Guard bot and chapter e2e

**Files:**
- Create: `tests/e2e/super_guard_bot.gd`
- Modify: `tests/e2e/route_bot.gd` (pick the SuperGuardBot for a `SuperGuard`), `tests/e2e/beat_boss.gd` (`-- 4` plays `chapter.boss_fight_levels()[-1]`, and expects the Kasumi card in place of a skill card), `tests/e2e/play_chapter.gd` (no skill expected from a semi-boss), `tests/e2e/routes.gd` (4-8), `run_tests.sh` (a `beat_boss.gd -- 4` line and its ABOUTME list)

**Interfaces:**
- Consumes: everything above. The bot reads `SuperGuard.brain.state`, the ledges and the rings from the level.

- [ ] **Step 1: Write the bot and the e2e expectations first.**
  - `beat_boss.gd -- 4` fails today, since there is no boss-fight level for it. Run it and see it fail.
  - **The bot's loop**, with real input only:
    - stand on an intact ledge;
    - when he is not mid-charge, press Down + Hook;
    - on contact, press Up + Hook to the ring that leads back to a ledge, and jump off onto it.
  - **In phase 2** it moves to another intact ledge after a crack.
  - **It asserts:**
    - a side Hook attempt and a slash on the floor are blocked (health unchanged);
    - one shuriken chips 1;
    - he is beaten with at least 3 of 5 hearts at rage 3;
    - "Kasumi joins you!" shows;
    - Kasumi follows Hopmaru to the goal.
- [ ] **Step 2: Implement until it passes.** Run `godot --headless --fixed-fps 60 -s res://tests/e2e/beat_boss.gd -- 4`. Expected: PASS lines and exit 0.
- [ ] **Step 3: Run the chapter e2e.** Run `play_chapter.gd -- 4`. It plays 4-1 through 4-8 from the map, and 4-8 ends with "Chapter complete!". Expected: PASS.
- [ ] **Step 4: Run the full suite.** Run `./run_tests.sh`. Expected: exit 0 and pristine output. The known environmental SDL "Error opening gamepad" line is the one exception; report it if seen, do not hide it.
- [ ] **Step 5: Commit.** Run `git commit -m "test: beat the Super Guard and walk Kasumi out in e2e"` and push.

### Task 9: Docs and tracking

**Files:**
- Modify: `README.md` (chapter 4 now runs to 4-8; the Super Guard; Kasumi; the deep-maze rules; the `hints` and `deep` spec keys)
- Create: `docs/decisions/2026-12-21-cube-hopper-super-guard-and-kasumi.md` (decision-log format)
- Modify: `docs/notes/chapter-4-story-arc.md` (piece 1 built), the workspace `CLAUDE.md` Games line (`/Users/nguyenbui/workspace/indie-games/CLAUDE.md`, committed in the workspace repo, which has no remote), and `docs/notes/godot-testing.md` in the workspace root if any testing insight came up

- [ ] **Step 1: Write the docs.**
  - The decision log records the rulings in the spec's "Calls made" section and the deeper-maze rules, each with its reason.
- [ ] **Step 2: Commit both repos.** Commit and push the game repo with `git commit -m "docs: record the prison depths, the Super Guard and Kasumi"`. Commit the workspace repo without pushing, since it has no remote.
