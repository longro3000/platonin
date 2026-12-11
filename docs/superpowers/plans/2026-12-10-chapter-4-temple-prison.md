# Chapter 4 Prison, Batch 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build batch 1 of the prison under the temple:
- the breakable wall, in place of every false wall in the game;
- the lever and iron gate;
- the spear guard and his packs;
- the prison look;
- text-grid mazes;
- a route bot that travels in any direction;
- levels 4-4 and 4-5.

**Architecture:**
- **New parts.** Each is a script plus a scene plus pixel art, with integration tests. Their pure rules (the guard pack's turn-taking, the grid parser) live in classes or modules that have their own unit tests.
- **Level generation.** Prison levels are drawn as text grids in `tools/levels/make_chapter4.py`, using a new parser module `tools/levels/maze_grid.py`. Levels 4-1 to 4-3 stay as coordinate specs.
- **Level rule tests.** `tests/integration/test_chapter_levels.gd` and a new `tests/integration/test_breakable_walls.gd` enforce the level rules.
- **Play-throughs.** `tests/e2e/route_bot.gd` plays every level from the map.

**Tech Stack:** Godot 4.7, GDScript, GUT, and headless e2e SceneTree scripts. The generators are Python 3, and the parser has `unittest` tests. `./run_tests.sh` runs everything and takes about 25+ minutes.

**Spec:** `docs/superpowers/specs/2026-12-10-chapter-4-temple-prison-design.md` (read it). The earlier chapter 4 spec, `docs/superpowers/specs/2026-12-09-chapter-4-mountain-temple-design.md`, holds rules that still apply.

## Global Constraints

- **File headers.** Every code file, including `.py` and `.gd` tests, starts with exactly two `# ABOUTME: ` lines.
- **Comments.** Comments are evergreen: no "new", "improved", or history. Never remove a comment unless it is provably false.
- **TDD.** Write the failing test and watch it fail for the right reason, then implement. Never weaken an assertion to go green. There are no mock modes.
- **Test output must be pristine.** No ERROR or WARNING lines in `./run_tests.sh` output.
- **Commits.** Use conventional commits in the imperative mood, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Push to `origin main` after each task. Never `--no-verify`.
- **Art.** Text pixel grids in `art/*.pxl`, registered in `scripts/sprite_builds.gd` and built with `godot --headless -s tools/build_sprites.gd`. It must be original; the guard borrows only the outfit from Nguyen Bui's photo.
- **`Platform.Style` only ever grows.** PRISON is appended as `7`.
- **Foe pace.** `foe_pace` stays `0.65` for all of chapter 4.
- **Never fewer enemies.** No level has fewer enemies than the level before. 4-3 has 12, so 4-4 has at least 12.
- **Secret heart.** There is one secret heart per chapter. Chapter 4's is in 4-2, so the prison levels have none.
- **Breakable wall.** It takes `2` melee hits (`&"slash"`, `&"spin"`, `&"dash_slash"`, `&"spear_charge"`, one hit each), or `1` `&"dive_strike"`. Shuriken never break it.
- **Lever.** One melee hit or Dive Strike pulls it, and shuriken never do. The iron gate rises over `0.6`s and stays up.
- **Camera pan.** When a lever opens a gate that is off screen, the level holds still while the camera pans to the gate and back, about `1.5`s in all. Hopmaru can't be hurt meanwhile. A gate on screen gets no pan.
- **Guard.** `4` HP (two katana hits; the katana does 2), spear reach `110`px, packs of `3`. Only one guard per pack winds up or thrusts at a time. When one guard notices Hopmaru, the whole pack does.
- **Lost runs in guard levels.** Each lost run adds a pack behind the first, capped at `2` extra packs (`3` in all). This replaces the one-extra-foe rule there. The banner reads exactly `Run lost - another guard pack joins this level`.
- **Prison levels** are enclosed in rock and use the text grid. Each is about 2-3 screens tall and 3-4 wide, has at least two routes, and has lit lanterns on the main path. Drops are free; there is no fall damage.
- **4-4** puts its lever right beside its iron gate, both on screen together.
- **4-1 to 4-3 keep their layouts.** Only 4-2's false wall changes. The chapter map keeps its look and only gains stops.
- **Bot margin.** The route bot clears every chapter 4 level from the map with at least `3` of `5` hearts.

## Review Focus

1. **A broken wall after a reset or a lost run.** The fresh level must restore it, solid again. Task 2 pins it.
2. **A lever hit a second time, or pulled while a pan is running.** There must be no second pan, and the hold must not double up. Task 3 pins it.
3. **Hopmaru in mid-air or mid-swing when a pan starts.** For example, a lever pulled by a Dive Strike, or with a foe mid-wind-up. Everything must resume with the same velocity and timers. Task 3 pins it.
4. **The guard who holds the pack's turn dies.** The pack must not get stuck: the next guard may strike. Task 4 pins it.
5. **Extra packs landing inside rock or off a ledge in a maze.** Every guard post's floor must have room for 3 packs behind its facing. Tasks 5 and 9 pin it with a rule test.

---

### Task 1: The breakable wall

**Files:**
- Create: `scripts/breakable_wall.gd`, `scenes/breakable_wall.tscn`, `art/rubble.pxl` (built to `assets/sprites/rubble.png`)
- Modify: `scripts/sprite_builds.gd`
- Test: `tests/integration/test_breakable_wall.gd`

**Interfaces:**
- Produces `class_name BreakableWall extends StaticBody2D` (`@tool`), with:
  - **Exports:**
    - `size: Vector2` (default `Vector2(160, 64)`)
    - `style: Platform.Style`
    - `tile_offset: Vector2`
    - `floor_block: bool` (default `false`)
    - `hides: StringName`, one of `&"gate"`, `&"secret"`, `&"shortcut"` (default `&"shortcut"`)
  - **Signal:** `broken`
  - **Constant:** `HITS_TO_BREAK := 2`
  - **Methods:**
    - `is_broken() -> bool`
    - `hits_left() -> int`
    - `take_strike(damage: int, from_direction: float, kind: StringName) -> void`
    - `take_hit(damage: int, from_direction: float = 0.0) -> void`, for shuriken: it shows a grey clink spark and does nothing else.
    - `crack_lines() -> Array[PackedVector2Array]`, deterministic for a given size, as `FalseWall` does it.
- **Scene children:**
  - `CollisionShape2D`, a solid rectangle of `size`.
  - `Hurtbox`, a `StrikeHurtbox` covering `size`, on the layer the player's melee and shuriken hit (match `Breakable`'s crate scene).
  - `Inside`, a `ColorRect`: the dark passage drawn behind once broken, the same colour as `FalseWall`'s.
- **Groups:** the wall joins `"cover"` (sight) and `"breakable_walls"` until broken.

- [ ] **Step 1: Write the failing integration tests** in `tests/integration/test_breakable_wall.gd`. Each test instances `scenes/breakable_wall.tscn` under the test scene:
  - `test_it_is_solid_until_broken`: a `CharacterBody2D` moved into it with `move_and_collide` collides; after two slashes it passes through.
  - `test_two_katana_hits_break_it`: after one `take_strike(1, 1.0, &"slash")`, `hits_left() == 1` and `not is_broken()`. After a second, `is_broken()` and `broken` was emitted once.
  - `test_each_melee_kind_counts_as_one_hit`: for `&"spin"`, `&"dash_slash"` and `&"spear_charge"`, on a fresh wall, `take_strike(3, 1.0, kind)` leaves `hits_left() == 1`.
  - `test_a_dive_strike_breaks_it_at_once`: `take_strike(2, 0.0, &"dive_strike")` gives `is_broken()`.
  - `test_shuriken_never_break_it`: 5× `take_hit(1, 1.0)` gives `hits_left() == 2` and `not is_broken()`.
  - `test_the_first_hit_shows`: after one slash, the wall's drawn crack count is greater than before. Expose it as `crack_lines().size()` growing with damage, so the first hit never looks like it did nothing.
  - `test_it_stops_blocking_sight_once_broken`: it is not in group `"cover"` after breaking.
  - `test_its_cracks_never_flicker`: two walls of the same size give equal `crack_lines()`.
  - `test_a_floor_block_sits_its_rubble_on_top`: with `floor_block = true`, the `Rubble` sprite's y is above the wall's top edge. With `false`, it sits at the wall's foot.

- [ ] **Step 2: Run, confirm they fail** with "Could not find type BreakableWall" or a missing scene.
  Run: `godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_breakable_wall.gd`

- [ ] **Step 3: Draw `art/rubble.pxl`** (a low pile of broken blocks, about 24×8 art pixels) and register it in `scripts/sprite_builds.gd`. Build it with `godot --headless -s tools/build_sprites.gd`.

- [ ] **Step 4: Implement `scripts/breakable_wall.gd` and `scenes/breakable_wall.tscn`.**
  - Draw the face with `Platform.draw_tiles(self, size, style, tile_offset)` under a tint of `Color(1.0, 0.86, 0.74)`.
  - Then draw bold cracks (width `3`, colour `Color(0.05, 0.04, 0.08, 0.85)`) and 3-4 dark "missing chip" squares.
  - Each landed hit adds cracks, shakes the wall about 4px for 0.12s and puffs dust with `HitEffects.sparks`.
  - Breaking it: disable the collision and the hurtbox monitorable (deferred), leave the groups, hide the face and rubble, and keep `Inside` visible. Use `HitEffects.shake(get_tree(), 0.2)` and emit `broken`.
  - It stays broken for the life of this level instance. A fresh level is a fresh scene, so it comes back.

- [ ] **Step 5: Run the tests and confirm they pass.** Use the same command as step 2: `6+` passing, no errors.

- [ ] **Step 6: Commit** `feat: add the breakable wall, cracked and crumbling, broken by blades`.

---

### Task 2: Breakable walls replace every false wall

**Files:**
- Modify:
  - `tools/levels/make_chapter2.py`, `tools/levels/make_chapter3.py`, `tools/levels/make_chapter4.py`: the `FALSE_WALL_RESOURCE` and `cracked` lines become `BREAKABLE_WALL_RESOURCE` with a `hides` value.
  - Regenerate `scenes/levels/level_2_1.tscn`, `level_2_2.tscn`, `level_3_1.tscn`, `level_3_2.tscn`, `level_3_4.tscn`, `level_3_5.tscn` and `level_4_2.tscn`. Edit the hand-built `scenes/levels/level_1_4.tscn` directly.
  - `tests/e2e/route_bot.gd` (`_smash_breakable_ahead`)
  - `tests/e2e/routes.gd`, where a route needs a step to face a wall
  - `tests/integration/test_secret_hearts.gd`
  - `tests/e2e/find_secret.gd`
  - `README.md`, the hidden gate and secret wording
- Create: `tests/integration/test_breakable_walls.gd`
- Delete:
  - `scripts/false_wall.gd` (and its `.uid`)
  - `scenes/false_wall.tscn`
  - `tests/integration/test_hidden_gates.gd`

**Interfaces:**
- Consumes `BreakableWall` (Task 1).
- Produces:
  - Every level's walls are `BreakableWall` nodes with `hides` set.
  - The bot breaks any unbroken `BreakableWall` in front of it, in the direction it is heading.

- [ ] **Step 1: Write the failing level rules** in `tests/integration/test_breakable_walls.gd`. Loop over every level scene in `resources/campaign.tres`:
  - `test_no_level_has_a_false_wall_left`: no node's script is `false_wall.gd`, and `res://scripts/false_wall.gd` doesn't exist.
  - `test_every_breakable_wall_opens_onto_what_it_hides`:
    - A `&"gate"` wall has the level's `Goal` within its rect grown by `96`px.
    - A `&"secret"` wall has a `SecretHeart` within its rect grown by `96`px.
    - A `&"shortcut"` wall needs no check.
  - `test_the_levels_that_hid_a_gate_still_hide_it_behind_a_wall`: the levels whose gate was behind a cracked false wall (listed by path as a constant) each have exactly one `&"gate"` wall.
  - `test_a_fresh_level_restores_a_broken_wall` (Review Focus 1): break 4-2's gate wall, call the level's reset path (the same one `reset_level.gd` uses), and assert the fresh level's wall is unbroken and solid.

- [ ] **Step 2: Run, confirm they fail** on the existing false walls.

- [ ] **Step 3: Swap the walls in the three generators and regenerate.**
  - Use `python3 tools/levels/make_chapter2.py`, `make_chapter3.py` and `make_chapter4.py`.
  - Each wall keeps its chamber and roughly its place. Nudge a wall's x or size only where its face can't be reached with the katana from the side the player arrives on.
  - Diff each regenerated scene: only wall nodes and their ext_resource should change.

- [ ] **Step 4: Swap 1-4's `FalseWall` by hand** for a `BreakableWall` with the same position, size, style and `tile_offset`, and `hides = &"secret"` or `&"gate"` per what it covers.

- [ ] **Step 5: Teach the bot.** `_smash_breakable_ahead` also targets nodes in group `"breakable_walls"`.
  - It measures `dx` along `_heading` (`dx * _heading > 0`) rather than to the right only.
  - It turns to face the wall and slashes until it breaks.
  - The crate path gets the same heading fix.

- [ ] **Step 6: Update the secret-heart test and e2e** (`test_secret_hearts.gd`, `find_secret.gd`). The heart is reached by breaking the wall with real key presses (`J` twice), then walking in.

- [ ] **Step 7: Delete `FalseWall`, its scene and `test_hidden_gates.gd`.** The 40-60% hidden-gate share is gone. Update the README's hidden gate and secret wording to the breakable wall.

- [ ] **Step 8: Run the GUT suite and the chapter e2es 1-4 and `find_secret`.**
  Commands:
  - `godot --headless -s addons/gut/gut_cmdln.gd`
  - `godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- N` for N = 1, 2, 3, 4
  - `godot --headless --fixed-fps 60 -s res://tests/e2e/find_secret.gd`

  Expected: everything passes, chapter 4 still shows at least 3/5 hearts per level, and the output is pristine.

- [ ] **Step 9: Commit** `feat: replace every false wall with a breakable wall`, then push.

---

### Task 3: Lever, iron gate and the held pan

**Files:**
- Create:
  - `scripts/lever.gd`, `scenes/lever.tscn`
  - `scripts/iron_gate.gd`, `scenes/iron_gate.tscn`
  - `art/lever.pxl` (two frames: up and pulled)
  - `art/iron_gate.pxl` (bars; tiles vertically)
  - `tests/e2e/lever_gate.gd`, `tests/e2e/fixtures/lever_course.tscn`
- Modify:
  - `scripts/level.gd`: add `hold_for_gate`.
  - `scripts/shake_camera.gd`: add `pan_to`.
  - `scripts/sprite_builds.gd`
  - `run_tests.sh`
- Test: `tests/integration/test_lever_gate.gd`

**Interfaces:**
- Produces `class_name IronGate extends StaticBody2D`, with:
  - **Exports:** `height: float` (default `128`), `mark: int` (`0..3`; picks the painted mark's colour from `MARK_COLORS: Array[Color]`, shared with `Lever`).
  - **Constant:** `RISE_TIME := 0.6`
  - **Methods:** `is_open() -> bool`, `open() -> void` (it rises `height` over `RISE_TIME` and disables its collision once fully up).
  - **Signal:** `opened`
- Produces `class_name Lever extends Area2D`, with:
  - **Exports:** `gate: NodePath`, `mark: int`
  - **Methods:**
    - `is_pulled() -> bool`
    - `take_strike(damage, from_direction, kind)`: any melee kind or `&"dive_strike"` pulls it.
    - `take_hit(...)`: shuriken are ignored, with a clink spark.
  - Pulling calls `Level.hold_for_gate(gate_node)` from its owning `Level`, then `gate.open()`.
- Produces `Level.hold_for_gate(gate: IronGate) -> void`:
  - If the gate is inside the camera's visible rect, it opens with no hold.
  - Otherwise it freezes the level for the pan without pausing the SceneTree (GUT shares the tree):
    - Set the level's `process_mode = PROCESS_MODE_DISABLED`.
    - Set the camera and the gate to `PROCESS_MODE_ALWAYS`.
    - Make the player unhurtable during the hold.
    - `await camera.pan_to(gate.global_position, PAN_HOLD := 0.7)`, which uses `PAN_TIME := 0.4` each way.
    - Restore every mode.
  - Constants: `PAN_TIME := 0.4`, `PAN_HOLD := 0.7`.
  - `is_holding() -> bool`
- Produces `ShakeCamera.pan_to(target: Vector2, hold: float) -> Signal`: it eases its offset to the target, holds, eases back, and the signal fires when it is done.

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_lever_gate.gd`:
  - `test_a_slash_pulls_the_lever_and_its_gate_rises`: `take_strike(1, 1.0, &"slash")` gives `is_pulled()`. After `RISE_TIME + 0.1`s, `gate.is_open()` is true and the gate's collision is disabled.
  - `test_shuriken_never_pull_it`: `take_hit(1, 1.0)` ×3 leaves `not is_pulled()`.
  - `test_a_dive_strike_pulls_it`
  - `test_a_gate_on_screen_opens_without_a_hold`: `level.is_holding()` stays false.
  - `test_an_off_screen_gate_holds_the_level_while_the_camera_pans`:
    - A samurai's position and the player's velocity are unchanged across 0.5s of the hold.
    - `is_holding()` is true during the hold and false after `2*PAN_TIME + PAN_HOLD + 0.2`s.
    - The gate is open after the hold.
  - `test_nothing_hurts_hopmaru_during_the_hold`: an arrow overlapping him during the hold leaves his hp unchanged.
  - `test_pulling_a_pulled_lever_again_does_nothing` (Review Focus 2): a second strike during and after the hold starts no second hold.
  - `test_play_resumes_exactly_where_it_stopped` (Review Focus 3): Hopmaru is in mid-air with velocity `v`, and a monk is in WINDUP with `t` left. After the hold, his velocity is `v` (±1) and the monk's wind-up timer is still `t` (±0.02).
  - `test_a_lever_and_its_gate_share_a_mark_colour`

- [ ] **Step 2: Run, confirm they fail.**

- [ ] **Step 3: Draw the art and register it.**
  - The lever: a wall plate with a handle, a painted mark dot, and up and pulled frames.
  - The iron gate: dark iron bars with a painted mark on its top bar. Nothing behind it is hidden; the bars are see-through.

- [ ] **Step 4: Implement `IronGate`, `Lever`, `ShakeCamera.pan_to` and `Level.hold_for_gate`** as described in Interfaces.

- [ ] **Step 5: Run the tests and confirm they pass.**

- [ ] **Step 6: Write the e2e `tests/e2e/lever_gate.gd`** on `fixtures/lever_course.tscn`:
  - A floor with a lever at x=300 and its gate at x=420 on screen.
  - A second lever whose gate is 1400px away.
  - Real keys:
    - Walk right and press `J` at the first lever; the bot passes the risen gate.
    - Press `J` at the second lever; the level holds, then the far gate is open.
  - Print `E2E PASS: lever and iron gate` and exit 0, or `E2E FAIL: <why>` and exit 1.
  - Add it to `run_tests.sh`.

- [ ] **Step 7: Run the e2e** with `godot --headless --fixed-fps 60 -s res://tests/e2e/lever_gate.gd`. Expected: `E2E PASS`.

- [ ] **Step 8: Commit** `feat: add levers that raise iron gates, panning to a gate out of view`, then push.

---

### Task 4: The prison guard and his pack

**Files:**
- Create:
  - `scripts/guard_pack.gd`: pure rules
  - `scripts/prison_guard.gd`, `scenes/prison_guard.tscn`
  - `resources/prison_guard_tuning.tres`, an `EnemyTuning`
  - `art/prison_guard.pxl`: idle (spear upright), walk, windup (spear drawn back), thrust (spear levelled), hurt
  - `tests/unit/test_guard_pack.gd`
  - `tests/integration/test_prison_guard.gd`
  - `tests/e2e/guard_pack.gd`
- Modify:
  - `scripts/enemy_brain.gd`: add `held`.
  - `scripts/sprite_builds.gd`
  - `run_tests.sh`

**Interfaces:**
- Produces `EnemyBrain.held: bool` (default `false`). While it is true, an IDLE brain in reach does not start a wind-up. Nothing else about the brain changes.
- Produces `class_name GuardPack extends RefCounted` with `static func may_strike(states: Array) -> bool`. It takes the `EnemyBrain.State` of each living packmate other than the guard asking, and returns true only if none of them is in `WINDUP`, `ATTACK` or `RECOVER`.
- Produces `class_name PrisonGuard extends Enemy`, with:
  - **Exports:** `pack: StringName` (packmates share it), `start_facing: float = -1.0`
  - **Methods:** `packmates() -> Array[PrisonGuard]` (the living sibling guards with the same `pack`)
  - Each physics frame it sets `brain.held = not GuardPack.may_strike(<packmates' states>)`.
  - When it notices Hopmaru, it calls `brain.alert()` on every packmate.
- **Tuning** (`resources/prison_guard_tuning.tres`):

  | Field | Value |
  |---|---|
  | `max_hp` | `4` |
  | `damage` | `1` |
  | `attack_range` | `110.0` |
  | `vertical_reach` | `40.0` |
  | `sight_range` | `400.0` |
  | `windup_time` | `0.5` |
  | `active_time` | `0.15` |
  | `cooldown` | `0.9` |
  | `stagger_time` | `0.0` |
  | `patrol_speed` | `40.0` |
  | `patrol_distance` | `40.0` |
  | `chase_speed` | `120.0` |

  The spear `AttackHitbox` reaches 110px ahead.
- **Pack spacing:** `const GUARD_SPACING := 40.0` (px between guards in a pack) on `PrisonGuard`.

- [ ] **Step 1: Write the failing unit tests** in `tests/unit/test_guard_pack.gd`:
  - `test_any_guard_may_strike_when_no_packmate_is_attacking`: `[IDLE, IDLE]` gives true.
  - `test_no_guard_may_strike_while_a_packmate_winds_up_strikes_or_recovers`: `[WINDUP]`, `[ATTACK]` and `[RECOVER]` each give false.
  - `test_a_lone_guard_may_always_strike`: `[]` gives true.

- [ ] **Step 2: Write the failing integration tests** in `tests/integration/test_prison_guard.gd`. Use a level-like test scene with three guards, `pack = &"A"`, 40px apart, and Hopmaru 100px ahead of the front guard:
  - `test_two_katana_hits_fell_a_guard`
  - `test_a_sneak_attack_fells_him_at_once`
  - `test_his_spear_reaches_110px`: Hopmaru at 105px takes a hit after the wind-up; at 125px he doesn't.
  - `test_only_one_guard_in_a_pack_attacks_at_a_time`: over 3s of frames with all three in reach, at no frame are two guards' brains in `WINDUP`, `ATTACK` or `RECOVER` together.
  - `test_when_one_notices_hopmaru_the_whole_pack_does`: only the front guard can see him; after one frame, all three `not is_unaware()`.
  - `test_a_fallen_turn_holder_lets_the_next_guard_strike` (Review Focus 4): kill the guard in WINDUP; within `windup_time + 0.1`s another guard enters WINDUP.
  - `test_another_pack_takes_its_own_turns`: a guard of pack `&"B"` may wind up while pack A's guard does.
  - `test_he_faces_his_start_facing`: `start_facing = 1.0` gives `facing() > 0` on the first frame.
  - `test_jumping_over_the_pack_leaves_him_unhurt_when_timed`: this documents that the pack can be passed. Hopmaru jumps over from 150px with real `Input` actions, landing behind them with his hp unchanged.

- [ ] **Step 3: Run both test files, confirm they fail.**

- [ ] **Step 4: Draw `art/prison_guard.pxl`** from the spec's outfit description and register it.

- [ ] **Step 5: Implement `EnemyBrain.held`, `GuardPack.may_strike`, `PrisonGuard` and the scene.** Model the scene on `scenes/temple_monk.tscn`, with a spear thrust sprite instead of the glaive arc.

- [ ] **Step 6: Run the tests and confirm they pass.** Also run `tests/unit/test_enemy_brain.gd` (or wherever EnemyBrain's tests live) to show `held=false` changes nothing.

- [ ] **Step 7: Write the e2e `tests/e2e/guard_pack.gd`.** It loads a fixture floor with one pack and uses real keys:
  - Approach the pack.
  - Jump over the front guard.
  - Dive Strike (`S` + `J` in the air) into the middle.
  - Slash the rest.

  All three guards fall and Hopmaru keeps at least 3/5 hearts. Print `E2E PASS: guard pack` and add it to `run_tests.sh`.

- [ ] **Step 8: Run the e2e and confirm it passes.**

- [ ] **Step 9: Commit** `feat: add the prison guard, a spear foe who fights in packs of three`, then push.

---

### Task 5: A lost run brings another guard pack

**Files:**
- Modify: `scripts/level.gd` (`_bring_extra_foes`, `_penalty_cap`, `_lost_run_notice`)
- Test: `tests/integration/test_lost_run_packs.gd`

**Interfaces:**
- Consumes `PrisonGuard.pack`, `PrisonGuard.start_facing` and `PrisonGuard.GUARD_SPACING` (Task 4).
- Produces:
  - In a level holding any `PrisonGuard`, `extra_foes(path)` counts extra packs, with `_penalty_cap()` returning `MAX_EXTRA_PACKS := 2`.
  - Extra pack `k` (1-based) duplicates the guards of the level's first pack (in tree order, the pack of the first `PrisonGuard`). Each copy gets `pack = "<first>+k"` and `position = original.position - Vector2(start_facing * PACK_STRIDE * k, 0)`, with `const PACK_STRIDE := 3 * GUARD_SPACING + 40.0` (160px).
  - Names are `"<original>Pack%d" % k`.
  - The foes label reads `"Extra packs: %d / 2"`.
  - The notice is exactly `Run lost - another guard pack joins this level`.
  - Levels without guards are unchanged.

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_lost_run_packs.gd`. Use a test level scene with one pack of 3 guards (`start_facing = -1`) plus one samurai, and set `ProgressStore` extra foes via `add_extra_foe(path, cap)`:
  - `test_one_lost_run_adds_a_second_pack_behind_the_first`: 6 guards. The copies stand 160px behind (to the right for left-facing guards) and share their own pack name.
  - `test_packs_cap_at_three`: 5 lost runs give 9 guards.
  - `test_the_samurai_gains_no_copy_in_a_guard_level`: the samurai count stays 1.
  - `test_the_notice_says_another_pack_joins`: after a lost run, the HUD notice text equals the exact banner.
  - `test_a_level_without_guards_keeps_one_extra_foe_per_lost_run`: a guardless level behaves as before. This is a regression guard; copy the existing assertions' shape.
  - `test_extra_packs_take_their_own_turns`: a pack-2 guard may wind up while a pack-1 guard does.

- [ ] **Step 2: Run, confirm they fail.**

- [ ] **Step 3: Implement** in `scripts/level.gd`.

- [ ] **Step 4: Run the tests and confirm they pass.** Also run the existing lost-run tests and e2e (`tests/e2e/lost_run.gd`).

- [ ] **Step 5: Commit** `feat: bring another guard pack after a lost run, up to three packs`, then push.

---

### Task 6: The prison look

**Files:**
- Create:
  - `art/prison_tiles.pxl`: damp dressed stone blocks, darker than temple stone
  - `art/prison_far.pxl` and `art/prison_mid.pxl`: deep rock, iron-barred cells, hanging chains; no sky
  - `scenes/prison_backdrop.tscn`
  - `tests/integration/test_prison_look.gd`
- Modify:
  - `scripts/platform.gd`: `Style.PRISON` = 7 and its tile texture
  - `scripts/level.gd`: `@export var darkness: float = 0.0`, applied to a `CanvasModulate` it adds at ready when `darkness > 0`
  - `scripts/sprite_builds.gd`

**Interfaces:**
- Produces `Platform.Style.PRISON` (= 7) and `res://scenes/prison_backdrop.tscn`.
- Produces `Level.darkness`, from `0` to `1`. The `CanvasModulate` colour is `Color.WHITE.lerp(Color(0.42, 0.4, 0.48), darkness)`. The HUD is a CanvasLayer and stays unaffected.

- [ ] **Step 1: Write the failing tests** in `test_prison_look.gd`:
  - `test_prison_is_style_seven_and_has_tiles`: `Platform.Style.PRISON == 7` and a PRISON platform draws a non-null tile texture.
  - `test_the_prison_backdrop_has_no_sky`: no node named `Sky` or `Sun`; all its layers load.
  - `test_darkness_tints_the_level_but_not_the_hud`: with `darkness = 0.5`, a `CanvasModulate` exists with the lerped colour, and the HUD layer is a `CanvasLayer`.
  - `test_no_darkness_adds_no_tint`

- [ ] **Step 2: Run, confirm they fail.**

- [ ] **Step 3: Draw the art and build it; implement PRISON, the backdrop and darkness.**

- [ ] **Step 4: Run the tests and confirm they pass.**

- [ ] **Step 5: Render a check.** Use a throwaway scratchpad scene: a PRISON floor at `darkness` 0.3 and 0.45 with Hopmaru, a guard, a lever, an iron gate, a breakable wall and a lit stone lantern, rendered at the real zoom. Look at the PNGs. Every one of those must read clearly, and the lantern must stand out as the brightest thing. Put the paths in the report.

- [ ] **Step 6: Commit** `feat: add the prison stone, the prison backdrop and level darkness`, then push.

---

### Task 7: Mazes drawn as text grids

**Files:**
- Create:
  - `tools/levels/maze_grid.py`: pure parsing, no Godot output
  - `tools/levels/test_maze_grid.py`: `unittest`
- Modify:
  - `tools/levels/make_chapter4.py`: a `grid_level(spec)` that turns a parsed maze into the same node text `level(spec)` writes, and that `LEVELS` entries with a `"grid"` key go through
  - `run_tests.sh`: run `python3 -m unittest discover -s tools/levels -p 'test_*.py'` before GUT

**Interfaces:**
- **Legend** (one character per cell, `CELL = 64` px; the builder may change it with a reason in the report):

  | Char | Meaning |
  |---|---|
  | `#` | rock (a PRISON platform) |
  | `-` | one-way ledge |
  | `.` | open |
  | `B` | breakable wall (upright) |
  | `b` | breakable floor block |
  | `^` | spikes |
  | `I` | iron gate (a vertical run of `I` is one gate) |
  | `L` | lever |
  | `G` | goal |
  | `S` | start |
  | `P` | prison guard (a horizontal run of `P` is one pack) |
  | `s` | samurai |
  | `a` | archer |
  | `m` | monk |
  | `n` | rope ninja (anchored at the rock above) |
  | `o` | lit stone lantern |
  | `R` | hook ring (bolted to the rock above) |
  | `c` | crate |

- **Pairing and settings in the spec dict:**
  - The n-th `L` in reading order opens the n-th gate in reading order, and both take `mark = n`.
  - The spec dict carries:
    - `"facings"`: one entry per pack in reading order, `1` or `-1`
    - `"hides"`: one entry per breakable-wall run in reading order: `"gate"`, `"secret"` or `"shortcut"`
    - `"darkness"`
    - `"title"`
- **`maze_grid.py` produces:**
  - `parse(rows: list[str]) -> Maze`. It raises `ValueError` on unequal row lengths, an unknown character, a border that isn't all `#`, or a count of `L` that differs from the count of gates.
  - `Maze.rects(chars: str) -> list[tuple[int, int, int, int]]`: (col, row, w, h). Horizontal runs are merged first, then identical runs on consecutive rows are merged vertically.
  - `Maze.runs(char: str, vertical: bool = False) -> list[list[tuple[int, int]]]`: groups of adjacent cells.
  - `Maze.cells(char: str) -> list[tuple[int, int]]`: reading order.
  - `Maze.size -> tuple[int, int]`.

- [ ] **Step 1: Write the failing unit tests** in `tools/levels/test_maze_grid.py`:
  - `test_rock_merges_into_few_rects`: a 6×4 bordered grid with a 2×2 inner block gives the exact rect list.
  - `test_a_run_of_P_is_one_pack`: `"#.PPP.P.#"` gives 2 runs, of 3 and of 1 cells.
  - `test_a_vertical_run_of_I_is_one_gate`
  - `test_levers_pair_with_gates_in_reading_order`
  - `test_unequal_rows_unknown_chars_open_borders_and_unpaired_levers_are_rejected`: four `assertRaises(ValueError)`.

- [ ] **Step 2: Run, confirm they fail.** Run `python3 -m unittest discover -s tools/levels -p 'test_*.py' -v` and expect an ImportError or failures.

- [ ] **Step 3: Implement `maze_grid.py`.** Run the tests again and confirm they pass.

- [ ] **Step 4: Implement `grid_level(spec)` in `make_chapter4.py`.**
  - Cells become world positions at `CELL` px.
  - Rock rects become PRISON platforms, and the outer border is rock.
  - Each object scene is placed on the floor of its cell.
  - The `Level` gets:
    - `kill_y` 200px below the maze bottom;
    - camera limits equal to the maze bounds;
    - `darkness`;
    - `prison_backdrop`;
    - the grid rows as `maze_rows` (`@export var maze_rows: PackedStringArray` on `Level`, empty for other levels), which Task 9's route rule reads.
  - Regenerate 4-1 to 4-3 and check they are byte-identical, since grid support must not touch coordinate levels.

- [ ] **Step 5: Commit** `feat: draw prison mazes as text grids`, then push.

---

### Task 8: The route bot travels in any direction

**Files:**
- Modify:
  - `tests/e2e/route_bot.gd`
  - `tests/e2e/routes.gd` (header: document the `levers` behaviour and leftward use)
  - `tests/integration/test_chapter_levels.gd` (`_hook_pits` both ways)
- Create:
  - `tests/e2e/fixtures/maze_course.tscn`, built by a small grid spec through `make_chapter4.py`'s `grid_level` into `tests/e2e/fixtures/`
  - `tests/e2e/maze_course.gd`
- Modify: `run_tests.sh`

**Interfaces:**
- Consumes `Lever`, `IronGate`, `BreakableWall`, `PrisonGuard` and `grid_level`.
- Produces bot behaviour:
  - **Every move works heading left:** crates, breakable walls, rope ninjas (wait short of the anchor on the heading side), bending bamboo (steer `_heading` onto the land floor), and hooks.
  - **Levers:** an unpulled `Lever` within `SMASH_REACH` ahead along the heading is slashed. The bot does nothing while `level.is_holding()` is true.
  - **Iron gates:** while a closed `IronGate` is right ahead, the bot waits.
  - **Packs:** generic `_fight`. If the course e2e can't keep 3/5 hearts that way, add a pack tactic: jump over the front guard and Dive Strike the middle.
- Produces `_hook_pits` in `test_chapter_levels.gd`, which reports required Hook gaps crossed going left as well as right.

- [ ] **Step 1: Write the failing test** `test_hook_pits_finds_a_leftward_required_gap` in `test_chapter_levels.gd`. On a built-in test layout with a 520px gap crossed by a ring, heading left, `_hook_pits` returns that gap.

- [ ] **Step 2: Run, confirm it fails; fix `_hook_pits`; run all of `test_chapter_levels.gd` green.**

- [ ] **Step 3: Write the e2e `tests/e2e/maze_course.gd` and its fixture grid.**
  - Start top-right and run left.
  - Smash a crate heading left.
  - Drop down a shaft.
  - Run right, then pull a lever beside its gate and go through.
  - Wall-jump up a shaft (the existing `climbs` key).
  - Break a breakable wall heading left.
  - Beat one guard pack.
  - Reach the goal at the bottom-left.

  The e2e drives `RouteBot` with a route in `routes.gd`, and asserts that the goal is reached with at least 3/5 hearts.

- [ ] **Step 4: Run it and confirm it fails**, in the bot's current right-only places.

- [ ] **Step 5: Make the bot heading-aware** as described in Interfaces.

- [ ] **Step 6: Run `maze_course.gd` until it passes, then re-run the chapter 1-4 e2es** to show nothing regressed.

- [ ] **Step 7: Commit** `test: teach the route bot to travel mazes in any direction`, then push.

---

### Task 9: Level 4-4, the first prison level

**Files:**
- Modify:
  - `tools/levels/make_chapter4.py`: the 4-4 grid spec
  - `resources/chapter_4.tres`: append the level and a map stop that passes `test_chapter_map.gd`'s on-screen rules
  - `tests/e2e/routes.gd`
  - `tests/integration/test_chapter_levels.gd`
  - `tests/e2e/early_hook.gd` (only if 4-4 has a required Hook gap)
- Create: `scenes/levels/level_4_4.tscn` (generated)

**Interfaces:**
- Consumes everything above.
- Produces 4-4, roughly **2 screens tall and 3 wide** (about 1440×3840 px). It contains:
  - one guard pack;
  - **a lever and its gate on screen together** (Nguyen Bui);
  - a breakable wall with `hides = "shortcut"`;
  - lit lanterns at each main-path junction;
  - at least two routes;
  - at least 12 enemies, mixing guards with monks, archers, samurai and rope ninjas;
  - the goal guarded and anywhere (not at the far right);
  - `darkness` about `0.3`.

- [ ] **Step 1: Write the failing rule tests** in `test_chapter_levels.gd`. Put the general rules into one test per rule that loops over the prison levels (`PRISON_LEVELS` const: the chapter 4 levels after 4-3):
  - `test_prison_levels_are_enclosed_in_prison_rock`: a PRISON platform spans each side of the maze bounds, and the camera limits equal the bounds.
  - `test_prison_levels_have_a_guard_post_with_room_for_three_packs` (Review Focus 5): behind the first pack (against its `start_facing`), a still floor continues for at least `2 * PACK_STRIDE` past the last guard, with no rock in that span at guard height.
  - `test_prison_levels_light_the_main_path`: at least one lantern per 2 screens of maze area, and one within 160px of the goal.
  - `test_prison_levels_offer_more_than_one_route`: build a flood fill over the maze's open grid cells (the generator writes the grid rows into the scene as `Level.maze_rows: PackedStringArray` metadata for this). Then block each open cell in turn, except the start and goal cells. No single blocked cell may cut the start off from the goal.
  - `test_the_first_lever_sits_beside_its_gate`: 4-4's lever and gate fit inside one 1280×720 view at the camera zoom.
  - The existing never-fewer-enemies and enemy-fit rules extend to 4-4.

- [ ] **Step 2: Add 4-4 to `chapter_4.tres` and run; confirm failures.**

- [ ] **Step 3: Draw the 4-4 grid and generate it.** Render the way in, the lever beside its gate, the guard post, the shortcut wall and the gate, and look at each render. Put the paths in the report.

- [ ] **Step 4: Run the rule tests green.**

- [ ] **Step 5: Write 4-4's route and run the chapter e2e.**
  Command: `godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 4`
  Expected: 4-1 to 4-4 clear from the map, each with at least 3/5 hearts.

- [ ] **Step 6: Run the full `./run_tests.sh`** in the background and wait for exit 0 with pristine output.

- [ ] **Step 7: Commit** `feat: add 4-4, the first level of the prison` as one green commit with the scene, generator, chapter resource, route and tests, then push.

---

### Task 10: Level 4-5, a deeper maze

**Files:**
- Modify: `tools/levels/make_chapter4.py`, `resources/chapter_4.tres`, `tests/e2e/routes.gd`, `tests/integration/test_chapter_levels.gd`
- Create: `scenes/levels/level_4_5.tscn`

**Interfaces:**
- Produces 4-5, roughly **3 screens tall and 3-4 wide**. It contains:
  - **a lever whose gate is out of view** (the pan shows it);
  - two routes that rejoin;
  - **its goal behind a breakable wall** (`hides = "gate"`);
  - one or more guard packs;
  - at least as many enemies as 4-4;
  - `darkness` about `0.45`.

- [ ] **Step 1: Write the failing rule tests:**
  - `test_four_five_pans_to_a_gate_out_of_view`: its lever and gate do not fit in one view.
  - `test_four_five_hides_its_gate_behind_a_breakable_wall`
  - 4-5 joins `PRISON_LEVELS`, and the enemy-count rule extends to it.

- [ ] **Step 2: Add 4-5 to `chapter_4.tres`; confirm failures.**

- [ ] **Step 3: Draw the grid, generate it, render the key spots and look at them.**

- [ ] **Step 4: Run the rule tests green; write the route; run `play_chapter.gd -- 4`.** Expected: 4-1 to 4-5 clear, each with at least 3/5 hearts, ending "Chapter complete!".

- [ ] **Step 5: Run the full `./run_tests.sh` and confirm exit 0.**

- [ ] **Step 6: Commit** `feat: add 4-5, deeper into the prison` as one green commit, then push.

---

### Task 11: Docs and knowledge capture

**Files:**
- Modify:
  - `README.md`: a chapter 4 prison section (4-4 and 4-5 with foe counts), the breakable wall, the lever and iron gate, the guard and his packs, the text-grid mazes and their legend, and the new tests in the tests list
  - Workspace `CLAUDE.md` Games line
  - Workspace `docs/notes/godot-testing.md`: heading-aware bot, levers and holds, the grid fixtures, and the Python unittest step
  - Workspace `docs/session-reflections/2026-12-10.md`: append a prison batch section
- Create: `docs/decisions/2026-12-10-cube-hopper-temple-prison.md`, in the workspace decision format: Context, Decision, Rationale, Alternatives Considered, Consequences, Related Code. It should cover:
  - breakable walls replacing hidden gates;
  - packs on lost runs;
  - text grids;
  - the hold without pausing the tree.

- [ ] **Step 1: Write the docs** from the task reports and the code (real numbers only).
- [ ] **Step 2: Run `./run_tests.sh`** and confirm exit 0.
- [ ] **Step 3: Commit both repos.** In the game repo: `docs: describe the prison, breakable walls, levers and the spear guard`, then push. In the workspace repo: `docs: record the prison batch` (it has no remote).
