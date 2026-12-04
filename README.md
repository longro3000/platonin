# Cube Hopper

Grey-box 2D platformer built in Godot 4. Run, jump, and reach the green goal.

## Play

```sh
godot --path .            # run the game
godot -e --path .         # open in the editor
```

The game opens on the **chapter map** (see below). Pick a level there to play it.

Controls: Arrows or A/D to move, Space/W/Up to jump (hold for higher), Z/L to dash. C/J swings the katana,
X/K throws a shuriken. Both attack in the direction Hopmaru faces.

## Movement

- **Running jumps are short:** in the air Hopmaru tops out at 180px/s (`air_speed`), slower than his 300px/s run,
  so a plain running jump covers about 130px and falls short of the chapter's 140px pits.
- **Dash (Z):** a burst along the ground at 420px/s for 0.25s, the way he is steering (or facing). Steering
  back cancels it. 0.15s cooldown between dashes.
- **Dash jump:** jumping mid-dash (or running off a ledge mid-dash) keeps dash speed in the air until landing,
  covering about 280px: the way across wide pits. Let go of the direction to slow down in the air.
- **Air dash:** once per jump, Z flies level (no gravity) at dash speed for 0.2s. Landing gives it back.
- Numbers live in `resources/player_tuning.tres` (Dash group).
- **Dash trail:** while dashing, two pale blue blur copies smear right behind Hopmaru, and indigo shadows of his
  current frame drop every 0.035s, stay where they fell and fade out over 0.22s (`scripts/dash_trail.gd`,
  colors and timing exported on the Player's `DashTrail` node; silhouettes via `shaders/dash_ghost.gdshader`).
R (or the **Reset (R)** button, top right) restarts the level from scratch: enemies, dummies,
hearts and the goal all come back. M or Esc (or the **Map (M)** button) leaves for the chapter map without
clearing the level.

## Chapter 1: Dusk Over the Village

### The chapter map

`scenes/chapter_map.tscn` (the main scene) shows the chapter as a road through the village with one stop per
level. Grey stone stops with a keyhole are **locked**, red stops are **open**, and gold stops with a check are
**cleared**. Only 1-1 is open at first; clearing a level opens the next one, and cleared levels stay open to
replay. The road is lit gold up to the furthest cleared level and dashed beyond it.

- Left/Right walks Hopmaru between open stops (never onto a locked one); Space/Enter plays the stop he is on,
  and clicking an open stop plays it.
- Reaching a level's torii gate shows "Level complete!" (or "Chapter complete!" on 1-5), saves the level as
  cleared, and after a short pause (`advance_delay`, 1.5s) returns to the map. There the newly opened stretch of
  road lights up and Hopmaru walks on to the next level.
- Progress is saved to `user://progress.cfg` the moment a gate is reached (`scripts/progress_store.gd`, the
  `Progress` autoload). Tests use their own save files, never this one.

### Levels

Each level starts with full hearts. R restarts the level you are on, and falling or running out of hearts
sends you back to its start.

| Level | Scene | Enemies | Moving platforms | What's new |
|---|---|---|---|---|
| 1-1 Training Grounds | `scenes/main.tscn` | 2 | moving ledge, lift | dummies, cover, the basics |
| 1-2 Rooftop Run | `scenes/levels/level_1_2.tscn` | 3 | bridge, lift | two foes on one roof, a crate hiding a samurai |
| 1-3 Bamboo Bridges | `scenes/levels/level_1_3.tscn` | 4 | two bridges | chained rides over one long pit, a samurai on a narrow island, a jump up to the gate |
| 1-4 Castle Wall | `scenes/levels/level_1_4.tscn` | 5 | two lifts, bridge | climbing ramparts, fighting on high stone walls |
| 1-5 Shogun's Gate | `scenes/levels/level_1_5.tscn` | 6 | bridge, lift | an archer behind a crate, two samurai at once, an archer guarding the gate |

The sky darkens from dusk toward night as the chapter goes on (`Backdrop.tint`). The chapter's level
list lives in `resources/chapter_1.tres`; each level scene sets `chapter` and `level_title` on its root.
Every level instances the shared `scenes/backdrop.tscn` and `scenes/hud.tscn`.

## Combat

- **Katana:** short reach in front, 2 damage, hits each target once per swing.
- **Dash slash:** pressing the katana key mid-dash (ground or air) strikes twice straight ahead, 2 damage per
  strike, reaching 76px in front (`dash_slash_*` in `resources/combat_tuning.tres`). A target still in front for
  the second strike is hit again, so it deals up to 4: enough to fell a samurai in one pass. Its own pose and an
  X-shaped double streak. 0.5s before the katana is ready again.
- **Air spin slash:** pressing the katana key in the air spins the blade in a full circle around Hopmaru,
  hitting everything on both sides (2 damage, 44px radius). Every jump or fall allows 1 spin right away; after
  0.4s in the air a 2nd unlocks; never more than 2 per stay in the air, and landing resets the count. Spins
  share the katana cooldown.
- **Shuriken:** flies in a straight line for 256px (8 character lengths), 1 damage, stopped by walls.
- **Training dummies:** 3 HP, walk-through targets placed on the route.
- **Hopmaru's health:** 5 hearts (HUD, top left). A hit knocks him back, stuns him briefly, then
  gives ~1s of blinking invulnerability. At 0 hearts he respawns at the start with full health.
- **Solid enemies:** living enemies block Hopmaru's path, and **touching one costs a heart**
  (`contact_damage`) and knocks him away from it, landing on an enemy's head included. After any hit he
  can walk through enemies for 0.5s (`pass_through_time`) and stays passable while still inside one, so
  he is never shoved out; if he is still inside when the 1s invulnerability ends, the touch hurts again.
  Enemy bodies never stop arrows or shurikens, and a defeated enemy is harmless and stops blocking at once.
- Numbers live in `resources/combat_tuning.tres`. Anything on physics layer 3 with a
  `take_hit(damage: int, from_direction: float)` method can be struck (see `scripts/combat.gd`).

## Enemies

Both patrol a short beat around their post and show a **"!" wind-up** before every attack.
They only **spot Hopmaru on their own platform**, within their sight range, with **nothing solid in
between**: hide behind a wall or block (e.g. left of the step block on the samurai's ground) and they
won't see you. Other enemies don't block the view. Mid-jump, Hopmaru still counts as on the platform he
jumped from. When an enemy loses sight of him, it patrols around **the spot where it lost him** instead
of returning to its post. They stop at ledges and walls. They are solid: they block Hopmaru and stop walking when they bump into him.

| Enemy | HP | Sight | Movement | Attack | Hit reaction | Tuning |
|---|---|---|---|---|---|---|
| Samurai | 4 | 640px | Chases at 150px/s until within slashing range | Melee katana slash (red arc), 0.5s wind-up | Armored: keeps swinging | `resources/samurai_tuning.tres` |
| Archer | 2 | 480px | Walks into arrow range; backs away while reloading if Hopmaru is within 140px | Straight-line arrow, 400px range, 0.6s draw | Staggered out of the draw | `resources/archer_tuning.tres` |

## Level features

- **Cover:** a crate (`scenes/crate.tscn`) and a barrel (`scenes/barrel.tscn`) stand on the archer's
  ground. They are solid world objects: they block Hopmaru, arrows and shurikens, turn patrolling
  enemies around, and hide him from enemies on the other side. You can jump on them, but standing on
  top counts as another platform, and mid-jump enemies can see you over them.
- **Breakable crates:** crates take 3 damage (2 katana slashes or 3 shurikens). They crack when hit and
  burst into splinters when smashed, after which they no longer block or hide anything. Barrels are
  unbreakable. Only Hopmaru's attacks break crates.
- **Lift and the gate perch:** the torii gate stands on a perch high against the right wall. A lift next to
  it rises from just above the samurai's ground to the perch and back (1s pause at each end). Board it from
  the side: standing underneath it leaves no room to jump. A breakable crate guards the gate.
- **Moving ledge:** the high wooden ledge drifts back and forth over the pit between the low ledge and the
  samurai's ground. Any `Platform` moves when given a `travel` offset (with `travel_speed` and
  `end_pause`); riders are carried along. Miss the timing and you fall back to the start.

Hit feedback (`scripts/hit_effects.gd`): white flash shader, floating damage numbers, spark bursts,
screen shake, and a fade-out on defeat.

## Test

```sh
./run_tests.sh
```

- `tests/unit/` — GUT tests for `PlatformerMotion` (pure movement rules)
- `tests/integration/` — GUT tests for the player scene and level rules with real physics
- `tests/e2e/play_chapter.gd` — from a fresh save, the bot opens the chapter map, checks that a locked stop
  can't be picked, then picks each level with real key presses and clears it (without dying, every enemy
  defeated), coming back to the map each time; all five must end up cleared in the save file
- `tests/e2e/play_level.gd` — a headless bot plays the real level with input events and must reach the goal without dying,
  defeating every enemy (each must have walked from its post), riding the moving ledge and the lift, smashing
  the gate crate, never standing inside
  a solid enemy, and passing through enemies only for as long as his hits allow
- `tests/e2e/touch_enemy.gd` — runs at an archer with its bow put away: touching it must cost a heart,
  then the pass-through window must carry Hopmaru past it
- `tests/e2e/hide_behind_cover.gd` — hides behind the crate (the archer must not draw), then left of the
  step block (the samurai must keep patrolling), then climbs into view (the samurai must spot him)
- `tests/e2e/controls.gd` — presses the physical keys: X must throw a shuriken, C must slash on the ground and spin
  after jumping with Space, Z must dash, and Z then C must dash slash
- `tests/e2e/route_bot.gd` — the shared bot: follows each level's route in `tests/e2e/routes.gd` (where to jump or
  dash jump, which moving platforms to ride), hops barrels, smashes crates in its way, and fights enemies on its own
  platform that it has a clear shot at
- `tests/e2e/reset_level.gd` — the bot defeats the archer, presses R, then clicks the HUD reset button; each reset must bring back a fresh level

## Art

Theme: an original ninja village at dusk. All art is text pixel grids in `art/` (palette letters per
pixel, one block per frame):

| Source | Builds | Used by |
|---|---|---|
| `hopmaru.pxl` | `assets/sprites/hopmaru.png` (sheet) | player, Hopmaru the ninja |
| `stone_lantern.pxl` | `assets/sprites/stone_lantern.png` (sheet) | `scenes/stone_lantern.tscn` |
| `torii.pxl` | `assets/sprites/torii.png` | goal gate |
| `slash_arc.pxl`, `dash_slash.pxl`, `shuriken.pxl`, `training_dummy.pxl` | `assets/sprites/*.png` (sheets) | combat effects and targets |
| `samurai.pxl`, `archer.pxl` | `assets/sprites/*.png` (sheets) | enemies (idle, windup, attack, hurt, walk) |
| `arrow.pxl` | `assets/sprites/arrow.png` | archer projectile |
| `icons.pxl` | `assets/ui/*.png` | hearts and the "!" wind-up warning |
| `props.pxl` | `assets/props/*.png` | crate (intact, cracked) and barrel cover |
| `tiles.pxl` | `assets/tiles/*.png` | `Platform` styles: GROUND, WOOD, STONE |
| `mountains.pxl`, `moon.pxl`, `village.pxl` | `assets/background/*.png` | parallax layers in `scenes/backdrop.tscn` |

After editing any `.pxl`, rebuild:

```sh
godot --headless -s res://tools/build_sprites.gd
```

The source -> PNG list lives in `scripts/sprite_builds.gd`. A test fails if any PNG is stale.
Frame order in animated `.pxl` files must stay in sync with the `AtlasTexture` regions in their scenes.

## Tuning the feel

All movement numbers live in `resources/player_tuning.tres` (open it in the editor inspector).
Level layouts are in `scenes/main.tscn` and `scenes/levels/`; platforms resize live in the editor via their
`size` property. Moving platforms must start at their near end (left, or bottom for lifts), and enemies stand
at least 100px from the ends of their platform (`tests/integration/test_chapter_levels.gd` checks both).

If you change jump numbers or a level, re-run `./run_tests.sh`: the bot's jump points and ride spots for that
level (in `tests/e2e/routes.gd`) may need adjusting. A new level needs its own route there.
