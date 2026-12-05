# Decision: Chapter 2 with stacked tiers, wall jumps, four hazards and a multi-chapter map

Date: 2026-12-05

## Context

Nguyen Bui asked for more advanced levels: "multiple levels inside a run", high and low ground and more obstacles.
Nguyen Bui chose stacked tiers (roofs, street and cellar in one level, with routes that split and rejoin), a new
3-level chapter 2, and these obstacles: spikes, crumbling floors, swinging logs (a dash passes through), shoji walls
only a dash breaks, and "walls that we can bounce between to leverage to a higher floor".

## Decision

- **Wall slide and wall jump** live in `PlatformerMotion` (pure, unit tested). The player reports which side a
  *level* wall is on (`Player.wall_side()`, world layer only, so enemies are not walls). Pressing into a wall in the
  air slides at 140px/s. A jump there, or up to 0.1s after letting go, kicks away at 280px/s and up at 600px/s, with
  steering locked for 0.16s. It gives the air dash back. Climbing needs two walls about 112px apart.
- **Hazards**, each a small scene with its timing or motion in a pure class:
  - `Hazard` (Area2D) strikes the player's hurtbox while they overlap; the player's own invulnerability spaces
    out repeat hits.
  - `Spikes` knock the player back the way he came.
  - `SwingingLog` uses `Pendulum` and knocks along its swing. It sets `dash_dodges`, so a dashing player is
    unharmed.
  - `CrumblingFloor` uses `CrumbleTimer`: SOLID, then SHAKING, then FALLEN. It comes back only once its spot is
    clear.
  - `ShojiWall` has no `take_hit`, so katana and shuriken pass it by. A `DashHurtbox` child takes
    `smash_by_dash()` from the dash slash, and the player calls it on anything he dashes into.
- **Levels** are generated from compact specs, the same approach chapter 1 used:
  - Tiers are roofs (y 400-520), street (760) and cellar (1080).
  - Shafts have a taller wall on the far side (a hanging pillar, or a pillar on the street), so a climb can
    only come out one way.
  - The camera is limited to y 80..1240, and kill_y is 1300.
  - A dark `CellarShade` ColorRect sits behind everything below street height.
- **Campaign and map**:
  - `resources/campaign.tres` lists the chapters in order.
  - `ChapterProgress.is_chapter_unlocked` opens a chapter once the one before is cleared.
  - The map builds its stops from each chapter's `map_stops` and tints the backdrop with `map_tint`. Right
    from the last stop walks on into the next open chapter, and Left from the first stop walks back.
  - Levels tell the map `came_from`, so leaving a level shows its own chapter.
- **The e2e bot**:
  - It learned `climbs`: alternate wall jumps with a fresh jump press at each wall.
  - It learned `dashes`: an optional wait for a point in a log's swing.
  - The `when` values come from simulating the swing against a dash-then-run crossing and aiming at the
    middle of the widest safe window, which is 15-29 frames.
  - `off_route` names the enemies that guard the branch the bot doesn't take, and the e2e still requires
    every other enemy defeated.

## Rationale

- Wall jumps answer "bounce between walls to a higher floor" directly, and work anywhere two walls face each other,
  so tiers can be joined without moving platforms.
- Keeping the timing in pure classes (`CrumbleTimer`, `Pendulum`, motion rules) let each rule be unit tested frame
  by frame, as with dashing.
- A shoji wall with no `take_hit` keeps "only a dash breaks it" true without teaching every attack about it.
- Simulating the logs exposed a first layout of 2-2 whose two logs left a 4-frame window, too tight for a person.
  Shifting the second log's phase to 0.7 opened it to about half a second.

## Alternatives Considered

- **Stages chained in one run** (no map between them) and **both**: Nguyen Bui chose stacked tiers.
- **Lifts between tiers** instead of shafts: kept for chapter 1; wall jumps were what was asked for.
- **Making shoji a `Breakable` with a flag**: would need attacks to say what they are; a separate method is simpler.
- **Chapter 2 maps as separate scenes**: one map scene laid out from chapter data avoids duplicating the map UI.

## Consequences

- About one heart per samurai on the bot's route. Chapter 2 keeps three samurai on each route (5, 5, 7 enemies
  in total, with archers making up the rest), and the bot finishes every level with 2 hearts.
- The map test for "chapter complete" now opens the map from the chapter's last level, since a cleared chapter 1
  otherwise opens on chapter 2.
- A new chapter needs: level scenes, a `chapter_N.tres` with `map_stops`, an entry in `campaign.tres`, and routes.

## Related Code

- `scripts/platformer_motion.gd`, `scripts/player.gd` (`wall_side`, dash tearing), `scripts/player_animation.gd`
- `scripts/hazard.gd`, `scripts/spikes.gd`, `scripts/crumble_timer.gd`, `scripts/crumbling_floor.gd`,
  `scripts/pendulum.gd`, `scripts/swinging_log.gd`, `scripts/shoji_wall.gd`, `scripts/dash_hurtbox.gd`
- `scripts/campaign.gd`, `scripts/chapter.gd`, `scripts/chapter_progress.gd`, `scripts/chapter_map.gd`,
  `scripts/level.gd`, `resources/campaign.tres`, `resources/chapter_2.tres`, `scenes/levels/level_2_*.tscn`
- `tests/unit/test_platformer_motion.gd`, `tests/unit/test_crumble_timer.gd`, `tests/unit/test_pendulum.gd`,
  `tests/unit/test_campaign.gd`, `tests/integration/test_wall_jump.gd`, `tests/integration/test_hazards.gd`,
  `tests/integration/test_chapter_levels.gd`, `tests/integration/test_chapter_map.gd`,
  `tests/e2e/route_bot.gd`, `tests/e2e/routes.gd`, `tests/e2e/play_chapter.gd`
