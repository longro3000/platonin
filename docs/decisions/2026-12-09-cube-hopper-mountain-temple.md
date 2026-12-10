# Decision: Chapter 4, the mountain temple (first three levels), the hook tree and the temple monk

Date: 2026-12-09

## Context
Chapter 3 ends by teaching the Hook (Kagari, 3-7). Chapter 4 is the chapter that uses it. The spec
(`docs/superpowers/specs/2026-12-09-chapter-4-mountain-temple-design.md`) asks for a Kiyomizu-inspired temple whose
levels make the player swing, drop from canopies and fight a foe that outplays plain slashing. This batch builds the
first three levels (4-1 to 4-3), the look, the new foe and the tree; 4-4 to 4-6 and the boss follow after a playtest.

## Decision
- **Levels:** 4-1 Temple Approach (10 foes), 4-2 The Great Stage (11), 4-3 Into the Mountain (12). Each has a required
  Hook swing, and the foe count never drops level after level.
- **Hidden gate and secret heart:** one random roll for the batch gave both to 4-2 (the gate in the cracked foot of
  the cliff, the heart in a stone pier under the second veranda). 4-1 and 4-3 have visible gates.
  `test_hidden_gates.gd` defers the 40-60% share check for chapter 4 until all six levels exist
  (`SHARE_WAITS_FOR_LEVELS`).
- **Hook down-aim:** Down + I fires the Hook straight down. A ledge in `Player.SEE_THROUGH_GROUP` (a tree's canopy)
  gets a collision exception for a pull or a swing fired from it, so the ledge neither blocks the shot nor snags the
  swing; the exception is removed when the swing or pull ends.
- **Hook tree** (`HookTree`): a one-way canopy to stand on plus a `HookRing` branch point to swing from. Standing on a
  canopy skips that tree's own point. The canopy must be a plain hop above a still floor, with 60px of headroom, and
  have a foe it can drop on.
- **Temple monk:** a samurai variant with 4 HP, a 90px glaive, a 0.6s wind-up and a 1.0s cooldown. While he has
  noticed Hopmaru, a slash, air spin, dash slash, spear charge or shuriken from his front is blocked (BLOCK). The
  Hook and the Dive Strike get through, and a Hook strike breaks his guard for 1.2s (`guard_break_time`). Unaware, he
  has no guard, so a sneak slash or a Hook drop from a canopy fells him.
- **Required hook gaps:** a gap only the Hook crosses must beat the no-Hook reach by `HOOK_ONLY_MARGIN` (40px). That
  reach is simulated from `PlatformerMotion` (about 444px), not hard coded; 4-1's gap became 520px, matching 4-2's and
  4-3's.
- **Look:** `Platform.Style.TEMPLE` (appended as 6, since styles are saved as ints in scenes) and
  `scenes/temple_backdrop.tscn`.
- **Test bot:** RouteBot learned the Hook (`hooks` and `hook_drops` route keys), `early_hook.gd` presses I 0.2s early
  for 4-1, both 4-2 chains and 4-3's cave swing, and `play_chapter.gd` learns earlier bosses' skills when skipping
  ahead, failing loudly if a boss has none.

## Rationale
- A swing that no jump can make keeps the Hook from being optional; simulating the reach from the movement code keeps
  that true if jump tuning changes.
- Making the monk beatable only by the Hook, a Dive Strike, a sneak or a flank turns the skills from chapter 3 (and
  the Dive Strike) into a puzzle, without touching what the Hook does when it catches a foe.
- A see-through ledge exception, rather than a special aim, keeps one Hook rule: catches stay in plain sight and solid
  floors still block.
- Foes keep forgetting Hopmaru once he leaves their floor, so canopy drops work by approaching from another floor.
- The rule tests for trees came out of a review that found a decorative tree no one could use.

## Alternatives Considered
- **A guard that blocks from every side:** no play around the monk; rejected for a front-only guard.
- **Giving foes awareness memory so archers cover gaps:** rejected, it would change every chapter. Whether archers
  "cover gaps" is a playtest question instead.
- **Rolling the secret and hidden gates per level:** the batch shared one roll (4-2) so 4-4 to 4-6 can balance the
  chapter's share.
- **A hard-coded no-Hook reach:** it would drift when movement tuning changes.
- **A separate tree-only aim or a one-way platform copy of the ring:** rejected for one `HookRing` and one swing
  implementation.

## Consequences
- Open for the playtest (Linear NGU-38): the monk tuning (including whether `guard_break_time` should scale with foe
  pace); whether archers cover the gaps, since they only see Hopmaru on their own floor; the bamboo stub drawn under
  bolted rings; the shaded scenery torii, which can read as a goal; and the bamboo art reused for ring poles.
- The route bot clears every chapter 4 level with 3 of 5 hearts. Windowed RouteBot runs are not frame-deterministic;
  headless `--fixed-fps 60` runs are. The margin is tight on 4-2, so retune the monk with care.
- The full `./run_tests.sh` takes about 25 minutes or more.
- 4-4 to 4-6 and the boss are still to come; the hidden gate share check starts running when 4-6 exists.

## Related Code
- `scripts/player.gd` (down aim, `SEE_THROUGH_GROUP`, the ledge exception), `scripts/hook_tree.gd`,
  `scenes/hook_tree.tscn`, `scripts/hook_ring.gd`
- `scripts/temple_monk.gd`, `scripts/monk_guard.gd`, `resources/temple_monk_tuning.tres`
- `tools/levels/make_chapter4.py`, `resources/chapter_4.tres`, `scenes/levels/level_4_*.tscn`
- `scenes/temple_backdrop.tscn`, `Platform.Style.TEMPLE`
- `tests/integration/test_chapter_levels.gd`, `tests/integration/test_hidden_gates.gd`,
  `tests/integration/test_secret_hearts.gd`, `tests/integration/test_hook_tree.gd`
- `tests/e2e/early_hook.gd`, `tests/e2e/hook_course.gd`, `tests/e2e/temple_monk.gd`, `tests/e2e/routes.gd`,
  `tests/e2e/route_bot.gd`, `tests/e2e/play_chapter.gd`
