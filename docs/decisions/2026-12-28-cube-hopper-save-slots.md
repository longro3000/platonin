# Decision: Save slots with safe writes and a separate root for test runs

Date: 2026-12-28

## Context
Two throwaway reviewer probes (`godot --headless -s`) called `Progress.clear()` without redirecting `Progress`, and
deleted Nguyen Bui's progress. Nguyen Bui wanted progress that can't be lost again, and a way for friends to start
their own runs while the existing run stays untouched. Nguyen Bui chose slots ("B"), plain Slot 1/2/3 labels, and
"use all your recommended picks", so the calls below stand. The design is in
`docs/superpowers/specs/2026-12-28-save-slots-design.md`.

## Decision
- Three save slots, one file each (`slot_N.cfg`) under `user://saves/`, with a slot screen (`scenes/title.tscn`) as the
  game's main scene.
- Every save is written to a temp file, read back, then swapped in, keeping the previous version as `slot_N.backup.cfg`.
- An unreadable save is set aside as `slot_N.broken.cfg` and the backup loads; it never counts as empty progress.
- Deleting a slot renames it to `slot_N.deleted.cfg`; only a superseded backup or a set-aside copy (the previous deleted or broken one) is ever removed.
- Test runs (a script main loop, or a GUT scene on the command line) use `user://test_saves/` instead.
- The old `user://progress.cfg` moves into Slot 1 once, as a copy, and is kept as `progress.migrated.cfg`.

Calls made by Claude, not asked of Nguyen Bui:
- 3 slots.
- A delete hold of 2.0s on `reset`.
- `map` on the chapter map goes back to the slot screen.
- The slot line shows the current chapter, levels cleared, skills and hearts.
- A direct launch (a level or the map without the slot screen) uses the last slot played, or Slot 1.
- Deleted and broken files are kept on disk, one each per slot (only the latest delete is kept).
- Script runs use the `user://test_saves/` root.

## Rationale
- Losing the save was the failure to prevent, so every path that could destroy one was made a rename or a verified
  write instead.
- Detecting script runs by their main loop covers every GUT, e2e and probe run without each script remembering to
  redirect; the redirect used to be a convention nothing enforced. GUT's editor panel starts without `-s`, so its
  scene path in the command line is checked too, and so is `--headless` (a player never runs the game without a window).
- Plain slot labels keep the work small; a hold on reset makes a stray press harmless.

## Alternatives Considered
- **One file holding all three slots.** Rejected: one bad write could damage all three players, and backups would be
  all-or-nothing. With one file per slot, a damaged save affects one player and is restored on its own.
- Named slots with an on-screen keyboard: more work than friends need.
- Detecting test runs by asking each script to call `use_file`: the old approach, and the one that failed.
- An in-game way to restore a deleted slot: left out; restoring by hand is documented in the README.

## Consequences
- A deleted slot's latest copy and any broken file stay on disk until someone removes them by hand.
- A test or probe that needs a specific file still uses `use_file`, but must never point it at `user://saves/`.
- Running the game plainly from a test or probe would migrate the real save into the slots; tests always use `-s` or
  GUT.
- Game scripts that run under `-s` must reach autoloads by path (`ProgressStore.of`), which the slot screen now does.

## Related Code
- `scripts/save_file.gd` (safe write, read with backup fallback, delete as rename)
- `scripts/save_slots.gd` (paths, last played, migration, summary, `is_script_run`)
- `scripts/progress_store.gd` (the `Progress` autoload)
- `scripts/title_screen.gd`, `scenes/title.tscn` (the slot screen)
- `tests/e2e/save_slots.gd`, `tests/e2e/script_run_saves.gd`
