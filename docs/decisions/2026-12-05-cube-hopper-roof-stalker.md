# Decision: Tsukikage the Roof Stalker, chapter 2's boss, and the Dive Strike he teaches

Date: 2026-12-05

## Context

Chapter 2 is about stacked tiers and moving platforms, and its boss should test both. Nguyen Bui asked for a boss
that attacks from moving platforms and from above, so that dashing dodges his attacks and jumping onto the platforms
lets Hopmaru hit back. The design was settled together: the Roof Stalker; dive strike, tile rain, chain sweep and
shuriken fan; "ride up and strike"; the Dive Strike as the reward. Every boss teaches a skill.

## Decision

- **A shared `Boss` base** (`scripts/boss.gd`: health, `health_changed` / `phase_changed` / `defeated`, `prepare`,
  `start_fight`, `facing`, `PHASE_TWO_AT`). `GateWarden` and `RoofStalker` extend it, each with a pure brain and a
  `BossTuning` subclass (`WardenTuning`, `StalkerTuning`). `BossArena`, the boss bar and the level work with any
  `Boss`. `BossTuning.called` says how a sentence names the boss ("the Gate Warden", "Tsukikage").
- **`StalkerBrain`** (pure, unit tested) runs the whole fight from the roofs' top-centers, Hopmaru's feet and the
  roof he stands on. It decides where Tsukikage is each frame (perched, hopping, diving, stuck on the street,
  leaping back) and returns events: `dive_mark`, `dive`, `land`, `tile_marks`, `fan`, `chain`, `roof_slash`, `hop`,
  `roar`. Moves go in turn: dive, tiles, fan, chain. A roof slash interrupts the perch when Hopmaru lands on his roof.
- **`RoofStalker`** (the scene) only follows the brain: it places him, switches hitboxes (contact, burst, chain,
  roof slash), shows the dive mark and spawns `TileDrop` and `ThrownStar` hazards. It is kinematic and placed from
  `brain.position()`. His roofs are ordinary moving `Platform`s in the level, found through `roof_paths`. Phase
  two raises their `speed_scale`.
- **2-5 Moon Over the Roofs** is a one-screen arena: the street, two fixed eaves 90px up, and three moving roofs
  (two at 180px, the middle one at 260px).
- **The Dive Strike:** a `move_down` action (Down, S). Down + C in the air plunges at 700px/s. Each target the blade
  below his feet meets is struck once for 3. On landing, a 48px circle shape query around his feet bursts
  everything not already struck for 2. `CombatState.try_dive_strike` / `end_dive_strike` hold the plunge until the
  landing (no timer), and Player overrides velocity while it lasts. Before the skill is learned, the input stays the
  air spin.
- **SkillDemo** plays the boss's skill (`play(skill)`): the spear charge, or a leap and a plunge onto the dummy.
- **E2E:** RouteBot picks the bot for the level's boss on its first step (`WardenBot` or `StalkerBot`).
  `beat_boss.gd -- <n>` fights chapter n's boss. `StalkerBot` dodges by position: it treats the dive mark, each
  tile and each star's last stretch above the street as danger zones and walks to the nearest safe spot. It goes
  back toward the middle only when nothing is falling. It punishes him while he is stuck after a dive, and jumps the
  chain. It wins at rage 3 without losing a heart.

## Rationale

- The brain owns the fight timeline and positions, and the scene is thin. That matches the Warden and keeps every
  rule testable frame by frame without physics.
- Real `Platform`s for the roofs mean Hopmaru stands on, rides and is carried by them like any other moving
  platform, and the level tests and art apply as usual.
- An instant shape query for the burst avoids a hitbox that needs a frame to start monitoring, so the burst lands
  the frame he touches down.

## Alternatives Considered

- **Roofs owned and moved by the boss scene:** would duplicate platform riding and drawing. Rejected.
- **A dive strike with a fixed duration:** a plunge from a high roof would stop mid-air. Ending on landing is
  simpler to reason about.
- **A bot that dashes through stars:** the dash moved it into the next star's path. Positional dodging proved
  reliable.

## Consequences

- A third boss needs a `Boss` subclass, its brain and `BossTuning` subclass, an arena level, a bot in
  `tests/e2e/`, and a branch in `RouteBot._boss_bot_for`.
- Hopmaru's sheet now has 23 frames; the dive strike is columns 21-22.

## Related Code

- `scripts/boss.gd`, `scripts/boss_tuning.gd`, `scripts/stalker_brain.gd`, `scripts/stalker_tuning.gd`,
  `scripts/roof_stalker.gd`, `scripts/tile_drop.gd`, `scripts/thrown_star.gd`, `resources/roof_stalker_tuning.tres`
- `scenes/roof_stalker.tscn`, `scenes/tile_drop.tscn`, `scenes/thrown_star.tscn`, `scenes/levels/level_2_5.tscn`
- `scripts/player.gd` (dive strike), `scripts/combat_state.gd`, `scripts/combat_tuning.gd`, `scripts/skill_demo.gd`
- `tests/unit/test_stalker_brain.gd`, `tests/integration/test_roof_stalker.gd`,
  `tests/integration/test_stalker_hazards.gd`, `tests/integration/test_stalker_level.gd`,
  `tests/integration/test_dive_strike.gd`, `tests/e2e/stalker_bot.gd`, `tests/e2e/beat_boss.gd`,
  `tests/e2e/dive_strike.gd`
