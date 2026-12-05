# Decision: Bosses teach a skill, starting with the Gate Warden's spear charge

Date: 2026-12-05

## Context

After fighting the Gate Warden, Nguyen Bui asked for a reward for beating a boss: Hopmaru learns the boss's move.
For the first boss, his spear charge replaces the dash slash (Z then C) once he is beaten. Nguyen Bui chose:

- a **piercing run**: through every foe in its path, each hit once for 3 damage with a strong knockback;
- the **same distance as the dash**;
- **ground only** (in the air Z then C stays the dash slash);
- a **skill card** after the defeat, with a short animation showing how the skill is used.

After playing it, Nguyen Bui asked that the dash slash not be available before the boss either: the Z then C combo
as a whole is the Warden's reward.

## Decision

- **Rules:**
  - `CombatState.try_spear_charge` / `is_spear_charging` hold the hit window and pose, sharing the katana cooldown.
  - `PlatformerMotion.restart_dash` gives a ground dash its full time again, so the charge runs a whole dash from
    the press.
- **Player:**
  - `learn_skill` / `knows_skill`. Once the spear charge is known, Z then C is the spear charge on the ground and
    the dash slash in the air. Before that there is no dash combo: C mid-dash is the plain slash or air spin.
  - The `SpearHitbox` strikes each target once and smashes anything with `smash_by_dash`.
  - Struck foes are tossed back behind him through `Enemy.shove`, which stops at ledges and walls like walking.
  - During the run he passes through enemy bodies and `take_hit` does nothing.
- **Save:** skills are their own key in `ChapterProgress`, apart from extra foes, so Reset chapter keeps them.
  `ProgressStore.learn_skill` writes at once.
- **Boss:**
  - `BossTuning` names the skill (`skill`, `skill_name`, `skill_how_to`).
  - On defeat, `BossArena` saves and teaches it.
  - When it is new, the HUD `SkillCard` shows after the slow motion for `skill_card_time` (3s) with controls off.
  - The card's `SkillDemo` loops Hopmaru running into a dummy with the spear, drawn from the real sprite sheets.
- **Level:** `Level._ready` teaches every saved skill.
- **Art:** `spear_charge_0/1` frames at the end of `art/hopmaru.pxl`, and `art/spear_thrust.pxl` in the
  Warden's spear colors (shaft, gold collar, red tassel).

## Rationale

- Saving at the defeat, not the goal, means a player who quits right after the fight keeps what they earned.
- Tossing foes **back behind** Hopmaru rather than ahead keeps one foe from being pushed along the whole run and
  struck again. A foe left behind also no longer blocks his path.
- Ignoring hits during the run makes the charge the commitment it looks like: he runs straight through.
- Drawing the demo from the real sprite sheets keeps it matching the game when the art changes, with no extra
  animation files.

## Alternatives Considered

- **Charge style:** Nguyen Bui chose the piercing run over a stopping lunge or a dash slash with more damage.
- **Distance:** the dash's 105px, over a longer run.
- **In the air too:** Nguyen Bui chose ground only, so the air dash slash keeps its use.
- **Unlock display:** a skill card with a demo, over a notice line or a pickup.
- **Shoving foes ahead of him:** a foe pushed along the run stays in the spear's reach, and could be shoved into
  a wall right in front of Hopmaru.

## Consequences

- Every later boss can teach a skill by setting its `BossTuning`. The Player needs that skill's code, and the
  card needs a demo for it (`SkillDemo` only shows the spear charge today).
- Before the Warden is beaten, Z then C is a plain slash on the ground and a spin in the air.
  `tests/e2e/controls.gd` covers that, and `tests/e2e/spear_charge.gd` covers the learned skill.
- The chapter 1 e2e run learns the skill at 1-6, so chapter 2's route runs with it known.

## Related Code

- `scripts/combat_state.gd`, `scripts/platformer_motion.gd`, `scripts/combat_tuning.gd`,
  `resources/combat_tuning.tres`
- `scripts/player.gd`, `scenes/player.tscn`, `scripts/enemy.gd`
- `scripts/chapter_progress.gd`, `scripts/progress_store.gd`, `scripts/level.gd`
- `scripts/boss_tuning.gd`, `resources/gate_warden_tuning.tres`, `scripts/boss_arena.gd`, `scenes/hud.tscn`,
  `scripts/skill_demo.gd`
- `art/hopmaru.pxl`, `art/spear_thrust.pxl`
- `tests/integration/test_spear_charge.gd`, `tests/integration/test_skill_demo.gd`,
  `tests/integration/test_boss_level.gd`, `tests/e2e/spear_charge.gd`, `tests/e2e/beat_boss.gd`
