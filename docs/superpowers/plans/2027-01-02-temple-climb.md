# Temple Climb (chapter 4 piece 2, build 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build 4-9 to 4-11, the climb inside the temple. It adds locked fight rooms, mist with light holes, unlit lanterns, guards stepping out of the mist after a swirl, the temple-hall look, and Kasumi following Hopmaru in every level once she is freed.

**Architecture:** The climb levels are text grids built by `tools/levels/make_chapter4.py`, like the prison.
- The generator gains new cells: `D` doors, `u` unlit lanterns and `x` extra-pack spots.
- It also gains new spec keys: `rooms`, `mist`, `ambushes`, `style` and `backdrop`.
- `maze_route.py` gains "a locked room can't be skipped" and "the way on is never unlit in mist".

Runtime rules live in pure classes with unit tests: `RoomRules`, `MistRules` and `AmbushRules`. The scene scripts are thin: `LockedRoom`, `SlidingDoor`, `Mist`, `MistAmbush`, `MistSwirl`, and a script for `StoneLantern`. `level.gd` adds three things: it spawns a following Kasumi, it keeps safe ground out of shut rooms, and it puts lost-run packs into rooms.

**Tech Stack:**
- Godot 4.7 and GDScript, with GUT 9.7.1 for unit and integration tests.
- Python 3 unittest for the level generator.
- Headless e2e bots driven by `./run_tests.sh`.

**Spec:** `docs/superpowers/specs/2027-01-02-chapter-4-temple-climb-and-benkei-design.md`. This plan covers the sections "Build 1: the climb" and "Kasumi everywhere". Builds 2 and 3 get their own plans.

## Global Constraints

- Strict TDD: write the failing test first, watch it fail, then write the least code that passes. Test output must be pristine: no stray warnings, errors or prints.
- Every code file starts with two `# ABOUTME: ` lines. Comments are evergreen. Never remove an existing comment unless it is provably false. No "new", "improved" or "enhanced" in names. No mock modes.
- Never commit with `--no-verify`, `--no-hooks` or `--no-pre-commit-hook`. Use conventional, imperative commits ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Commit and push (`git push`, branch `main`) after each task.
- **Save safety:**
  - Never launch the game from an agent without `-s` or `--headless`.
  - No test touches `user://saves/` or `user://progress*.cfg`; `-s` and headless runs use `user://test_saves/`.
  - After any Godot run, these fingerprints must be unchanged: `~/Library/Application Support/Godot/app_userdata/Cube Hopper/saves/slot_1.cfg` md5 `e5472ea245f0fe15d733c0bb5e49d2f2` and `saves/slots.cfg` md5 `ff12e0635e29274539e7a625261b0cae`.
- **Generated scenes:** regenerate with `python3 tools/levels/make_chapter4.py`. Never hand-edit a generated `.tscn`.
- **No jump-through floors:** every grid level has `maze_route.jumpable_ledges(...) == ACCEPTED_POKES.get(name, [])`, and new levels get `[]`. Climbs top out sideways under rock. No kick chain is ever required, and none opens a way past a shut door or gate.
- **Chapter rules:**
  - never fewer enemies than the level before (boss levels excepted);
  - `foe_pace` stays 0.65;
  - one secret heart per chapter (already in 4-2);
  - every required Hook gap is beyond the no-Hook reach.
- **Spec numbers:**

  | Thing | Value |
  |---|---|
  | Hopmaru's clear circle in mist | 96 px |
  | Lit lantern's clear circle | 256 px |
  | Mist swirl before a guard steps out | 0.5 s |
  | Locked rooms per climb level | 3 to 5, each level longer than 4-7 |
  | Climb levels 4-9 / 4-10 / 4-11 | no mist / mist in patches / mostly mist |

- **Art:** text pixel grids in `art/`, registered in `scripts/sprite_builds.gd`, built with `godot --headless -s res://tools/build_sprites.gd`. Original art in the game palette.
- **Controls:** every on-screen prompt goes through the `Controls` templates (`{slash}`, `{hook}` and so on).
- **Long suites:**
  - `./run_tests.sh` takes 17+ minutes; use a Bash timeout of 600000 and run it in the foreground.
  - A single GUT file: `godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/unit/test_x.gd -gexit`.
  - Python: `python3 -m unittest discover -s tools/levels -p 'test_*.py'`.
  - An e2e run passes only if it prints `^E2E PASS`.

## Review Focus

1. **A pit fall inside a shut room.** Hopmaru comes back outside the entry door. The exit door stays shut until the pack is beaten, and the pack stays as it was. (Task 2: `test_a_fall_in_a_shut_room_comes_back_outside_and_the_exit_stays_shut`.)
2. **A foe that dies outside the room or leaves the tree**, for example knocked into a pit or freed. It still counts as beaten, so the room never stays shut forever. (Task 2: `test_a_foe_freed_or_fallen_counts_as_beaten`.)
3. **Kasumi crossing a shut door.** She never trips a room, never counts as a foe, and never stops at a door. (Task 2: `test_kasumi_never_trips_a_room`.)
4. **A goal, lever or door deep in mist with no light near it.** The Python rule rejects the level. (Task 3: `test_every_way_on_in_mist_has_a_lantern_near_it`.)
5. **A reset or lost run in the middle of a room.** The fresh level starts with every door open and every room waiting. A lost run's extra pack stands inside a room. (Task 4: `test_a_lost_run_s_extra_pack_stands_in_the_biggest_room`; Task 2: `test_a_fresh_level_has_every_room_waiting`.)

---

### Task 1: Kasumi follows in every level once she is freed

**Files:**
- Modify: `scripts/kasumi.gd`, `scripts/level.gd`, `scripts/boss_arena.gd`, `scripts/kasumi_cage.gd`
- Test: `tests/integration/test_kasumi_everywhere.gd` (create), `tests/e2e/play_chapter.gd` (assert she follows in a chapter 1 level when the e2e save has 4-8 cleared, and does not before)

**Interfaces:**
- Produces:
  - `Kasumi.FREED_BY := "res://scenes/levels/level_4_8.tscn"`.
  - `Kasumi.wait_at(spot: Vector2) -> void`: stops following and stands at the spot in the idle pose.
  - `Kasumi.resume() -> void`: follows the same player again, blinking to him in a puff.
  - `Kasumi.is_waiting() -> bool`.
  - `Level.kasumi() -> Kasumi`: the following Kasumi, or null.
  - `KasumiCage.stand_empty() -> void`: the cage on the floor, door open, Kasumi hidden.

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_kasumi_everywhere.gd`. Give each test its own `ProgressStore` progress (the way the existing level integration tests set up progress; follow `tests/integration/test_boss_level.gd`).
  - `test_no_kasumi_before_the_prison_pit_is_cleared`: load `level_1_1.tscn` with nothing cleared. `level.kasumi() == null`.
  - `test_she_follows_in_an_earlier_level_once_freed`: mark `Kasumi.FREED_BY` cleared, then load `level_1_1.tscn`. `level.kasumi() != null`, `level.kasumi().is_following()`, and after 40 physics frames of the player walking right, she is within 64 px of him and behind him.
  - `test_she_follows_in_a_prison_maze_once_freed`: the same on `level_4_5.tscn`.
  - `test_she_blinks_back_after_a_pit_fall`: her `blinked` signal fires after `player.fall_into_pit(...)`.
  - `test_replaying_the_pit_shows_an_empty_open_cage`: with 4-8 cleared, load `level_4_8.tscn`. The cage `is_open()`, its Kasumi is hidden, and `level.kasumi().is_following()`.
  - `test_she_waits_at_the_arena_entry_during_a_boss_fight`: with 4-8 cleared, load `level_3_7.tscn` (Kagari) and start the fight. `level.kasumi().is_waiting()`, and her x is outside the arena's entry gate (the side Hopmaru came from). When the arena is cleared, `is_following()` again.
  - `test_the_first_rescue_still_uses_the_cage_s_kasumi`: with 4-8 not cleared, load `level_4_8.tscn`. `level.kasumi() == null`, and the cage holds her as today.
- [ ] **Step 2: Run them and see them fail:** `godot --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/integration/test_kasumi_everywhere.gd -gexit`. Expected: FAIL, because `kasumi()` doesn't exist.
- [ ] **Step 3: Implement.**
  - In `level.gd` `_ready()`, after the player spawns: if `ProgressStore.of(self).progress.is_cleared(Kasumi.FREED_BY)`, instance `res://scenes/kasumi.tscn` as child `Kasumi` and call `follow(player)`. In 4-8, also call the arena cage's `stand_empty()`.
  - `BossArena._start` calls `level.kasumi().wait_at(<entry side of trigger_x, 48 px outside the entry gate, on Hopmaru's floor>)` when there is one. `_on_boss_defeated` (after the slow motion) calls `resume()`.
  - The first rescue's follow in `_on_cage_opened` stays as it is.
- [ ] **Step 4: Run the file and see it pass.** Then extend `tests/e2e/play_chapter.gd -- 1` so that on its last level it asserts `kasumi() == null` (4-8 is never cleared in that save). Add an e2e check to `tests/e2e/play_level.gd`: write `Kasumi.FREED_BY` cleared into its own test save before loading, and assert she is following at the goal. Run both e2e scripts and expect `E2E PASS`.
- [ ] **Step 5: Commit:** `git commit -m "feat: Kasumi follows in every level once she is freed"`, then push.

### Task 2: Sliding doors and locked fight rooms

**Files:**
- Create: `scripts/room_rules.gd`, `scripts/locked_room.gd`, `scripts/sliding_door.gd`, `scenes/sliding_door.tscn`, `scenes/locked_room.tscn`, `art/sliding_door.pxl` (registered in `scripts/sprite_builds.gd`), `tests/fixtures/locked_room.tscn` (hand-built fixture: two doors, one room, two spear guards and a pit inside)
- Modify: `scripts/level.gd` (`_danger_zones` also takes `room.no_safe_ground()` rects from every node in group `LockedRoom.GROUP`)
- Test: `tests/unit/test_room_rules.gd`, `tests/integration/test_locked_room.gd`

**Interfaces:**
- Produces:
  - `class_name RoomRules extends RefCounted`, pure.
    - States: `enum State { WAITING, SHUT, REOPENED, CLEARED }`.
    - `func enter(door_index: int) -> void`: from WAITING or REOPENED, goes to SHUT and remembers the entry door.
    - `func leave() -> void`: from SHUT, goes to REOPENED.
    - `func foe_beaten(remaining: int) -> void`: with `remaining == 0`, goes to CLEARED from any state.
    - `func door_shut(door_index: int) -> bool`: WAITING and CLEARED keep every door open; SHUT keeps every door shut; REOPENED keeps only the entry door open.
    - `var state: State`.
  - `class_name SlidingDoor extends StaticBody2D`: `@export var height: float`, `func shut() -> void`, `func open() -> void`, `func is_shut() -> bool`, `signal moved`. It slides down from the rock above in `SLIDE_TIME := 0.25`. While shut it blocks Hopmaru, foes, shuriken and the Hook (world layer). It starts open.
  - `class_name LockedRoom extends Area2D`:
    - `const GROUP := &"locked_rooms"`.
    - `@export var doors: Array[NodePath]`, `@export var foes: Array[NodePath]`, `@export var spans: Array[Rect2]` (its cells as rects, in level px).
    - `func add_foe(foe: Enemy) -> void`, `func rules() -> RoomRules`, `func no_safe_ground() -> Array` (the `spans`, or `[]` once CLEARED).
    - It is entered when the Player's body is wholly inside a span. The entry door is the one nearest him then. It is left when no part of him is inside. A foe counts as beaten on `defeated`, or when it is no longer `is_instance_valid`.

- [ ] **Step 1: Write the failing unit tests** in `tests/unit/test_room_rules.gd`:
  - `test_a_waiting_room_keeps_every_door_open`
  - `test_entering_shuts_every_door`
  - `test_leaving_a_shut_room_reopens_only_the_entry_door`
  - `test_entering_again_shuts_the_entry_door_again`
  - `test_the_last_foe_beaten_opens_every_door_for_good`: enter, then `foe_beaten(0)`; after that, `leave()` and `enter(1)` keep CLEARED and every door open.
  - `test_a_room_with_no_foes_left_before_entry_is_cleared`
- [ ] **Step 2: Run and see them fail:** `-gtest=res://tests/unit/test_room_rules.gd`. Expected: FAIL.
- [ ] **Step 3: Implement `RoomRules`.**
- [ ] **Step 4: Write the failing integration tests** in `tests/integration/test_locked_room.gd` on `tests/fixtures/locked_room.tscn`:
  - `test_a_fresh_level_has_every_room_waiting`: doors open, state WAITING.
  - `test_walking_in_shuts_both_doors_behind_and_ahead`
  - `test_a_shut_door_stops_hopmaru_foes_shuriken_and_the_hook`: a thrown shuriken and a Hook shot at a shut door stop at it.
  - `test_beating_the_pack_opens_both_doors`
  - `test_a_fall_in_a_shut_room_comes_back_outside_and_the_exit_stays_shut`: walk in, drop into the fixture's pit. Hopmaru respawns outside the entry door, the entry door is open, the exit door is shut, and the guards still standing are still there.
  - `test_a_foe_freed_or_fallen_counts_as_beaten`: `queue_free()` one guard and defeat the other; the room is CLEARED.
  - `test_kasumi_never_trips_a_room`: a following Kasumi walking in ahead of him changes nothing.
  - `test_safe_ground_is_never_recorded_inside_a_shut_room`
- [ ] **Step 5: Run and see them fail.** Then implement `SlidingDoor`, `LockedRoom`, the fixture, the door art (a dark wooden lattice door, 16 px wide art drawn at 2x), and the `level.gd` `_danger_zones` change.
- [ ] **Step 6: Run both files and see them pass.** Then run the whole GUT suite (`godot --headless -s addons/gut/gut_cmdln.gd`) and expect every test green with pristine output.
- [ ] **Step 7: Commit:** `feat: add sliding doors and locked fight rooms`, then push.

### Task 3: Grid cells and route rules for rooms, mist and the temple halls

**Files:**
- Modify: `tools/levels/maze_grid.py` (LEGEND: `"D": "sliding door (a vertical run is one door)"`, `"u": "unlit stone lantern"`, `"x": "extra pack spot (a horizontal run is one spot)"`; `Maze.doors()`; `Maze.room(seed)`)
- Modify: `tools/levels/maze_route.py` (`D` blocks like a shut gate when the room is shut; `room_skippable`, `unlit_ways_on`)
- Modify: `tools/levels/make_chapter4.py` (`grid_level` reads the spec keys `style`, `backdrop`, `rooms`, `mist`, `ambushes`; writes doors, rooms, unlit lanterns, spots, mist and ambushes)
- Test: `tools/levels/test_maze_grid.py`, `tools/levels/test_maze_route.py`, `tools/levels/test_grid_level.py`

**Interfaces:**
- Produces, in Python:
  - `Maze.doors() -> list[list[(col,row)]]`: vertical runs of `D`.
  - `Maze.room(seed) -> set[(col,row)]`: flood fill from a seed over cells that are neither rock nor `D`, across `-` too.
  - `maze_route.room_skippable(maze, room_cells, doors) -> bool`: True when the goal can be reached from the start with that room's doors shut.
  - `maze_route.unlit_ways_on(maze, mist_rects) -> list`: every `G`, `L` or `D` cell inside mist with no `o` or `u` within 4 cells (Chebyshev).
- Produces, in the scene (names later tasks and `level.gd` rely on):
  - `Door%d` (`sliding_door.tscn`, `height` set, hung from rock and reaching a floor like an iron gate).
  - `Room%d` (`locked_room.tscn`, with `doors`, `foes` and `spans` filled).
  - `Lantern%d` with `lit = false` for `u`.
  - `ExtraPackSpot%d` (Marker2D at the spot's floor middle, with meta `room` = NodePath to its room), ordered by their room's floor-cell count, largest first.
  - `Mist` (instance of `scenes/mist.tscn`, with `rects` in px).
  - `Ambush%d` (`mist_ambush.tscn`, `foe` = NodePath).
- Spec keys:
  - `"rooms": [(col,row), ...]`: one seed cell per room.
  - `"mist": [(col,row,w,h), ...]`: in cells.
  - `"ambushes": [(col,row), ...]`: cells of foes that step out of the mist; each must lie in mist.
  - `"style"`: Platform.Style int, default `PRISON`.
  - `"backdrop"`: an ext resource id, default `"26_prison_backdrop"`.
- The scenes `mist.tscn`, `mist_ambush.tscn` and the hall backdrop are made in Tasks 5 to 7. This task writes their nodes and resources, and its Python tests check the text only. Add the resources to `GRID_RESOURCES`: `31_sliding_door`, `32_locked_room`, `33_mist`, `34_mist_ambush`, `35_hall_backdrop`.

- [ ] **Step 1: Write the failing Python tests.**
  - `test_maze_grid.py`: `test_a_vertical_run_of_D_is_one_door`; `test_a_room_floods_to_rock_and_doors`; `test_the_legend_knows_unlit_lanterns_and_pack_spots`.
  - `test_maze_route.py`:
    - `test_a_room_on_the_only_way_cannot_be_skipped`;
    - `test_a_room_beside_the_way_can_be_skipped` (a bypass corridor);
    - `test_a_lit_or_unlit_lantern_near_a_goal_in_mist_lights_the_way`;
    - `test_a_goal_in_mist_with_no_lantern_near_is_reported`;
    - `test_a_shut_door_blocks_like_a_shut_gate` (`reachable(..., gates_shut=True)` treats `D` like `I`).
  - `test_grid_level.py`:
    - `test_a_door_becomes_a_sliding_door_hung_from_rock_to_a_floor`;
    - `test_a_room_lists_its_doors_its_foes_and_its_spans`;
    - `test_a_room_seed_in_rock_or_a_room_with_one_door_is_rejected`;
    - `test_an_unlit_lantern_is_written_unlit`;
    - `test_pack_spots_are_ordered_by_their_room_s_size`;
    - `test_a_pack_spot_outside_every_room_is_rejected`;
    - `test_mist_rects_are_written_in_pixels`;
    - `test_an_ambush_outside_the_mist_or_on_no_foe_is_rejected`;
    - `test_style_and_backdrop_default_to_the_prison`.
  - In the per-level class (`DeepMazeTest` or a sibling), add over every grid level that has `rooms`: `test_no_room_can_be_skipped` and `test_every_way_on_in_mist_has_a_lantern_near_it`.
- [ ] **Step 2: Run them and see them fail:** `python3 -m unittest discover -s tools/levels -p 'test_*.py'`. Expected: FAIL on the new tests.
- [ ] **Step 3: Implement.** A room needs at least two doors touching its cells. A door's cells belong to no room. Foes of a room are the foe cells (`P` guards, `s a m n`) inside its flood fill; ambush foes are included.
- [ ] **Step 4: Run and see them pass.** Then regenerate (`python3 tools/levels/make_chapter4.py`) and check that `git diff --stat scenes/` is empty: no existing level changes.
- [ ] **Step 5: Commit:** `feat: draw doors, rooms, mist and unlit lanterns in maze grids`, then push.

### Task 4: Lost-run packs stand in the rooms

**Files:**
- Modify: `scripts/level.gd` (`_bring_extra_packs`)
- Test: `tests/integration/test_chapter_levels.gd` or `tests/integration/test_locked_room.gd` (extend)

**Interfaces:**
- Consumes: `ExtraPackSpot%d` markers with meta `room` (Task 3), `LockedRoom.add_foe` (Task 2), `Level.MAX_EXTRA_PACKS`.
- Produces: in a level with `ExtraPackSpot` markers, extra pack *k* (1-based, up to `mini(extra, MAX_EXTRA_PACKS, spot count)`) is a copy of the level's first pack, in a line at spot *k* at `GUARD_SPACING`, facing as the first pack faces, joined to that room with `add_foe`. Levels without spots keep today's behaviour.

- [ ] **Step 1: Write the failing tests:**
  - `test_a_lost_run_s_extra_pack_stands_in_the_biggest_room`: on a grid fixture with two rooms and spots (add `tests/fixtures/room_maze.tscn` to `FIXTURES` in `make_chapter4.py`), with extra foes 1.
  - `test_two_lost_runs_fill_the_two_biggest_rooms`.
  - `test_extra_packs_in_a_room_keep_it_shut_until_they_fall`.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run and see them pass.** Then run the full GUT suite and expect it green.
- [ ] **Step 5: Commit:** `feat: send lost-run packs into locked rooms`, then push.

### Task 5: Unlit lanterns a slash lights

**Files:**
- Create: `scripts/stone_lantern.gd`
- Modify: `scenes/stone_lantern.tscn` (script; a `Hurtbox` child on the hittable layer), `art/stone_lantern.pxl` (an `unlit` frame: cold stone, dark window), `scripts/level.gd` (`_darken` only burns and glows lit lanterns)
- Test: `tests/integration/test_stone_lantern.gd`

**Interfaces:**
- Produces:
  - `class_name StoneLantern extends AnimatedSprite2D`: `@export var lit: bool = true`, `signal lit_up`, `func is_lit() -> bool`, `func light() -> void`.
  - A slash, spin or dash slash hitting its Hurtbox calls `light()`. Shuriken don't. It stays lit for the rest of the run.
  - Lit lanterns are in group `lanterns` (as today). `Mist` reads lit lanterns from that group.
- [ ] **Step 1: Write the failing tests:**
  - `test_a_lantern_starts_lit_unless_told`;
  - `test_a_slash_lights_an_unlit_lantern`;
  - `test_a_shuriken_does_not`;
  - `test_a_lit_lantern_in_a_dark_level_glows`;
  - `test_an_unlit_one_does_not_glow_until_lit`;
  - `test_lighting_is_not_undone_by_more_hits`.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.** Rebuild the sprites (`godot --headless -s res://tools/build_sprites.gd`) and check that `tests/integration/test_art_assets.gd` still passes.
- [ ] **Step 4: Run them and see them pass.** Then run the full GUT suite.
- [ ] **Step 5: Commit:** `feat: light unlit lanterns with a slash`, then push.

### Task 6: Mist with clear circles, and eyes in the mist

**Files:**
- Create: `scripts/mist_rules.gd`, `scripts/mist.gd`, `scenes/mist.tscn`, `shaders/mist.gdshader` (if a shader is used; a `_draw` with a soft texture is also fine)
- Test: `tests/unit/test_mist_rules.gd`, `tests/integration/test_mist.gd`

**Interfaces:**
- Produces:
  - `class_name MistRules extends RefCounted`, pure, with `const PLAYER_CLEAR := 96.0` and `const LANTERN_CLEAR := 256.0`.
    - `static func in_mist(point: Vector2, rects: Array) -> bool`
    - `static func is_clear(point: Vector2, holes: Array) -> bool`: each hole is a `Vector3(x, y, radius)`.
    - `static func hidden(point: Vector2, rects: Array, holes: Array) -> bool`
  - `class_name Mist extends Node2D`:
    - `@export var rects: Array[Rect2]`
    - `func holes() -> Array`: the player at 96 px, plus every lit lantern in group `lanterns` under the level at 256 px.
    - `func hides(point: Vector2) -> bool`
  - It draws a soft, pale grey-violet mist over its rects, with a feathered edge, above the level's sprites and below the HUD, with the holes cut out. The mist drifts slowly.
  - Each `Enemy` the mist hides is drawn as a pair of faint pale eyes at its head, facing its way. Nothing else of it shows.
- [ ] **Step 1: Write the failing unit tests:**
  - `test_a_point_in_a_rect_is_in_mist`
  - `test_a_point_inside_a_hole_is_clear`
  - `test_hidden_needs_mist_and_no_hole`
  - `test_the_clear_radii_match_the_spec` (96, 256)
- [ ] **Step 2: Run and see them fail, then implement `MistRules` and see them pass.**
- [ ] **Step 3: Write the failing integration tests** on a small grid fixture with `mist` (add `tests/fixtures/mist_maze.tscn` to `FIXTURES`):
  - `test_hopmaru_always_stands_in_a_clear_circle`
  - `test_a_lit_lantern_clears_its_circle`
  - `test_lighting_a_lantern_opens_a_hole_there`
  - `test_a_foe_in_the_mist_shows_only_its_eyes` (`mist.hides(foe.global_position)`, and its eyes are in the draw list)
  - `test_a_foe_in_a_clear_circle_shows_whole`
  - `test_the_mist_draws_under_the_hud`
- [ ] **Step 4: Implement `Mist` and see the tests pass.** Then take one headless screenshot of the fixture for the report (the way `tests/e2e` screenshot helpers do, into the scratchpad) and describe what it shows.
- [ ] **Step 5: Commit:** `feat: add mist that lights and Hopmaru clear`, then push.

### Task 7: Guards step out of the mist after a swirl

**Files:**
- Create: `scripts/ambush_rules.gd`, `scripts/mist_ambush.gd`, `scenes/mist_ambush.tscn`, `scripts/mist_swirl.gd`, `scenes/mist_swirl.tscn`, `art/mist_swirl.pxl` (registered)
- Test: `tests/unit/test_ambush_rules.gd`, `tests/integration/test_mist_ambush.gd`

**Interfaces:**
- Produces:
  - `class_name AmbushRules extends RefCounted`, pure:
    - `const WAKE_REACH := 256.0`, `const SWIRL_TIME := 0.5`
    - `enum State { HIDDEN, SWIRLING, OUT }`
    - `func tick(delta: float, player_distance: float) -> void`: HIDDEN goes to SWIRLING once the distance is ≤ WAKE_REACH; SWIRLING goes to OUT after SWIRL_TIME.
    - `var state`
  - `class_name MistSwirl extends Node2D`: `func play() -> void`, `signal finished`, and a swirl animation lasting `AmbushRules.SWIRL_TIME`. **Build 2 reuses this for Benkei's shadow.**
  - `class_name MistAmbush extends Node`, with `@export var foe: NodePath`:
    - While HIDDEN, the foe is hidden, its processing is off and its hitbox and body are off; it can't be hit or hooked.
    - On SWIRLING, it plays a MistSwirl at the foe's spot.
    - On OUT, the foe shows and acts.
- [ ] **Step 1: Write the failing unit tests:**
  - `test_a_hidden_foe_wakes_when_hopmaru_comes_within_reach`
  - `test_the_swirl_lasts_half_a_second_before_the_foe_steps_out`
  - `test_a_foe_out_stays_out`
- [ ] **Step 2: Run and see them fail, then implement `AmbushRules` and see them pass.**
- [ ] **Step 3: Write the failing integration tests** on `tests/fixtures/mist_maze.tscn` with one ambush guard:
  - `test_a_hidden_foe_cannot_be_hit_or_hooked`
  - `test_the_swirl_always_plays_before_the_foe_appears`
  - `test_a_foe_in_a_room_keeps_the_room_shut_until_beaten_even_before_it_steps_out`
- [ ] **Step 4: Implement and see the tests pass.** Then run the full GUT suite.
- [ ] **Step 5: Commit:** `feat: guards step out of the mist after a swirl`, then push.

### Task 8: The temple halls' look

**Files:**
- Modify: `scripts/platform.gd` (add `HALL` after `PLANK` in `Style`, so it is 9; the enum only grows), `art/temple_hall_tiles.pxl` (create: dark wood floor top and fill, red-pillar face), `scripts/sprite_builds.gd`
- Create: `scenes/temple_hall_backdrop.tscn` with art `art/temple_hall_far.pxl` and `art/temple_hall_mid.pxl`: dark wooden halls, red pillars, paper screens lit warm and hanging bells, built like `scenes/prison_backdrop.tscn`
- Modify: `tools/levels/make_chapter4.py` (`HALL = 9`)
- Test: `tests/integration/test_art_assets.gd`, `tools/levels/test_grid_level.py` (`test_the_hall_style_matches_the_platform_enum`), `tests/integration/test_platform.gd` (or wherever styles are tested: HALL draws its tiles)
- [ ] **Step 1: Write the failing tests** (the hall style's value, tiles drawn, the backdrop scene loads with its layers).
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Draw the art and build the sprites.** Take a headless screenshot of a fixture drawn in the HALL style with the hall backdrop, and describe it in the report.
- [ ] **Step 4: Run and see the tests pass.**
- [ ] **Step 5: Commit:** `feat: add the temple halls' tiles and backdrop`, then push.

### Task 9: 4-9 The Lower Halls

**Files:**
- Modify:
  - `tools/levels/make_chapter4.py` (LEVELS entry `level_4_9.tscn`);
  - `resources/chapter_4.tres` (level 9 and a map stop going up and right from 4-8's `(1160, 574)`);
  - `tests/e2e/routes.gd` (the route);
  - `tools/levels/test_maze_route.py` (`ACCEPTED_POKES` stays without 4-9).
- Test: the Python per-level rules, `tests/integration/test_chapter_levels.gd`, `tests/e2e/play_chapter.gd -- 4`

**Interfaces:**
- Consumes: Tasks 2 to 5 and 8. `style` HALL, `backdrop` `35_hall_backdrop`, no `mist`, `darkness` 0.3 (my call: dim enough for the lantern glow to read, far brighter than the prison).

Level rules:
- Root `LowerHalls`, title "The Lower Halls", `deep: True` so the per-level rules run.
- Built as a tower: it starts at the bottom (where 4-8's stairs end) and climbs floor by floor to the goal at the top.
- **3 to 5 locked rooms** (aim for 4), each with a mixed pack: spear guards `P` and monks `m`. The packs grow toward the top.
- Between rooms: stairs, wall climbs (no kick chains required), plank ledges that are not jumpable from below, and at least one required Hook ring.
- At least two `x` spots in different rooms.
- Longer than 4-7 in path cells (`len(maze_route.path(S, G))` with the doors open is more than 4-7's full route).
- At least as many enemies as 4-8.

- [ ] **Step 1: Write the failing tests:** add 4-9 to the chapter 4 expectations in `test_chapter_levels.gd` (the level count, its map stop, the hall backdrop exception beside the prison's), and a Python test `test_the_climb_levels_are_longer_than_the_oubliette`.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Draw the grid** with a comment above it in the style of 4-6 and 4-7: the lit way, each room, and where the way forks. Regenerate, then add the route to `routes.gd` so the RouteBot climbs it.
- [ ] **Step 4: Run** Python, the full GUT suite, and `godot --headless -s res://tests/e2e/play_chapter.gd -- 4`, and expect `E2E PASS`. Take headless screenshots of two rooms and the top for the report.
- [ ] **Step 5: Commit:** `feat: add 4-9 The Lower Halls`, then push.

### Task 10: 4-10 The Upper Halls

Same shape as Task 9, plus:
- `mist` in patches, covering about a third of the level's open cells (my call).
- At least 3 `u` unlit lanterns, with the way on near each.
- Enemies ≥ 4-9's.
- `unlit_ways_on == []`.
- Root `UpperHalls`, title "The Upper Halls".
- The route in `routes.gd` slashes the unlit lanterns it passes.
- Commit: `feat: add 4-10 The Upper Halls`.

### Task 11: 4-11 The Rooftop Stairs

Same shape as Task 10, plus:
- `mist` over about three quarters of the open cells.
- At least 3 `ambushes`, with at least one ambush pack inside a locked room.
- The level ends at the goal by a door onto the summit (the goal's gate). 4-12 is build 2.
- Root `RooftopStairs`, title "The Rooftop Stairs".
- Commit: `feat: add 4-11 The Rooftop Stairs`.

### Task 12: Docs and tracking

**Files:**
- Modify:
  - `README.md` (chapter 4 now runs to 4-11; the new grid cells and spec keys);
  - `docs/notes/chapter-4-story-arc.md` (a "Piece 2 designed" and "Build 1 built" section);
  - the workspace `CLAUDE.md` games line (chapter 4 up to 4-11, Kasumi everywhere).
- Create: `docs/decisions/2027-01-02-cube-hopper-temple-climb.md` (Decision record format: locked rooms, mist as an overlay with light holes, Kasumi everywhere, with the alternatives from the spec).
- [ ] **Step 1: Write the docs.**
- [ ] **Step 2: Run `./run_tests.sh`** in the foreground with a timeout of 600000 and expect every suite green. Check the save fingerprints.
- [ ] **Step 3: Commit:** `docs: record the temple climb`, then push.
