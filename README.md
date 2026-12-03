# Cube Hopper

Grey-box 2D platformer built in Godot 4. Run, jump, and reach the green goal.

## Play

```sh
godot --path .            # run the game
godot -e --path .         # open in the editor
```

Controls: Arrows or A/D to move, Space/W/Up to jump (hold for higher). J/X swings the katana,
K/C throws a shuriken. Both attack in the direction Hopmaru faces.

## Combat

- **Katana:** short reach in front, 2 damage, hits each target once per swing.
- **Shuriken:** flies in a straight line for 256px (8 character lengths), 1 damage, stopped by walls.
- **Training dummies:** 3 HP, walk-through targets placed on the route.
- Numbers live in `resources/combat_tuning.tres`. Anything on physics layer 3 with a
  `take_hit(damage: int)` method can be struck (see `scripts/combat.gd`).

## Test

```sh
./run_tests.sh
```

- `tests/unit/` — GUT tests for `PlatformerMotion` (pure movement rules)
- `tests/integration/` — GUT tests for the player scene and level rules with real physics
- `tests/e2e/play_level.gd` — a headless bot plays the real level with input events and must reach the goal without dying

## Art

Theme: an original ninja village at dusk. All art is text pixel grids in `art/` (palette letters per
pixel, one block per frame):

| Source | Builds | Used by |
|---|---|---|
| `hopmaru.pxl` | `assets/sprites/hopmaru.png` (sheet) | player, Hopmaru the ninja |
| `stone_lantern.pxl` | `assets/sprites/stone_lantern.png` (sheet) | `scenes/stone_lantern.tscn` |
| `torii.pxl` | `assets/sprites/torii.png` | goal gate |
| `slash_arc.pxl`, `shuriken.pxl`, `training_dummy.pxl` | `assets/sprites/*.png` (sheets) | combat effects and targets |
| `tiles.pxl` | `assets/tiles/*.png` | `Platform` styles: GROUND, WOOD, STONE |
| `mountains.pxl`, `moon.pxl`, `village.pxl` | `assets/background/*.png` | parallax layers in `scenes/main.tscn` |

After editing any `.pxl`, rebuild:

```sh
godot --headless -s res://tools/build_sprites.gd
```

The source -> PNG list lives in `scripts/sprite_builds.gd`. A test fails if any PNG is stale.
Frame order in animated `.pxl` files must stay in sync with the `AtlasTexture` regions in their scenes.

## Tuning the feel

All movement numbers live in `resources/player_tuning.tres` (open it in the editor inspector).
The level layout is in `scenes/main.tscn`; platforms resize live in the editor via their `size` property.

If you change jump numbers or the level, re-run `./run_tests.sh` — the e2e bot's jump points
(`JUMP_AT_X` in `tests/e2e/play_level.gd`) may need adjusting.
