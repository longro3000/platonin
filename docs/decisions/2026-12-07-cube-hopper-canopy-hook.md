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
    His stars fade out 640px from his hand, so the far side of the clearing is out of their reach.
  - He then swings from a central hook ring across to the other wall. The swing dips to the floor in the
    middle, so Hopmaru dashes through it (as with rope ninjas) or waits near a wall, under a walkway.
  - **Only shuriken hurt him**: thrown from a walkway at his height, or from the floor as his swing comes down
    to Hopmaru's height, 1 damage each.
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
    260px in that direction (a 50-degree cone).
  - Up (W, the Up arrow) also jumps. The jump pressed on the frame the Hook catches doesn't let go of the ring.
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

## Revision after the first playtest (2026-12-07)
Nguyen Bui found the fight awkward: the arena was wider than the screen (1000px at zoom 1.5, which shows 853px),
the single big swing looked like a circus act, the 160px walkways were too narrow to throw from, and Hopmaru hung
frozen in the air when the hook caught him mid-jump. Agreed changes:
- **Arena:** 760px between the gates, so it fits on one screen; the camera's bottom is raised to just below the floor
  for the fight (`BossArena.fight_limit_bottom`). The walkways and arena bamboos are gone.
- **Ledges:** two 220px bamboo ledges one plain jump up (90px), left and right of the middle, each in shuriken range
  of its wall. Kagari clings at the height of Hopmaru standing on them.
- **Swing:** ring to ring. A leap off the wall, three short arcs (one under each of three rings), a leap onto the
  other wall. Each arc bottoms out at ledge height, so a player on a ledge dashes through or drops off; the floor is
  safe.
- **Hook charge:** the hook latches but never holds Hopmaru. He runs, jumps and falls freely; the charge homes in
  faster than he runs, so the timed dash is still the answer. `Player.held_by_hook` is gone.
- **Phase 3 addition:** standing on a ledge out of his reach draws a small wave from the floor, so the ledges can't
  be used to wait the fight out.
- Stars fade at 560px (was 640px) to suit the smaller arena.

## Revision: a guard you can see, and a swing you can catch (2026-12-07)
Nguyen Bui asked for the swing to be catchable with a timed jump slash, and for the hits that do nothing to look
like it: the player should see Kagari is guarded, and see the hit land and be blocked.
- **Swing opening:** mid-swing the opening hits (air spin, dash slash, dive strike) land on him. A hit that lands
  mid-swing makes him flinch (his hurt pose): the rest of that swing can't hurt Hopmaru, so a well-timed hop and
  spin never trades a heart for 2 damage. A full jump sails over the arc; a short hop meets it.
- **Guard shell (`GuardAura`):** a reusable node, a six-sided steel shell with a dark rim, shown while
  `KagariBrain.is_guarded()` (no katana strike can land) and fading out for his openings. Chosen over tinting his
  sprite so it reads the same on any foe and against both the misty backdrop and dark stone.
- **BLOCK (`HitEffects.blocked`):** every hit that does no damage during the fight (a clang, or a star in phases two
  and three) flashes the shell white and shows BLOCK, a deflecting arc toward the striker and sparks thrown back.
  Before the fight and after his defeat, hits stay a few grey sparks.
- Alternative considered: a shell that tracks only the ground slash (always up). Rejected: it would never drop, so
  it couldn't show the player when his openings come.

## Related Code
- Kagari: `scripts/kagari_brain.gd`, `scripts/kagari_tuning.gd`, `resources/kagari_tuning.tres`,
  `scripts/canopy_hook.gd`, `scenes/canopy_hook.tscn`, `scripts/strike_hurtbox.gd` (katana hit kinds from
  `Combat.melee_hit`), `scripts/boss_bar.gd` (several phase marks), `scripts/boss_arena.gd` (fight camera bottom).
- Arena: `scenes/levels/level_3_7.tscn`, `resources/chapter_3.tres`.
- The Hook: `scripts/hook_ring.gd`, `scenes/hook_ring.tscn`, `scripts/hook_aim.gd`, `scripts/hook_swing.gd`,
  `scripts/player.gd`, `scripts/skill_demo.gd`, the `hook` and `move_up` actions in `project.godot`.
- Tests: `tests/unit/test_kagari_brain.gd`, `tests/unit/test_hook_aim.gd`, `tests/unit/test_hook_swing.gd`,
  `tests/integration/test_canopy_hook.gd`, `tests/integration/test_hook.gd`, `tests/e2e/kagari_bot.gd`, `tests/e2e/hook.gd`.
- Guarded foes: `scripts/guard_aura.gd`, `scripts/block_flash.gd`, `HitEffects.blocked` in `scripts/hit_effects.gd`,
  `DamageNumber.setup_word`; tests `tests/integration/test_guard_aura.gd`, `tests/e2e/kagari_guard.gd`.
