# Save Slots Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** three save slots behind a slot screen, where no crash, stray press or test script can lose a player's progress.

**Architecture:**
- `SaveFile` does crash-safe writes, backups, set-aside broken files and recoverable deletes for any one save path.
- `SaveSlots` maps slots 1–3 to paths under a root folder. It also remembers the last slot played, migrates the old single save, and picks a test-only root for `-s` script runs.
- `ProgressStore` (the `Progress` autoload) keeps its public game API, and gains `use_slot`.
- A new `TitleScreen` scene becomes the start scene.

**Tech Stack:** Godot 4.7 GDScript; GUT 9.7.1 (`assert_push_error`, `assert_push_warning`); headless e2e scripts.

**Spec:** `docs/superpowers/specs/2026-12-28-save-slots-design.md`. Read it before starting.

## Global Constraints

- Every code file starts with two `# ABOUTME: ` lines. Comments are evergreen. Never remove a comment unless it is provably false. No "new", "improved" or "enhanced" names.
- Strict TDD: write the failing test first, and watch it fail. Test output must be pristine. Every expected `push_error` or `push_warning` is asserted with `assert_push_error` / `assert_push_warning`.
- Never use `--no-verify`, `--no-hooks` or `--no-pre-commit-hook`.
- Conventional imperative commits, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Commit and push to `origin main` after the task's tests pass.
- **Never read, write, rename or delete anything under `user://saves/`, `user://progress.cfg` or `user://progress.*.cfg` from a test or probe.** That is Nguyen Bui's real save: `~/Library/Application Support/Godot/app_userdata/Cube Hopper/`. Tests use their own `user://test_*` paths.
- **Paths:**
  - Player root: `"user://saves/"`.
  - Script-run root: `"user://test_saves/"`.
  - Old save: `"user://progress.cfg"`, migrated to `"user://progress.migrated.cfg"`.
  - Slot files: `slot_N.cfg`, `slot_N.backup.cfg`, `slot_N.deleted.cfg`, `slot_N.broken.cfg`, `slot_N.tmp.cfg`.
  - Last slot played: `slots.cfg` with `[slots] last=N`.
- **Slot values:**
  - Exactly 3 slots, labelled `"Slot 1"`, `"Slot 2"`, `"Slot 3"`.
  - Delete hold: 2.0s on `reset` (R / View).
  - Input grace when the screen opens: 0.25s.
- **Messages:**
  - Backup warning: `push_warning("slot N save could not be read; loaded its backup")`, with N being the slot number. For a non-slot path, use the file path in place of "slot N".
- Run long suites in the foreground. Background Godot runs are throttled about 10x.
- **Test commands:**
  - Focused GUT: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=<file stem>`.
  - e2e: `godot --headless --fixed-fps 60 -s res://tests/e2e/<x>.gd`.
  - Full suite: `./run_tests.sh`.

## Review Focus

1. **A level launched directly** (editor F6) when no slot was ever played saves into Slot 1 and doesn't crash. Test in Task 2.
2. **Cancelling a delete:** moving the cursor, or releasing `reset`, during the 2s hold cancels it. A later hold starts from 0. Test in Task 3.
3. **A save after a backup fallback** keeps the good backup. After loading from backup (main set aside as broken), the next save writes a main file and the backup still holds the good older version. Test in Task 1.
4. **No double migration:** migration never runs when `saves/` already has a slot file, even if `progress.cfg` exists. Neither file changes. Test in Task 2.
5. **The `map` press that leaves a level** for the map doesn't also bounce the map to the slot screen. Test in Task 3.

---

### Task 1: SaveFile — safe writes, backups, recoverable deletes

**Files:**
- Create: `scripts/save_file.gd` (`class_name SaveFile`, `extends RefCounted`, static functions only)
- Modify: `scripts/progress_store.gd`. `_load`, `_save` and `clear` go through `SaveFile`.
- Test: `tests/unit/test_save_file.gd` (new); update `tests/integration/test_progress_store.gd`

**Interfaces:**
- Produces:
  - `static func sibling(path: String, tag: String) -> String`. For example, `"user://x/slot_1.cfg", "backup"` gives `"user://x/slot_1.backup.cfg"`.
  - `static func write(path: String, progress: ChapterProgress) -> bool`
  - `static func read(path: String, label: String) -> ChapterProgress`. `label` is the text used in the warning, such as `"slot 2"`.
  - `static func exists(path: String) -> bool`. True when the main file or its backup exists.
  - `static func remove(path: String) -> void`

- [ ] **Step 1: Write failing unit tests** in `tests/unit/test_save_file.gd`. Each test uses its own folder `user://test_save_file/`, emptied in `before_each`:
  - `test_write_then_read_round_trips`: mark a level cleared, `write`, `read`; the level is cleared.
  - `test_second_write_keeps_the_first_as_backup`:
    - write A cleared, then write A+B cleared;
    - `sibling(p,"backup")` loads as A only;
    - no `slot_1.tmp.cfg` is left.
  - `test_unreadable_main_loads_backup_and_sets_main_aside`:
    - write good, write again;
    - overwrite the main with `"this is [not a config"`;
    - `read` gives the backup's levels;
    - `sibling(p,"broken")` exists and the main file doesn't;
    - `assert_push_warning("slot 1 save could not be read; loaded its backup")`.
  - `test_save_after_fallback_keeps_the_good_backup` (Review Focus 3): continuing that state, `write` C cleared. The main file loads C and the backup still loads the good older version.
  - `test_nothing_readable_loads_empty_and_says_so`:
    - main is corrupt and there's no backup;
    - `read` gives empty progress;
    - the broken file exists;
    - `assert_push_error` containing `"could not be read"`.
  - `test_missing_file_is_empty_without_messages`: `read` on an absent path is empty, and `assert_push_error_count(0)` / `assert_push_warning_count(0)`.
  - `test_remove_keeps_a_deleted_copy`:
    - write, write;
    - `remove`;
    - `exists` is false;
    - `sibling(p,"deleted")` loads the latest progress.
- [ ] **Step 2: Run** `-gselect=test_save_file`. Expected: FAIL, `SaveFile` is not defined.
- [ ] **Step 3: Implement `SaveFile`** following the spec's "Saving", "Loading a slot" and "Deleting a slot" steps:
  - Write the tmp file, load it back to check it, rename main to backup, rename tmp to main.
  - Tell "missing" (`ERR_FILE_NOT_FOUND` / `file_exists` false) apart from "unreadable" (any other load error).
  - Use `DirAccess.make_dir_recursive_absolute` for the folder, and `DirAccess.rename_absolute` for renames. Remove the target first when it exists.
- [ ] **Step 4: Change `ProgressStore`:**
  - `_save` calls `SaveFile.write(save_path, progress)`, and still uses `push_error` when it returns false.
  - `_load` calls `SaveFile.read(save_path, save_path)`.
  - `clear()` resets `progress` and calls `SaveFile.remove(save_path)`.
  - Update the ABOUTME and `clear`'s doc comment to match.
- [ ] **Step 5: Update `tests/integration/test_progress_store.gd`** (it uses `use_file`, so the label is the path):
  - `test_unreadable_save_file_starts_empty` additionally asserts the push_error and that `SaveFile.sibling(PATH,"broken")` exists.
  - `test_clear_wipes_progress_and_the_file` becomes `test_clear_wipes_progress_and_keeps_a_deleted_copy`.
  - `before_each` / `after_all` remove the sibling files too.
- [ ] **Step 6: Run** `-gselect=test_save_file` and `-gselect=test_progress_store`. Expected: all pass, with pristine output.
- [ ] **Step 7: Run the full GUT suite** (`godot --headless -s addons/gut/gut_cmdln.gd`, foreground, timeout 600000). Expected: all pass, with pristine output.
- [ ] **Step 8: Commit and push:** `feat(progress): save through safe writes with a backup`

### Task 2: SaveSlots — slots, last played, migration, test root

**Files:**
- Create: `scripts/save_slots.gd` (`class_name SaveSlots`, `extends RefCounted`)
- Modify: `scripts/progress_store.gd`
- Test: `tests/unit/test_save_slots.gd` (new); `tests/integration/test_progress_store.gd`

**Interfaces:**
- Consumes: `SaveFile` (Task 1).
- Produces, on `SaveSlots`:
  - `const COUNT := 3`, `const PLAYER_ROOT := "user://saves/"`, `const SCRIPT_RUN_ROOT := "user://test_saves/"`, `const LEGACY_SAVE := "user://progress.cfg"`.
  - `func _init(root: String)` and `var root: String`.
  - `func slot_path(slot: int) -> String`, which is `root + "slot_%d.cfg"`.
  - `func is_used(slot: int) -> bool`.
  - `func load_slot(slot: int) -> ChapterProgress`, which reads with the label `"slot %d"`.
  - `func delete(slot: int) -> void`.
  - `func last_played() -> int`, which is 1 when `slots.cfg` is missing or out of range.
  - `func set_last_played(slot: int) -> void`.
  - `func migrate_from(old_path: String) -> bool`. It does what the spec's "Migration" says, and returns whether it migrated. The old file is renamed to `SaveFile.sibling(old_path, "migrated")`.
  - `func summary(slot: int, campaign: Campaign) -> String`.
  - `static func is_script_run() -> bool`. True when the main loop has a script, as in a `godot -s x.gd` run.
- Produces, on `ProgressStore`:
  - `var slots: SaveSlots`.
  - `func use_slot(slot: int) -> void`. Sets `save_path`, loads the slot, and sets it as last played.
  - `func active_slot() -> int`. 0 after `use_file`.
  - The `PLAYER_SAVE` const is removed. Its one test use moves to the new constants.

- [ ] **Step 1: Write failing unit tests** in `tests/unit/test_save_slots.gd`. Each uses `SaveSlots.new("user://test_save_slots/")` and `user://test_save_slots_legacy.cfg` as the old save, all cleared in `before_each`:
  - `test_three_slots_live_under_the_root`: `slot_path(2) == "user://test_save_slots/slot_2.cfg"`, and `COUNT == 3`.
  - `test_a_slot_is_used_once_saved_and_empty_after_delete`.
  - `test_last_played_defaults_to_slot_1_and_is_remembered`: also checks that a fresh `SaveSlots` on the same root reads it back.
  - `test_migration_copies_the_old_save_into_slot_1_and_keeps_it`:
    - Slot 1 loads the old levels and skills;
    - the old path is gone;
    - `user://test_save_slots_legacy.migrated.cfg` exists with the same text;
    - `last_played() == 1`.
  - `test_no_migration_when_a_slot_already_exists` (Review Focus 4): both files' text is unchanged, and the call returns false.
  - `test_no_migration_without_an_old_save`: returns false.
  - `test_summary_lines`, using `load("res://resources/campaign.tres")`:
    - an empty slot is `"Empty - New Game"`;
    - a slot with `main.tscn` cleared is `"Chapter 1   1/26 cleared"`;
    - a slot with all of chapters 1–3, 4-1..4-5, three skills and two secret hearts is `"Chapter 4   23/26 cleared   3 skills   2 hearts"`;
    - a slot with exactly 1 skill or 1 heart says `"1 skill"` / `"1 heart"`.
    - Fields are separated by 3 spaces.
    - The total is the sum of every chapter's `levels.size()`, not a fixed 26.
  - `test_this_run_counts_as_a_script_run`: `SaveSlots.is_script_run()` is true under GUT.
- [ ] **Step 2: Run** `-gselect=test_save_slots`. Expected: FAIL, `SaveSlots` is not defined.
- [ ] **Step 3: Implement `SaveSlots`.**
- [ ] **Step 4: Change `ProgressStore._init`:**
  - `slots = SaveSlots.new(SCRIPT_RUN_ROOT if SaveSlots.is_script_run() else PLAYER_ROOT)`.
  - Only when it's not a script run, call `slots.migrate_from(SaveSlots.LEGACY_SAVE)`.
  - Then `use_slot(slots.last_played())`.
  - So a directly launched level (F6) saves to the last slot played, or Slot 1.
  - Keep `use_file` for tests (it sets `active_slot()` to 0). Keep `of()`.
- [ ] **Step 5: Add integration tests** to `test_progress_store.gd`:
  - `test_tests_never_touch_the_players_save_file`: the autoload's `slots.root == SaveSlots.SCRIPT_RUN_ROOT`, and `Progress.save_path` doesn't begin with `"user://saves/"` and isn't `"user://progress.cfg"`.
  - `test_a_store_with_no_slot_played_saves_into_slot_1` (Review Focus 1):
    - a `ProgressStore.new()` whose `slots` is replaced by `SaveSlots.new("user://test_store_slots/")`, followed by `use_slot(slots.last_played())`;
    - `mark_cleared(A)` writes `user://test_store_slots/slot_1.cfg`.
  - `test_use_slot_switches_progress_and_remembers_it`:
    - Slot 2 cleared A and Slot 3 is empty;
    - after `use_slot(3)`, A isn't cleared;
    - `last_played() == 3` and `active_slot() == 3`.
- [ ] **Step 6: Run** `-gselect=test_save_slots` and `-gselect=test_progress_store`, then the full GUT suite in the foreground. Expected: all pass, with pristine output. **Afterwards, check that `~/Library/Application Support/Godot/app_userdata/Cube Hopper/progress.cfg` still has md5 `e5472ea245f0fe15d733c0bb5e49d2f2` and that no `saves/` folder appeared there.**
- [ ] **Step 7: Commit and push:** `feat(progress): keep three save slots, with test runs kept apart`

### Task 3: The slot screen

**Files:**
- Create: `scenes/title.tscn`, `scripts/title_screen.gd` (`class_name TitleScreen`, `extends Node2D`)
- Modify:
  - `project.godot`: `run/main_scene="res://scenes/title.tscn"`.
  - `scripts/chapter_map.gd`: `map` goes to the title.
  - The map's controls hint, if it has one: add `{map} Slots`.
- Test: `tests/integration/test_title_screen.gd` (new); `tests/integration/test_chapter_map.gd`

**Interfaces:**
- Consumes: `ProgressStore.slots`, `use_slot`, `SaveSlots.summary/is_used/delete/last_played/COUNT`; `ControlText`; `SceneSwap.replace`; `ChapterMap` (`campaign`, `chapter`).
- Produces, on `TitleScreen`:
  - `signal slot_started(map: ChapterMap)`.
  - `const DELETE_HOLD := 2.0`.
  - `var input_grace: float = 0.25`.
  - `var selected: int`, from 1 to 3.
  - `@export var campaign: Campaign`.
  - `@export_file("*.tscn") var map_scene := "res://scenes/chapter_map.tscn"`.
  - `func slot_lines() -> Array[String]`, each `"Slot N   " + summary`, with `"> "` marking the selected line.
  - `func delete_progress() -> float`, from 0 to 1, for how far the delete hold has got.
- Produces, on `ChapterMap`: `@export_file("*.tscn") var title_scene := "res://scenes/title.tscn"`.

- [ ] **Step 1: Write failing integration tests** in `test_title_screen.gd`. Point the autoload's slots at `SaveSlots.new("user://test_title_slots/")` in `before_each`, and restore the GUT test file in `after_each`. Drive input with real `InputEventAction` events through `Input.parse_input_event`, or the project's `RealInput` helper (`tests/` has `RealInput.send/release`). Advance the hold by calling `_process(delta)`:
  - `test_lists_three_slots_with_their_progress`.
  - `test_cursor_starts_on_the_last_slot_played`.
  - `test_up_and_down_move_one_slot_per_push`: the cursor stays within 1..3.
  - `test_input_is_ignored_during_the_grace`.
  - `test_picking_a_used_slot_opens_its_chapter_on_the_map`:
    - `slot_started` is emitted;
    - `map.chapter` is the slot's current chapter;
    - `Progress.active_slot()` is the picked slot.
  - `test_picking_an_empty_slot_starts_a_new_game_on_chapter_1`.
  - `test_short_hold_does_not_delete` (Review Focus 2): a 1.9s hold, then release. The slot is still used, and `delete_progress()` is back to 0.
  - `test_full_hold_deletes_the_slot`: after 2.0s, the slot is empty and `slot_N.deleted.cfg` exists.
  - `test_moving_the_cursor_cancels_the_hold` (Review Focus 2).
  - `test_reset_on_an_empty_slot_does_nothing`.
  - `test_hold_shows_the_warning_line`: while the hold runs, the slot's line reads `"Hold R to delete Slot N"` on keyboard. Use `Controls.fill("{reset}")` for the key name.
- [ ] **Step 2: Add tests to `test_chapter_map.gd`:**
  - `test_map_key_returns_to_the_slot_screen`: after the grace, `map` swaps in a `TitleScreen`.
  - `test_the_map_press_that_left_a_level_does_not_bounce_to_the_slot_screen` (Review Focus 5): a map opened with `map` still held, within its grace, stays the map.
- [ ] **Step 3: Run both test files.** Expected: FAIL, because there is no `TitleScreen` yet.
- [ ] **Step 4: Build `scenes/title.tscn`:**
  - A title label `"CUBE HOPPER"`, one label per slot, and a controls hint line using a `ControlText` child with the template `"{move_up}/{move_down} choose   {jump} play   Hold {reset} to delete"`.
  - Reuse the chapter map's backdrop and label styling. No new art.
- [ ] **Step 5: Implement `TitleScreen`.**
  - Step the cursor with the same once-per-push logic as `ChapterMap._is_new_push`.
  - Play with `ui_accept`, `jump` or a left click on a slot line.
  - To play a slot:
    1. `use_slot(n)`;
    2. instantiate `map_scene` with `campaign` and `chapter = progress.current_chapter(campaign)`;
    3. `SceneSwap.replace(self, map)`;
    4. emit `slot_started`.
- [ ] **Step 6: In `ChapterMap._unhandled_input`**, after the grace check, `map` pressed calls a deferred swap to `title_scene`. Update its ABOUTME line 2.
- [ ] **Step 7: Set `run/main_scene` to `res://scenes/title.tscn`.** Check that every test that loads the main scene from project settings still passes.
- [ ] **Step 8: Run** `-gselect=test_title_screen`, `-gselect=test_chapter_map`, `-gselect=test_pad_controls` and `-gselect=test_control_hints`, then the full GUT suite in the foreground. Expected: all pass, with pristine output. Check the real save's md5 again (as in Task 2, Step 6).
- [ ] **Step 9: Commit and push:** `feat(title): pick a save slot before the chapter map`

### Task 4: End-to-end runs and docs

**Files:**
- Create: `tests/e2e/save_slots.gd`, `tests/e2e/script_run_saves.gd`
- Modify:
  - `run_tests.sh`: add both e2e runs, in the same style as the others.
  - `README.md`: a "Save slots" section.
  - `docs/notes/godot-testing.md`: the script-run root, and "never `use_file` a `user://saves/` path".
- Create: `docs/decisions/2026-12-28-cube-hopper-save-slots.md`, in the workspace decision format: Context / Decision / Rationale / Alternatives Considered / Consequences / Related Code.

**Interfaces:**
- Consumes everything above, plus `tests/e2e/route_bot.gd` (RouteBot), as in `tests/e2e/play_level.gd`.

- [ ] **Step 1: Write `tests/e2e/save_slots.gd`.**
  1. It must not call `use_file`. The script-run root keeps it apart.
  2. Empty `user://test_saves/`.
  3. Seed Slot 1 by writing chapter 1's first two levels through `SaveSlots`, and record Slot 1's file bytes.
  4. Boot `scenes/title.tscn` as the current scene.
  5. Using real input events, move to Slot 2 (empty) and press jump.
  6. On the map, start 1-1 and let RouteBot play it to the goal.
  7. When the map returns, press `map` after the grace.
  8. Assert on the slot screen:
     - Slot 2's line says `"1/26 cleared"` (built from the campaign total);
     - Slot 1's file bytes are unchanged;
     - Slot 3 says `"Empty - New Game"`.
  9. Print `PASS save_slots` and quit 0. On failure, print the reason and quit 1. Follow the frame budget style of `play_level.gd`.
- [ ] **Step 2: Write `tests/e2e/script_run_saves.gd`.**
  1. Without any redirect, call `Progress.mark_cleared("res://scenes/main.tscn")`.
  2. Assert that `Progress.save_path` begins with `"user://test_saves/"`, and that the file exists there.
  3. Assert that `user://saves/` was not created by this run. Compare `DirAccess.dir_exists_absolute` before and after; don't delete or create it.
  4. Clean up only `user://test_saves/`.
  5. Print `PASS script_run_saves`.
- [ ] **Step 3: Run both e2e scripts** in the foreground. Expected: they print PASS and exit 0, with pristine output.
- [ ] **Step 4: Write the docs:**
  - **README:** three slots, the delete hold, where saves live (`saves/` under the Godot user folder), backups, `.deleted.cfg` restore by hand (rename it back to `slot_N.cfg`), and that test runs use `test_saves/`.
  - **Decision record:** cover each "Calls made" item from the spec, and the alternative of one file holding all slots.
- [ ] **Step 5: Run the full `./run_tests.sh`** in the foreground (it takes about 17 minutes or more; use timeout 600000 and re-run in parts if needed). Expected: exit 0, with pristine output. Check the real save's md5 one last time.
- [ ] **Step 6: Commit and push in two commits:**
  - `test(e2e): play a fresh slot and keep script runs off player saves`
  - `docs: explain save slots and where saves live`
