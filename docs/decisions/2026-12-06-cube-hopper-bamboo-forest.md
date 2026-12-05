# Decision: Chapter 3, a misty bamboo forest with rope ninjas and bending bamboo

Date: 2026-12-06

## Context

Nguyen Bui asked for a forest theme for chapter 3 and settled the details in a design Q&A: a bamboo forest at misty
dawn; a new ninja who "descends from the sky" swinging on a rope, like Tsukikage's chain; bending bamboo stalks that
fling Hopmaru up; five levels, with the boss (3-5) designed together once the terrain has been played. Climbing vines
were liked but saved for a later chapter.

## Decision

- **Rope ninja** (`RopeNinja extends Enemy`, `RopeNinjaBrain`, `RopeNinjaTuning extends EnemyTuning`): placed at his
  rope's anchor. PERCHED high to one side, a WINDUP once Hopmaru is below within 220px, a SWING of 1.5 passes ending
  at the bottom, a dazed HANG, a CLIMB and a REST. Only the swing hurts, through a `Hazard` blade with `dash_dodges`;
  there is no contact damage, so the hang is the safe window to strike. He has no solid body. He moves himself only
  after a deferred call, so a level copying him in `_ready` (an extra foe) copies his anchor, not his perch.
- **Bending bamboo** (`BendingBamboo`, `BambooBend`): a one-way `AnimatableBody2D` top that sinks while stood on, then
  calls `Player.fling_up(height)`. `PlatformerMotion.launch()` keeps a launch from being cut short by letting go of
  jump, or replaced by a jump press, until it tops out.
- **Scenery:** `Chapter.backdrop` names the backdrop scene for a chapter's levels and its map; the map swaps its
  backdrop when the chapter changes. `Backdrop` tints every `Parallax2D` child, so `bamboo_backdrop.tscn` reuses it.
  New platform styles MOSS and BAMBOO.
- **Levels 3-1 to 3-4**, generated from specs like chapter 2's. `chapter_3.tres` has no boss level yet.
- **E2E:** `RouteBot` rides "springs" from the route and meets rope ninjas without route data: it waits 180px short
  of the anchor (inside the trigger range, outside the blade's reach at standing height) and slashes during the hang.

## Rationale

- Extending `Enemy` lets lost runs, extra foes, the level rules and the e2e "every enemy defeated" checks treat the
  rope ninja like any foe.
- A pure brain that owns his position keeps the swing testable frame by frame, like the bosses.
- A dodge by position (wait at the edge, punish the hang) suits a swing whose arc is fixed, and gives a clear reward.

## Alternatives Considered

- **A swing driven by physics (a real pendulum joint):** harder to make fair and to test; the arc and timing would
  drift.
- **Contact damage while he hangs:** would leave no safe window to hit him.
- **A sideways fling from the bamboo:** air control already carries Hopmaru across; a straight-up fling plus steering
  keeps the launch rule simple.
- **Separate backdrop logic per chapter in each scene:** a `Chapter.backdrop` field keeps levels and map in step.

## Consequences

- The bamboo's bend must come to rest before the fling: a top still sinking hands Hopmaru its downward speed as he
  leaves it (Godot adds platform velocity on leaving), which cut a 260px fling to 190px.
- Every rope ninja shares one tuning, so all perch to the right. A per-level side would need its own tuning resource.
- 3-4 shows "Chapter complete!" until the boss level is added as 3-5.

## Related Code

- `scripts/rope_ninja.gd`, `scripts/rope_ninja_brain.gd`, `scripts/rope_ninja_tuning.gd`, `resources/rope_ninja_tuning.tres`
- `scripts/bending_bamboo.gd`, `scripts/bamboo_bend.gd`, `scripts/platformer_motion.gd` (`launch`), `scripts/player.gd` (`fling_up`)
- `scripts/backdrop.gd`, `scenes/bamboo_backdrop.tscn`, `scripts/chapter.gd` (`backdrop`), `scripts/chapter_map.gd`
- `resources/chapter_3.tres`, `scenes/levels/level_3_*.tscn`, `tests/e2e/route_bot.gd`, `tests/e2e/routes.gd`
- `tests/unit/test_rope_ninja_brain.gd`, `tests/unit/test_bamboo_bend.gd`, `tests/integration/test_rope_ninja.gd`,
  `tests/integration/test_bending_bamboo.gd`, `tests/integration/test_chapter_levels.gd`
