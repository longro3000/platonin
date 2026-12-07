# Decision: Chapter 3 boss, Kagari the Canopy Hook (3-7), and the Hook reward

Date: 2026-12-07

## Context
Chapter 3's theme is swinging (rope ninjas, logs, and "moving from one wall to another by swinging"). Nguyen Bui
designed the boss in a Q&A. The key skills it tests are **jump slashes** and **well-timed dashes**, not just jumping
around to dodge. Beating it teaches a hook to swing and charge with.

## Decision
- **Arena (3-7):** a clearing packed with bamboo stalks, entered from 3-6's tunnel.
  - Tall mossy walls stand left and right, 1000px apart.
  - Two bamboo walkways sit at the canopy height (y 480), each reached by a bending bamboo just left of it.
  - Iron **hook rings** top the stalks.
- **Kagari:** 24 HP, with phases at 16 and 8 (thirds). Rage from lost runs works as for the other bosses.
- **Phase 1, swing and shuriken:**
  - He clings to a wall at walkway height and throws shuriken waves (3-star fan, then a faster 5-star fan).
  - He then swings from a central hook ring across to the other wall. The swing dips to the floor in the
    middle, so Hopmaru dashes through it (as with rope ninjas) or waits near a wall, under a walkway.
  - **Only shuriken hurt him**: thrown from a walkway at his height, 1 damage each.
- **Phase 2, hook charge:**
  - From a wall he throws his hook at Hopmaru. It always latches, holds him in place, and only a dash still
    works; a glowing rope and a "!" tell it.
  - He then charges straight down the rope. If Hopmaru is dashing when Kagari reaches him, Kagari flies past
    and crashes, stunned for about 1.5s, open to a dash slash or jump slash. Otherwise Hopmaru takes a heart and
    Kagari returns to a wall.
- **Phase 3, close combat:**
  - He fights on the ground: lunging slashes with a recovery after each.
  - A rising anti-air slash catches Hopmaru if he jumps at Kagari while Kagari is ready (not recovering).
- **Ground katana slashes clang off him (0 damage, a small push back) in every phase.** Only jump (air spin)
  slashes and dash slashes land, 2 damage each, plus shuriken in phase 1.
- **Reward: the Hook (I).**
  - It fires the way Hopmaru faces, or up when Up is held, and auto-targets the nearest hook ring or foe within
    about 220px in that direction.
  - On a ring, Hopmaru swings like a pendulum and lets go with Jump, keeping his momentum.
  - On a foe, he is pulled straight to it and strikes (a hook charge).
- **Hook rings** are a new level object. They appear in the 3-7 arena and in chapter 4 on; earlier levels stay
  as they are. Hooking foes works everywhere.

## Rationale
- Clanging ground slashes and a stun earned only by a well-timed dash force the two skills the fight is about.
- Shuriken-only damage in phase 1 makes reaching the walkways at his height the point of that phase.

## Alternatives Considered
- **Landing punishes in phase 1:** declined; shuriken only.
- **Dodge-only phase 2 (damage from shuriken):** declined in favour of a stun punish.
- **Half damage for ground slashes:** declined; they do none.
- **Hook rings in earlier levels:** declined for now.

## Consequences
- The boss becomes 3-7 (`chapter_3.tres` gains `boss_level`); 3-6 no longer ends the chapter.
- The Hook is a new movement state (swinging) and a new input (I), with its own skill card demo.

## Related Code
To come: `scripts/hook_ring.gd`, `scripts/kagari_brain.gd`, `scripts/kagari_tuning.gd`, `scripts/canopy_hook.gd`,
`scenes/levels/level_3_7.tscn`, the Hook in `scripts/platformer_motion.gd` and `scripts/player.gd`.
