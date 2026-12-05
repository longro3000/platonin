# Decision: Secret hearts, pits that cost a heart, and extra foes after a lost run

Date: 2026-12-05

## Context

Nguyen Bui asked for an upgrade and punishment system:

- secret places that raise health, "an extra heart per chapter";
- losing a run spawns one extra enemy, "until the amount of enemy reach 2 times of the original amount", reset
  when the player resets the chapter;
- falling into a pit costs a heart.

Nguyen Bui chose:

- "reset the chapter" is a button on the chapter map that clears the extra foes only;
- a lost run restarts the level fresh;
- a fall brings Hopmaru back on the last safe ground.

## Decision

- **Save data** (`ChapterProgress`, saved by `ProgressStore` on every change):
  - found secret hearts, keyed by level scene path;
  - extra foes per level, capped by the level's own foe count;
  - older saves without these keys load as empty.
- **Pits:**
  - `Player.fall_into_pit` uses `Health.lose`, which ignores invulnerability, so a fall always costs a heart.
  - `SafeGround` (pure, unit tested) remembers the last spot on a still `Platform` while not invulnerable,
    away from `danger_zone()` rects (spikes, a log's whole swing), pulled 20px in from the floor's ends.
  - The level checks the pit before observing safe ground, and safe ground ignores spots below the floor's top,
    so the frame of a fall is never remembered.
- **Lost runs:**
  - The level saves one more extra foe, then swaps in a fresh copy (`after_lost_run` shows a notice).
  - On `_ready` the level duplicates its first N foes 56px to the right (`EXTRA_FOE_OFFSET`).
  - Level rules require every foe to stand at least 100px from its floor's ends, and a level-wide test opens
    every level at double foes and checks each copy stands on its original's floor and not inside a wall.
- **Secret hearts:**
  - A `SecretHeart` sits in a chamber cut into a wall, behind a `FalseWall`. A false wall draws like a platform
    (shared `Platform.draw_tiles`), has no collision, sits at z 2 in front of Hopmaru, and fades while he is
    inside. Its dark `Inside` is at z 0 and comes before the player in the tree, so it draws over the backdrop
    and behind him.
  - Cutting a chamber splits a wall into pieces. `Platform.tile_offset` keeps their bricks lined up, so no seam
    gives the secret away.
  - Found hearts raise max hearts at every level start (`Player.raise_max_hearts`).
  - Chapter 1's heart is at street level in 1-4's rampart, on the way. Chapter 2's is in 2-1's house, by
    walking back from the street.
- **Map:**
  - The progress line says whether the chapter's secret heart is found.
  - The selected level shows "+N extra foes".
  - R or the **Reset chapter (R)** button (shown only while there are extra foes) clears that chapter's foes.

## Rationale

- Copies of the level's own foes keep every extra foe fair: same kind, same floor, a known spacing, and no
  hand-placed spawn points to maintain in eight levels.
- Coming back to safe ground rather than the start keeps the long chapter 2 levels from punishing a fall twice
  (a heart and the whole route).
- Keeping the rules in pure classes (`SafeGround`, `ChapterProgress`, `Health`) let the edge cases (caps,
  invulnerable falls, stale floors) be unit tested.

## Alternatives Considered

- **Map button that also un-clears the chapter**, or **R clears the penalty**: Nguyen Bui chose the button that
  only clears extra foes. R stays a plain restart, so it can't dodge a lost run.
- **Respawn at the start after a lost run, keeping beaten foes**: Nguyen Bui chose a fresh level.
- **Fall back to the level start**: harsh in long levels; Nguyen Bui chose last safe ground.
- **Hand-placed spawn markers for extra foes**: more control, but eight levels of markers to keep in sync.
- **Platforms tiled in world space** (so splits line up for free): would change how every existing platform looks.

## Consequences

- Reset chapter is free, so a player can always clear extra foes from the map. Giving it a cost would be a
  separate decision.
- A lost run no longer emits `respawned`. E2E runs fail on `restarted` (a lost run) as well as `respawned`
  (a fall).
- Integration tests that lose a run write extra foes to the shared test save, so they clear `Progress` in
  `after_each`.
- A future chapter needs one `SecretHeart` behind one `FalseWall`; `test_secret_hearts.gd` checks every chapter.

## Related Code

- `scripts/chapter_progress.gd`, `scripts/progress_store.gd`, `scripts/health.gd`, `scripts/safe_ground.gd`
- `scripts/level.gd`, `scripts/player.gd`, `scripts/platform.gd`, `scripts/hazard.gd`, `scripts/spikes.gd`,
  `scripts/swinging_log.gd`
- `scripts/false_wall.gd`, `scenes/false_wall.tscn`, `scripts/secret_heart.gd`, `scenes/secret_heart.tscn`,
  `art/pickups.pxl`
- `scripts/chapter_map.gd`, `scenes/chapter_map.tscn`, `scenes/hud.tscn`
- `scenes/levels/level_1_4.tscn`, `scenes/levels/level_2_1.tscn`
- `tests/unit/test_chapter_progress.gd`, `tests/unit/test_health.gd`, `tests/unit/test_safe_ground.gd`,
  `tests/integration/test_lost_runs.gd`, `tests/integration/test_secret_hearts.gd`,
  `tests/integration/test_chapter_map.gd`, `tests/integration/test_chapter_levels.gd`,
  `tests/e2e/lose_a_run.gd`, `tests/e2e/find_secret.gd`
