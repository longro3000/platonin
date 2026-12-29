# No Jump-Through Floors Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** no floor in 4-6 or 4-7 can be jumped up through. The climb and stair tops become solid; the Hook-down ledges stay one-way.

**Architecture:**
- A new maze_route rule, `jumpable_ledges`, finds `-` cells Hopmaru can reach from below.
- Each level's grid in `tools/levels/make_chapter4.py` is redrawn until that rule and every existing rule pass.
- The level scenes are regenerated, and the route bot's routes in `tests/e2e/routes.gd` follow the redraw.

**Tech Stack:** Python 3 unittest (tools/levels), Godot 4.7 GDScript, GUT 9.7.1, headless e2e.

**Spec:** `docs/superpowers/specs/2026-12-29-no-jump-through-floors-design.md`. Read it first: it lists every ledge and which kind it is.

## Global Constraints

- **File headers and naming:** every code file starts with two `# ABOUTME: ` lines. Comments are evergreen and describe the level as it is. Never remove a comment unless it is provably false; rewrite the level comments the redraw makes false. No "new", "improved" or "enhanced" names.
- **TDD:** write the failing test first and watch it fail. TEST OUTPUT MUST BE PRISTINE.
- **Git:** never use `--no-verify`, `--no-hooks` or `--no-pre-commit-hook`. Use conventional imperative commits ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`, and push to origin main after tests pass.
- **Never launch the game without `-s`.** Tests and probes never touch `user://saves/`, `user://progress.cfg` or `user://progress.*.cfg`, which is Nguyen Bui's real save. After Godot runs, `saves/` under `~/Library/Application Support/Godot/app_userdata/Cube Hopper/` must be unchanged. List it with `ls -la` before and after.
- **Levels:**
  - Regenerate scenes with `python3 tools/levels/make_chapter4.py`. Never hand-edit a generated `.tscn`.
  - Python tests: `cd tools/levels && python3 -m unittest`.
  - Kick chains (wall kick, air dash, wall kick) are never a required move and must not open a way past a shut gate.
  - The Hook-down ledges stay `-`: 4-6 row 12 cols 40–50; 4-7 row 8 cols 21–27 and 39–45; 4-7 row 28 cols 51–55.
- **Running Godot:** run it in the foreground; background runs are throttled about 10x.
  - Focused GUT: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=<stem>`.
  - The chapter e2e: `./run_tests.sh` uses `e2e -s res://tests/e2e/play_chapter.gd -- 4`. Run that godot line directly and check for `E2E PASS`.
  - Full `./run_tests.sh` takes 17+ minutes. Use timeout 600000, and run it in sections if it times out.

## Review Focus

1. **A fall past a shut gate:** an opened hole lets Hopmaru fall from the start side into a gate-locked part, which would bypass a lever. `test_gates_shut_block_the_goal`, plus the lever-order route, must catch it. Make sure each level's rule tests run on the redrawn grid.
2. **A climb that only a kick chain or the bot's perfect timing can do:** each climb the route needs is a 2-wide shaft with walls on both sides all the way up, the same as the long climbs that already work.
3. **A stair step reachable only by passing through it:** the new rule flags it; the stair must still be climbable after the swing.
4. **The Hook drop still working:** the 4-7 hint ledge still lets the Hook down onto the pack (`hook_carries_down`), and `pit_escape` passes.

---

### Task 1: The jumpable-ledge rule and 4-6 redrawn

**Files:**
- Modify:
  - `tools/levels/maze_route.py`: add `jumpable_ledges`.
  - `tools/levels/make_chapter4.py`: 4-6's grid and its comments.
  - `scenes/levels/level_4_6.tscn` (regenerated).
  - `tests/e2e/routes.gd`: 4-6's route.
- Test:
  - `tools/levels/test_maze_route.py`: unit tests, plus 4-6 in the per-level rules.
  - GUT `tests/integration/test_chapter_levels.gd`, if it pins 4-6's geometry.

**Interfaces:**
- Produces: `jumpable_ledges(maze) -> list` of `(col, row)`.
  - A `-` cell is flagged when the cell below it is open with rock (or a solid floor) right under that.
  - It is also flagged when the open column below it is at most 2 cells wide and walled by rock on both sides for at least 2 rows.

- [ ] **Step 1: Write the unit tests** in `test_maze_route.py`:
  - `test_a_ledge_one_cell_over_a_floor_can_be_jumped_through`
  - `test_a_ledge_over_a_narrow_walled_shaft_can_be_reached_by_wall_jumps`
  - `test_a_ledge_high_over_an_open_floor_cannot_be_reached`: 2 or more open cells below, with no shaft walls.
  - `test_a_solid_floor_with_a_hole_has_no_jumpable_ledge`
- [ ] **Step 2: Add the per-level check** `test_no_ledge_can_be_jumped_up_through` beside `test_gates_shut_block_the_goal` (around line 246). Run it: it fails for 4-6 (and 4-7) at the cells the spec lists.
- [ ] **Step 3: Implement `jumpable_ledges`.** Unit tests pass.
- [ ] **Step 4: Redraw 4-6's three climb tops** (row 7 cols 15–16, row 7 cols 28–29, row 15 cols 28–29) as solid rock with open holes, or reshape them, until:
  - 4-6 has no jumpable ledge;
  - every existing rule test passes for 4-6, especially "gates shut block the goal" and the levers-in-order route.
  - Rewrite 4-6's comment block to match.
- [ ] **Step 5: Regenerate the scenes.** Run the GUT chapter-level and maze tests (`-gselect=test_chapter_levels`, plus any test the regeneration touches).
- [ ] **Step 6: Update 4-6's route bot route.** Run the chapter 4 e2e: `godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 4`. Expected: `E2E PASS`.
- [ ] **Step 7: Run the full GUT suite and all the Python tests.** Then commit and push: `fix(levels): make 4-6's climb tops solid rock`.

### Task 2: 4-7 redrawn

**Files:**
- Modify:
  - `tools/levels/make_chapter4.py`: 4-7's grid, `ring_lift` if the stair moves, its hint position if needed, and its comments.
  - `scenes/levels/level_4_7.tscn` (regenerated).
  - `tests/e2e/routes.gd`: 4-7's route.
  - `tests/e2e/pit_escape.gd`, only if the stair's cells move.
- Test:
  - `tools/levels/test_maze_route.py`: 4-7 joins the per-level jumpable check.
  - GUT `tests/integration/test_chapter_levels.gd` (4-7's ring/stair/hint tests).

**Interfaces:**
- Consumes: `jumpable_ledges` (Task 1).

- [ ] **Step 1: Confirm 4-7 is in the per-level `test_no_ledge_can_be_jumped_up_through`,** and watch it fail at row 18 cols 14–15 and 24–25, and at the stair, rows 28–29 cols 39–43.
- [ ] **Step 2: Redraw 4-7's two climb tops** as solid rock with holes, keeping the gate logic (spec, "What has to stay true").
- [ ] **Step 3: Redraw the oubliette's stair as solid steps:**
  - The plain held swing from Ring3 (no pumping) still lets Hopmaru go onto the low step from above.
  - The next step and the rim are reached by plain jumps onto their tops, never through them.
  - The stair still stands out in the open, too high to jump onto from the floor and far from any wall, so the oubliette still needs the Hook.
  - Keep the rock lip.
- [ ] **Step 4: Pass the rules.** Every rule test for 4-7 passes, with no jumpable ledge. `hook_carries_down` is still true for the hint ledge (row 28 cols 51–55). Rewrite 4-7's comment block to match.
- [ ] **Step 5: Regenerate the scenes and fix 4-7's route.** Run these:
  - `-gselect=test_chapter_levels`;
  - `godot --headless --fixed-fps 60 -s res://tests/e2e/pit_escape.gd`;
  - the chapter 4 e2e (`-- 4`);
  - `godot --headless --fixed-fps 60 -s res://tests/e2e/maze_course.gd`, if it covers 4-7.
  - Each must print `E2E PASS`.
- [ ] **Step 6: Run the full `./run_tests.sh`.** Then commit and push: `fix(levels): make 4-7's climb tops and stair solid`.
