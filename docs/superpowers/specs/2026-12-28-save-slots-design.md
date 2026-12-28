# Save Slots Design

Date: 2026-12-28. Status: approved. Nguyen Bui (2026-12-28) chose save slots for friends' runs ("B"), plain Slot 1/2/3 labels, and then said "let's use all your recommended picks for this feature", so the calls below stand.

## Why

On Dec 27–28, two throwaway reviewer probes deleted Nguyen Bui's progress. They were run with `godot --headless -s`, and they called `Progress.clear()` without first pointing `Progress` at a test file.

Nguyen Bui wants two things:
- Progress that can't be lost again.
- Save slots, so friends can play on the same computer. Each friend starts a fresh run, and Nguyen Bui's own run stays as it is.

## What exists today

`ProgressStore` (`scripts/progress_store.gd`) is the `Progress` autoload. It works like this:
- It loads `user://progress.cfg` in `_init`.
- It saves after every `mark_cleared`, `mark_secret_found` and `learn_skill`.
- `ChapterProgress` (`scripts/chapter_progress.gd`) holds what gets saved, through `write_to` and `read_from` on a `ConfigFile`. Saved data is cleared levels, secret hearts and skills. Extra foes are kept in memory only.
- Tests redirect with `use_file(path, fresh)`. GUT does it through `tests/gut_pre_run.gd`, and each e2e script calls `use_file("user://e2e_progress.cfg", true)`. Nothing enforces this: a script that forgets it uses the real save.
- An unreadable file loads as empty progress, and the next save then overwrites it.
- `ConfigFile.save` writes the file in place.
- The game starts on `scenes/chapter_map.tscn` (`run/main_scene`). There is no title screen.

## Goals

1. **Three save slots**, labelled "Slot 1", "Slot 2" and "Slot 3". There is no name entry.
2. **A slot screen** that becomes the game's start scene, before the chapter map.
   - Picking a used slot continues it.
   - Picking an empty slot starts a new game in it.
3. **Saves can't be lost:**
   - Every write is safe.
   - Every slot has a backup.
   - An unreadable save never counts as empty progress.
   - Deleting a slot keeps a recoverable copy.
4. **Test runs can never touch player saves.** This holds even when a script forgets to redirect.
5. **Nguyen Bui's current save moves into Slot 1** the first time the game runs with slots.

## Non-goals

- Named slots or an on-screen keyboard.
- Saving a position inside a level, or checkpoints.
- Cloud saves or Steam Cloud.
- An in-game way to restore a deleted slot. It is recoverable by hand only.
- More than 3 slots.

## Anti-goals

These would make the work a failure even if it technically runs:
- Any path where one stray press, a crash mid-write, or a test script loses a player's progress.
- A friend's game writing into Nguyen Bui's slot.
- The migration losing or changing Nguyen Bui's rebuilt save. It holds 23 cleared levels and the skills `dive_strike`, `spear_charge` and `hook`.

## Approaches

1. **One file per slot.** Chosen by Claude; Nguyen Bui said "continue with your pick".
   - Files are `user://saves/slot_1.cfg`, `slot_2.cfg` and `slot_3.cfg`, each with its own backup.
   - `user://saves/slots.cfg` remembers the last slot played.
   - A damaged file affects one player only, and its backup can be restored on its own.
2. **One file holding all three slots.** Rejected: one bad write could damage all three players, and backups become all-or-nothing.

## Design

### Files on disk (under `user://saves/`)

| File | Meaning |
|---|---|
| `slot_N.cfg` | The slot's progress, in today's `[progress]` format (`ChapterProgress.write_to`). |
| `slot_N.backup.cfg` | The slot's previous good version. |
| `slot_N.deleted.cfg` | The slot's progress at the moment it was deleted. Only the latest delete is kept. |
| `slot_N.broken.cfg` | A main file that couldn't be read, set aside rather than overwritten. |
| `slots.cfg` | `[slots] last=N`. |

- A slot is **used** when `slot_N.cfg` or `slot_N.backup.cfg` exists.
- A slot is **empty** otherwise.

### Saving

Each save goes through these steps:
1. Write `slot_N.tmp.cfg`.
2. Load the tmp file back to check that it reads. If it doesn't, `push_error`, delete the tmp file, and leave the existing files untouched.
3. Rename the current `slot_N.cfg`, if any, to `slot_N.backup.cfg`. This replaces the old backup.
4. Rename the tmp file to `slot_N.cfg`.

A crash at any step leaves a readable main file or a readable backup.

### Loading a slot

1. Try `slot_N.cfg`.
2. If it exists but can't be read:
   - rename it to `slot_N.broken.cfg`;
   - load `slot_N.backup.cfg`;
   - call `push_warning("slot N save could not be read; loaded its backup")`.
3. If neither file can be read, the slot loads as empty progress, and `push_error` says so. The broken file stays set aside.

A missing file just means an empty slot, with no message.

### Deleting a slot

- Rename `slot_N.cfg` to `slot_N.deleted.cfg`, replacing any older one.
- Remove `slot_N.backup.cfg`, so the slot reads as empty.
- `ProgressStore.clear()` stops deleting files. A file only goes away through this rename.

### Migration

This runs once, at startup, when `user://saves/` has no slot files and `user://progress.cfg` exists:
1. Copy `progress.cfg` to `saves/slot_1.cfg`.
2. Rename the original to `progress.migrated.cfg`. Never delete it.
3. Set `last=1`.

The leftover `progress.before-rebuild-2026-12-28.cfg` is left alone.

### Test runs can't reach player saves

- When the game is launched with a script main loop (`godot -s <script>`, which covers GUT and every e2e test and probe), `ProgressStore` uses the root `user://test_saves/` instead of `user://saves/`.
- It decides this in `_init`, before it loads anything.
- `use_file(path, fresh)` keeps working for tests.
- The builder chooses how to detect a script main loop (for example `Engine.get_main_loop().get_script() != null`, or the command-line args). A test must prove it: a headless `-s` run's `Progress` never resolves a path under `user://saves/` or to `user://progress.cfg`.
- In a script run, migration never runs and never touches `user://progress.cfg`.

### Which slot is active

- The slot screen sets it when a slot is picked, and saves `last=N`.
- When a level or the map is launched directly, with no slot screen first (editor F6, `godot --path . scenes/levels/x.tscn`), `Progress` uses the last slot played.
- If no slot has ever been played, it uses Slot 1.

### The slot screen (`scenes/title.tscn`, the new `run/main_scene`)

```
            CUBE HOPPER
   > Slot 1   Chapter 4   20/26 cleared   3 skills   2 hearts
     Slot 2   Chapter 1    2/6 cleared
     Slot 3   Empty - New Game

   Up/Down choose   Space play   Hold R to delete
```

**Each used slot's line shows:**
- the current chapter (`ChapterProgress.current_chapter`);
- levels cleared over levels in the campaign;
- the number of skills, only when there is at least 1;
- the number of secret hearts, only when there is at least 1.

**Controls** use the `ControlText` tokens, so the line follows the last device used:
- **Moving:** `move_up` / `move_down` move the cursor, stepping once per push like the map's `_is_new_push`.
- **Playing:**
  - `ui_accept`, `jump` or a click plays the slot.
  - A used slot opens the chapter map on its current chapter.
  - An empty slot starts a new game in it and opens the chapter map on chapter 1.
- **Deleting:**
  - Holding `reset` (R / View) for 2.0 seconds on a used slot deletes it.
  - While it's held, the slot line shows "Hold {reset} to delete Slot N" with a fill that grows over the 2 seconds.
  - Letting go early cancels.
  - On an empty slot, `reset` does nothing.
- **Opening the screen:**
  - The cursor starts on the last slot played.
  - Input is ignored for the same 0.25s grace the map uses.

**Getting back:** pressing `map` (M / Esc / Start) on the chapter map returns to the slot screen.

**Look:** use the existing backdrop and label styling, matching the chapter map. No new art is needed.

### Code shape (left to the builder, within these lines)

- Keep `ProgressStore` as the one `Progress` autoload. Game scripts keep calling the same methods.
- Put slot file handling in a focused class: paths, safe write, backup fallback, delete, migration.
- Keep the slot screen in its own script and scene.

## Tests (TDD; all three kinds required)

- **Unit:**
  - safe write;
  - backup fallback on a corrupt main file, including the warning;
  - both files unreadable, including the error;
  - delete makes a recoverable copy;
  - migration copies and renames, and never deletes;
  - the slot summary line text;
  - the script-run root.
- **Integration:**
  - the slot screen: cursor movement and the starting cursor;
  - picking used and empty slots;
  - a hold under 2s doesn't delete, and a full hold does;
  - `map` on the chapter map returns to the slot screen;
  - a directly launched level saves to the last slot played.
- **e2e (headless):**
  - boot `title.tscn`, start a new game in Slot 2, clear 1-1 through the real route bot, go back to the slot screen;
  - check that Slot 2 shows 1 cleared and Slot 1's file is byte-identical to before;
  - a second e2e proves a `-s` run with no `use_file` call saves under `user://test_saves/`.
- Existing tests must keep passing with pristine output.
- `test_progress_store.gd`'s check against `PLAYER_SAVE` gets updated to the new paths.

## Docs and tracking

- A README section on slots and where saves live.
- A decision record: `docs/decisions/2026-12-28-cube-hopper-save-slots.md`.
- Update `docs/notes/godot-testing.md` with the script-run save root.
- A Linear issue in project hopmaru, team NGU.

## Calls made (Claude's, not Nguyen Bui's)

- 3 slots.
- A delete hold of 2.0s on `reset`.
- `map` on the chapter map goes back to the slot screen.
- The slot line shows the current chapter, levels cleared, skills and hearts.
- A direct launch uses the last slot played, or Slot 1.
- Deleted and broken files are kept on disk, one each per slot.
- Script runs use the `user://test_saves/` root.
