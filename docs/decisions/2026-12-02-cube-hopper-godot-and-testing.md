# Decision: Cube Hopper uses Godot 4 + GUT, with pure movement logic and a headless e2e bot

Date: 2026-12-02

## Context
First game in the workspace: a simple grey-box platformer. Needed an engine and a way to satisfy unit, integration and e2e test requirements for a game.

## Decision
- Godot 4.7 (GDScript), installed via `brew install --cask godot`.
- GUT 9.7.1 vendored in `addons/gut/` for unit + integration tests.
- Movement rules live in `PlatformerMotion` (RefCounted, no scene deps) so they can be unit tested frame by frame. `Player` is a thin `CharacterBody2D` wrapper.
- Feel numbers live in a `MovementTuning` resource (`resources/player_tuning.tres`).
- E2E: a `SceneTree` script plays the real main scene headless with `--fixed-fps 60`, sending real `InputEventAction`s and exiting 0/1.

## Rationale
Godot scenes and scripts are plain text, so they're easy to edit and review; Steam export is first-class. Separating pure motion from the node keeps tests fast and deterministic.

## Alternatives Considered
- Phaser 3 + TypeScript: no install needed and browser e2e is easy, but weaker native/Steam path.
- Testing movement only through physics: slow and harder to pin down coyote time / jump buffer edge cases.

## Consequences
- Changing jump tuning or level layout can break the e2e bot's jump waypoints (`JUMP_AT_X`); that's intended, as it flags levels that become impossible.
- Simulated input must use `Input.parse_input_event(InputEventAction)`, not `Input.action_press`, so `is_action_just_pressed` lines up with physics frames.

## Related Code
`games/cube-hopper/scripts/platformer_motion.gd`, `scripts/player.gd`, `tests/`, `run_tests.sh`
