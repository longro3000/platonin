# Decision: Lost-run difficulty lasts only while retrying a level

Date: 2026-12-06

## Context
Lost runs add an extra foe to a level, or make a boss tougher. These were saved to disk and stayed until the
player pressed Reset chapter on the map. Nguyen Bui wanted difficulty to rise only within a single rerun of a level.
Clearing the level resets it, failing and starting again keeps it, and going back to the main menu resets it.

## Decision
- Extra foes (and a boss's rage, which counts the same lost runs) live in memory only and are never saved.
- Clearing a level erases its count (`ChapterProgress.mark_cleared`), so a rerun of a cleared level starts at its
  own difficulty.
- The game has no main menu: it boots to the chapter map. Nguyen Bui chose to treat the map as the main menu, so
  opening it calls `forget_extra_foes()` on every level. Quitting the game resets too, since nothing is saved.
- The Reset chapter button, R on the map, the map's "+N extra foes" and "Gate Warden +30%" labels, and
  `Chapter.boss` (only used for that label) are removed. The map can never show a nonzero count now.

## Rationale
- Keeping the count in the Progress autoload's memory lets it survive the fresh Level instances that lost runs and
  R create. Leaving it out of the save file makes quitting reset it without extra code.

## Alternatives Considered
- **Add a title screen as the main menu:** more UI, and difficulty would then survive trips to the map.
- **Reset only on quitting the game:** the map would still need a reset control.

## Consequences
- Older save files may still hold an `extra_foes` key. It is ignored on load and dropped on the next save.
- The HUD's "Extra foes: N / M" and the lost-run notice are now the only place difficulty shows.

## Related Code
`scripts/chapter_progress.gd`, `scripts/progress_store.gd`, `scripts/chapter_map.gd`, `scenes/chapter_map.tscn`,
`scripts/chapter.gd`, `resources/chapter_1.tres`, `resources/chapter_2.tres`, `tests/unit/test_chapter_progress.gd`,
`tests/integration/test_progress_store.gd`, `tests/integration/test_lost_runs.gd`,
`tests/integration/test_chapter_map.gd`, `tests/e2e/lose_a_run.gd`.
