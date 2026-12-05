# Decision: Boss levels, starting with the Gate Warden at the end of chapter 1

Date: 2026-12-05

## Context

Nguyen Bui asked for "a boss fight system at the end of each chapter, 1 extra level each chapter with boss", and
wanted to define the first boss's mechanics together. Nguyen Bui chose:

- the **Gate Warden**, with **2 phases**;
- lost runs make the **boss tougher**;
- a big health bar, an intro moment, a defeat moment and a locked arena.

Nguyen Bui's notes: the boss room should share the chapter's theme, environment challenges may come later, and the
first boss is an introduction boss. Nguyen Bui approved the full spec (moves, numbers, phase two, rage, intro, bar,
defeat, a sixth chapter 1 level) before the build.

## Decision

- **Pure rules in `WardenBrain`** (RefCounted, unit tested frame by frame):
  - approach, then a telegraphed charge, slam or sweep;
  - a stun after a wall crash, front armor, the half-health roar into phase two, defeat, and rage from lost runs.
  - Far moves alternate charge then slam; the sweep is only used when Hopmaru is close.
  - He keeps facing Hopmaru through a wind-up, so the answer to a move is its shape (jump the low charge, sweep and
    waves; run from a slam), not getting behind him.
- **`GateWarden` node** (a `Boss`; `scripts/gate_warden.gd`, `scenes/gate_warden.tscn`):
  - real physics, and hitboxes switched on per move: contact, charge, sweep and landing;
  - the shockwave is its own `Hazard` scene;
  - he ignores collision with Hopmaru (they share the world layer), so touching him only hurts;
  - the charge and his body set `dash_dodges`.
- **`BossArena`** (`scripts/boss_arena.gd`) is reusable for every chapter's boss:
  - the gates are Platforms that sink into the floor to open;
  - walking past `trigger_x` shuts the entry gate and locks the camera between the gates' outer edges, so the
    1280px arena fills the screen at zoom 1.0;
  - the intro holds Hopmaru with `Player.controls_enabled` while an IntroCamera pans to the boss under his name
    card; replays skip it (`Level.is_replay`);
  - defeat: `Engine.time_scale` 0.3 for 0.8 real seconds, a HUD flash, the boss fading, and the exit gate opening.
  - `_exit_tree` puts time back to normal if the level is left mid slow motion.
- **Level and save:**
  - `Level` finds a `BossArena` child and passes the boss its rage (the saved extra-foe count for that level, capped
    at `max_rage`). Lost runs there count toward the boss's cap, not the foe cap.
  - `Chapter` gains `boss_level` and `boss` (its tuning), so the map can mark the stop and show his strength
    without opening the level.
- **Tests:** level layout rules about rising foe counts and moving platforms skip the boss level.
- **E2E:** `WardenBot` (`tests/e2e/warden_bot.gd`) drives the fight through RouteBot; it wins at rage 0, 3 and 10 without losing a heart.

## Rationale

- Keeping the fight rules pure let the edge cases (a roar during a leap, rage caps, bounce timing) be unit tested,
  like `EnemyBrain`.
- A walled, one-screen arena makes every telegraph visible. Before the camera lock, the first screenshots showed
  him winding up off-screen.
- Reusing the extra-foe save slot for rage means Reset chapter already calms the boss and old saves need no
  migration.
- Low attacks (charge, sweep, waves) all answered by a jump make a clear first boss that teaches one skill.

## Alternatives Considered

- **Kite Ronin, Shadow Hopmaru or Lantern Oni** as the first boss, **1 or 3 phases**, and **extra adds** or **no
  penalty** for lost runs: Nguyen Bui chose the Warden, 2 phases, and a boss that grows tougher.
- **Locking his facing at wind-up start** (so a dash behind dodges a sweep): makes the sweep a guessing game; the
  low sweep is jumpable instead.
- **A separate save key for boss rage**: one more thing to reset; the extra-foe count already means "lost runs
  here".
- **A camera that follows Hopmaru in the arena**: hides the boss's wind-ups.

## Consequences

- Chapter 1 has 6 levels; chapter 2 opens only once 1-6 is cleared, so older saves see chapter 2 locked again.
- The e2e bot found a bug: a bounced phase-two charge timed out (`max_charge_time`) before its second crash. A
  bounce now gives the charge its full time again.
- A new boss needs a `BossTuning`, a boss scene with `Boss`, a level with a `BossArena` (gates, boss, IntroCamera,
  `trigger_x`), and the chapter's `boss_level` and `boss`. Chapter 2's boss (2-4) is still to be designed with
  Nguyen Bui.
- `HitEffects.flash` and the dash shadows no longer tween through lambdas, which logged errors when their caller
  was freed mid-fade.

## Related Code

- `scripts/warden_brain.gd`, `scripts/boss_tuning.gd`, `resources/gate_warden_tuning.tres`, `scripts/gate_warden.gd`,
  `scenes/gate_warden.tscn`, `scripts/shockwave.gd`, `scenes/shockwave.tscn`, `art/gate_warden.pxl`,
  `art/shockwave.pxl`
- `scripts/boss_arena.gd`, `scripts/boss_bar.gd`, `scenes/hud.tscn`, `scripts/level.gd`, `scripts/player.gd`,
  `scenes/levels/level_1_6.tscn`, `scripts/chapter.gd`, `resources/chapter_1.tres`, `scripts/map_stop.gd`,
  `scripts/chapter_map.gd`
- `tests/unit/test_warden_brain.gd`, `tests/unit/test_boss_tuning.gd`, `tests/integration/test_gate_warden.gd`,
  `tests/integration/test_boss_level.gd`, `tests/integration/test_chapter_map.gd`,
  `tests/integration/test_chapter_levels.gd`, `tests/e2e/warden_bot.gd`, `tests/e2e/beat_boss.gd`
