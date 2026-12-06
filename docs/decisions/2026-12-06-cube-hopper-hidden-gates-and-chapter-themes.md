# Decision: Hidden gates, guarded gates, chapter themes and foe pace

Date: 2026-12-06

## Context
Chapters 2 and 3 felt easy, and every gate stood on the same floor at the far right of its level. Nguyen Bui asked
for more content, gates on varied platforms (some hidden in walls), and harder levels, with each chapter themed on
its boss: chapter 1 is the introduction, chapter 2 (Tsukikage) is about moving and many-tiered platforms, chapter 3
is about swinging foes and obstacles (and its boss, 3-5, will be about swinging from one wall to another).

## Decision
- **Hidden gates:** from chapter 2 on, 40-60% of a chapter's levels (boss levels aside) hide their gate behind a
  false wall. Which levels was picked at random when laying the chapter out: 2-1 and 2-2, 3-1 and 3-4. Future
  chapters join `GATE_RULE_CHAPTERS` in `tests/integration/test_hidden_gates.gd`.
- **Subtle hint:** a gate's false wall is `cracked`: a few faint hairline cracks, deterministic per wall size.
  Secret heart walls stay plain.
- **Draw order:** the Goal is added after its wall, at a lower z_index, so it shows over the chamber's dark inside
  but under the wall's face, appearing as the wall fades.
- **Every gate guarded** by at least two foes within 480px sideways and 260px up or down; back-to-back levels put
  their gates on floors at least 40px apart in height. Doubling back to a gate is allowed (2-1, 3-1).
- **Chapter themes as tests:** every chapter 2 level rides a moving platform; every chapter 3 level swings a log
  plus spikes or crumbling planks.
- **Foe pace:** `Chapter.foe_pace` (1.0, 0.85, 0.75) scales wind-ups and cooldowns (and a rope ninja's hang and
  rest) through `EnemyTuning.paced()`, applied by `Level` after any extra foes join.
- **RouteBot turns:** a `turns` route key flips the bot's heading on a floor past an x, so it can double back.

## Rationale
- Picking the hidden levels at design time keeps levels hand-checked and bot-verified. A runtime shuffle would
  move gates under the player's feet between runs.
- Pace rather than more health keeps sneak attacks one-hit kills, so the reward Nguyen Bui asked for still works.
- Rule tests make the themes and gate rules hold for future chapters as well as for these.

## Alternatives Considered
- **Gates hidden at random at runtime:** rejected. Unverifiable by the e2e bot, and it confuses returning players.
- **Tougher foe stats (more HP):** rejected. It breaks one-hit sneak attacks.
- **An obvious marker on hidden gates:** Nguyen Bui chose the subtle hint.

## Consequences
- Levels are longer (chapter 2 up to 5800px, chapter 3 up to 5800px), with 7-10 foes each.
- Log dash timings in `tests/e2e/routes.gd` come from simulating the swing. A moved log needs its "when" recomputed.
- The chapter 3 boss design should build on the swinging theme.

## Related Code
`scripts/false_wall.gd`, `scripts/enemy_tuning.gd`, `scripts/rope_ninja_tuning.gd`, `scripts/chapter.gd`,
`scripts/enemy.gd`, `scripts/rope_ninja.gd`, `scripts/level.gd`, `tools/levels/make_chapter2.py`,
`tools/levels/make_chapter3.py`, `tests/e2e/route_bot.gd`, `tests/e2e/routes.gd`,
`tests/integration/test_hidden_gates.gd`, `tests/integration/test_chapter_levels.gd`, `tests/unit/test_foe_pace.gd`.
