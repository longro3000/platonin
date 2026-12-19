# Controller Support Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make Cube Hopper fully playable on an Xbox-layout pad (Nguyen Bui's Flydigi Direwolf 4), with on-screen text that names the controls of the device last used.

**Architecture:**
- Pad events are added next to the keys in `project.godot`'s input map. The player rounds the stick to full speed.
- A `Controls` autoload (`ControlPrompts`) tracks the last device and fills `{action}` templates.
- A `ControlText` child node keeps its parent Label's or Button's text filled and live.
- The route bot gains a pad mode, so a whole level is played with pad events only.

**Tech Stack:** Godot 4.7 GDScript, GUT (unit + integration), headless e2e scripts run by `./run_tests.sh`.

**Spec:** `docs/superpowers/specs/2026-12-19-controller-support-design.md`

## Global Constraints

- Button layout:
  - Left stick + D-pad: `move_left` / `move_right` / `move_up` / `move_down`
  - A: `jump`
  - X: `slash`
  - Y: `throw`
  - B: `hook`
  - RT and RB: `dash`
  - Start: `map`
  - View (Back): `reset`
- Stick up does not jump. `jump` keeps Space, W and Up on the keyboard.
- The stick and D-pad give full-speed movement past the dead zone, the same as a key press. Half-tilts do not walk
  slower.
- No change to how Hopmaru moves or how levels play. Every existing e2e keeps its result: the same hearts, and the bot
  still finishes.
- Bindings live only in `project.godot`'s input map, never added from code.
- Not in scope:
  - vibration
  - a rebinding screen
  - PlayStation or Switch names
  - analog walking speed
- Keyboard text stays exactly as it reads today wherever this plan does not say otherwise.
- House rules:
  - every code file starts with two `# ABOUTME: ` lines;
  - comments are evergreen;
  - no names like new/improved;
  - strict TDD;
  - test output pristine (no ERROR or WARNING lines);
  - conventional imperative commits ending `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`;
  - commit and push after each task;
  - never `--no-verify`.

## Review Focus

1. **Holding the stick on the chapter map.** A held stick sends a stream of motion events as it jitters. It must step
   one stop per push, not race across the map. Owned by Task 1: `test_a_held_stick_steps_the_map_once`.
2. **Stick drift while typing.** A resting stick drifts by small amounts. Drift below the dead zone must not flip the
   text to pad names while the player uses the keyboard. Owned by Task 2:
   `test_stick_drift_below_the_dead_zone_keeps_the_keyboard`.
3. **A pad plugged in but untouched at boot.** The text starts with keyboard names. Only a real pad press flips it.
   Owned by Task 2: `test_the_device_starts_as_keyboard`.
4. **RT is a trigger axis.** A slow, jittery pull must fire one dash, not several. Owned by Task 1:
   `test_a_jittery_rt_pull_dashes_once`.
5. **Switching device while a skill card is on screen.** The card's how-to line must update on the spot. Owned by
   Task 3: `test_the_skill_card_follows_a_device_change_while_shown`.

---

### Task 1: Pad bindings and full-speed stick

**Files:**
- Modify: `project.godot` (the `[input]` section)
- Modify: `scripts/player.gd:123` and `scripts/player.gd:407` (the two `Input.get_axis("move_left", "move_right")` calls)
- Modify: `scripts/chapter_map.gd:153-163` (`_unhandled_input`), only if Review Focus 1's test fails
- Create: `tests/integration/test_pad_controls.gd`

**Interfaces:**
- Produces: the pad events every later task relies on.
  - **Buttons:**
    - `jump` gets `JOY_BUTTON_A`
    - `slash` gets `JOY_BUTTON_X`
    - `throw` gets `JOY_BUTTON_Y`
    - `hook` gets `JOY_BUTTON_B`
    - `dash` gets `JOY_BUTTON_RIGHT_SHOULDER` and `JOY_AXIS_TRIGGER_RIGHT` (+1)
    - `map` gets `JOY_BUTTON_START`
    - `reset` gets `JOY_BUTTON_BACK`
  - **Movement:**
    - `move_left` gets `JOY_BUTTON_DPAD_LEFT` and `JOY_AXIS_LEFT_X` (-1)
    - `move_right` gets `JOY_BUTTON_DPAD_RIGHT` and `JOY_AXIS_LEFT_X` (+1)
    - `move_up` gets `JOY_BUTTON_DPAD_UP` and `JOY_AXIS_LEFT_Y` (-1)
    - `move_down` gets `JOY_BUTTON_DPAD_DOWN` and `JOY_AXIS_LEFT_Y` (+1)
  - **Dead zone:** `"deadzone": 0.5` on the four move actions and on `dash`. Other actions keep 0.2.
  - Use `"device": -1` (all devices) on every pad event.

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_pad_controls.gd` (extends GutTest; reuse the
  `before_each` level setup from `tests/integration/test_controls.gd`). Helpers `_pad_button(index, pressed)` and
  `_pad_axis(axis, value)` build `InputEventJoypadButton` / `InputEventJoypadMotion`, call `Input.parse_input_event`,
  then `Input.flush_buffered_events()`.
  - `test_every_action_has_its_pad_binding`: for each action, the button indices and the axis/sign pairs among
    `InputMap.action_get_events(action)` equal the Interfaces list exactly.
  - `test_the_move_actions_and_dash_use_a_half_way_dead_zone`: `InputMap.action_get_deadzone(a) == 0.5` for the four
    move actions and `dash`.
  - `test_pad_a_jumps`: press A, wait 2 physics frames, `level.player.velocity.y < 0`.
  - `test_pad_x_swings_the_katana`: the `AttackPivot/SlashArc` is visible, the same check as
    `test_pressing_c_swings_the_katana`.
  - `test_pad_y_throws_a_shuriken`: one node in group `shurikens`.
  - `test_rt_and_rb_each_dash`: an RT axis at 1.0 gives `level.player.is_dashing()`. Release, wait for the dash to end,
    then RB gives it again.
  - `test_a_jittery_rt_pull_dashes_once`: RT axis 0.6, 0.8, 1.0, 0.9, 1.0 over 5 physics frames. The `dashed` signal
    fires once.
  - `test_a_half_tilted_stick_runs_at_full_speed`: LEFT_X at 0.6 for 30 physics frames gives the same
    `level.player.velocity.x` as holding the Right arrow key for 30 frames in a fresh level. Both equal
    `level.player.tuning.run_speed`.
  - `test_stick_drift_does_not_walk`: LEFT_X at 0.3 for 30 frames. `level.player.velocity.x == 0.0`.
  - `test_stick_up_does_not_jump`: LEFT_Y at -1.0 for 10 frames. Hopmaru is still `is_on_floor()`.
  - `test_view_resets_and_start_opens_the_map`: View calls the same path as R. Assert what `test_level_reset.gd`
    asserts for the R key: a fresh level replaces this one. Start leaves for the map, the same as
    `test_level_finish.gd`'s Map button test.
  - `test_a_held_stick_steps_the_map_once`: instance `res://scenes/chapter_map.tscn` (as `test_chapter_map` tests do).
    Wait past its deaf time, then send LEFT_X 0.6, 0.8, 1.0, 0.95, 1.0 as separate events. The selected stop moved by
    exactly 1. Returning to 0.0 and pushing to 1.0 again moves it once more.
  - `test_pad_a_starts_the_selected_level_on_the_map`.

- [ ] **Step 2: Run them to see them fail**
  Run: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=test_pad_controls`
  Expected: the binding tests FAIL (no joypad events). The stick-speed test FAILs on velocity (0.6 strength gives 60%
  speed), once the binding exists.

- [ ] **Step 3: Add the pad events to `project.godot`** in the editor's serialized form, for example
  `Object(InputEventJoypadButton,"resource_local_to_scene":false,"resource_name":"","device":-1,"button_index":0,"pressure":0.0,"pressed":true,"script":null)`
  and
  `Object(InputEventJoypadMotion,"resource_local_to_scene":false,"resource_name":"","device":-1,"axis":0,"axis_value":-1.0,"script":null)`.
  Keep each action's existing keys first and in order.

- [ ] **Step 4: Round the stick to full speed in `scripts/player.gd`.** Wrap both `Input.get_axis("move_left",
  "move_right")` calls in `signf(...)`. Keys already give -1, 0 or 1, so keyboard play is unchanged. Comment why: a
  half tilt runs at full speed, like a key.

- [ ] **Step 5: Make the map step once per push, if `test_a_held_stick_steps_the_map_once` fails.** In
  `ChapterMap._unhandled_input`, ignore `move_left` / `move_right` events where `event.is_echo()` holds, or where the
  action was already held before this event. Use `Input.is_action_just_pressed` on the action, checked in the event
  handler. Keep the key and mouse behaviour as it is.

- [ ] **Step 6: Run the task's tests and the neighbours**
  Run: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=test_pad_controls`, then
  `-gselect=test_controls`, `-gselect=test_chapter_map`, `-gselect=test_dash`.
  Expected: all PASS, no ERROR or WARNING lines.

- [ ] **Step 7: Run the full suite** (`./run_tests.sh`, 25+ minutes). Expected: exit 0, every e2e passes with its
  usual hearts.

- [ ] **Step 8: Commit and push**
  ```bash
  git add project.godot scripts/player.gd scripts/chapter_map.gd tests/integration/test_pad_controls.gd
  git commit -m "feat: play with an Xbox-layout pad"
  git push
  ```

### Task 2: Last-device tracking and control-name templates

**Files:**
- Create: `scripts/control_prompts.gd` (`class_name ControlPrompts`, extends Node)
- Create: `scripts/control_text.gd` (`class_name ControlText`, extends Node)
- Modify: `project.godot` (`[autoload]`: `Controls="*res://scripts/control_prompts.gd"`)
- Create: `tests/unit/test_control_prompts.gd`
- Create: `tests/integration/test_control_device.gd`

**Interfaces:**
- Consumes: Task 1's dead zone 0.5 on the move actions.
- Produces:
  - `enum Device { KEYBOARD, PAD }` in `ControlPrompts`.
  - `var device: Device` on the `Controls` autoload, starting at `KEYBOARD`.
  - `signal device_changed(device: Device)`, emitted only when the device actually changes.
  - `static func name_of(action: StringName, device: Device, every_key: bool = false) -> String`.
  - `static func fill_for(template: String, device: Device) -> String`: replaces each `{action}` with
    `name_of(action, device)` and each `{action+}` with `name_of(action, device, true)`. Text outside braces is
    untouched.
  - `func fill(template: String) -> String`: `fill_for(template, device)`.
  - `func observe(event: InputEvent) -> void`, called from the autoload's `_input`:
    - an `InputEventKey` press or an `InputEventMouseButton` press sets KEYBOARD;
    - an `InputEventJoypadButton` press sets PAD;
    - an `InputEventJoypadMotion` with `absf(axis_value) >= 0.5` sets PAD;
    - anything else changes nothing.
  - `ControlText` (Node): `@export_multiline var template: String`. Setting `template` refreshes. On `_ready` and on
    `Controls.device_changed` it sets `get_parent().text = Controls.fill(template)`. The parent is any node with a
    `text` property (Label, Button).

**Names `name_of` returns** (keyboard short / keyboard every_key / pad short / pad every_key):

| action | kb | kb+ | pad | pad+ |
|---|---|---|---|---|
| `move` | Arrows | Arrows / A D | Stick | Stick / D-pad |
| `move_left` | Left | Left / A | Left | Left |
| `move_right` | Right | Right / D | Right | Right |
| `move_up` | Up | Up / W | Up | Up |
| `move_down` | Down | Down / S | Down | Down |
| `jump` | Space | Space / W | A | A |
| `dash` | Z | Z / L | RT | RT / RB |
| `slash` | C | C / J | X | X |
| `throw` | X | X / K | Y | Y |
| `hook` | I | I | B | B |
| `reset` | R | R | View | View |
| `map` | M | M | Start | Start |
| `ui_accept` | Space / Enter or click | Space / Enter or click | A | A |

`move` is a pseudo-action for hint lines. An unknown action name raises `push_error` and returns the name itself; its
test captures the error.

- [ ] **Step 1: Write the failing unit tests** in `tests/unit/test_control_prompts.gd`:
  - `test_names_follow_the_table`: every row above, all four columns.
  - `test_fill_for_swaps_short_and_every_key_tokens`:
    - `fill_for("{dash} then {slash} on the ground", KEYBOARD) == "Z then C on the ground"`
    - the same template with `PAD` gives `"RT then X on the ground"`
    - `fill_for("{dash+} dash", KEYBOARD) == "Z / L dash"`
  - `test_fill_for_leaves_plain_text_alone`: `fill_for("no tokens here", PAD) == "no tokens here"`.
  - `test_an_unknown_action_is_reported`: `name_of(&"fly", KEYBOARD) == "fly"`, and the pushed error is captured and
    asserted.

- [ ] **Step 2: Write the failing integration tests** in `tests/integration/test_control_device.gd`, using `Controls`
  (the autoload). Set `Controls.device = ControlPrompts.Device.KEYBOARD` in `before_each`, so tests don't leak.
  - `test_the_device_starts_as_keyboard`: a fresh `ControlPrompts.new()` has `device == KEYBOARD`.
  - `test_a_pad_button_switches_to_pad_and_a_key_switches_back`: through `Input.parse_input_event`, with the signal
    watched. `device_changed` fires twice, with PAD then KEYBOARD.
  - `test_a_repeated_pad_press_does_not_signal_again`.
  - `test_stick_drift_below_the_dead_zone_keeps_the_keyboard`: LEFT_X 0.3 and LEFT_Y -0.2 leave `device == KEYBOARD`.
    LEFT_X 0.6 switches to PAD.
  - `test_a_mouse_click_switches_to_keyboard`.
  - `test_control_text_fills_its_label_and_follows_the_device`: a Label with a ControlText child, template
    `"Reset ({reset})"`, added to the tree. Its text is `"Reset (R)"`. A pad button press makes it `"Reset (View)"`.
    Then with a Button parent, the same template gives the same result.
  - `test_setting_the_template_refreshes_the_text`.

- [ ] **Step 3: Run them to see them fail**
  Run: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=test_control_prompts`, then `-gselect=test_control_device`.
  Expected: FAIL. The class is missing.

- [ ] **Step 4: Implement `scripts/control_prompts.gd` and `scripts/control_text.gd`, and register the autoload** as
  `Controls`. The autoload name differs from the class name on purpose: Godot refuses an autoload named like a
  `class_name`.

- [ ] **Step 5: Run the task's tests, plus `-gselect=test_script_load_order`**
  Expected: PASS, pristine. The load-order test loads every script in a fresh Godot, so the new scripts must load
  clean.

- [ ] **Step 6: Commit and push**
  ```bash
  git add scripts/control_prompts.gd scripts/control_text.gd project.godot tests/unit/test_control_prompts.gd tests/integration/test_control_device.gd
  git commit -m "feat: track the last input device and name its controls"
  git push
  ```

### Task 3: On-screen text follows the device

**Files:**
- Modify: `scenes/hud.tscn`
  - a `ControlText` child under `ControlsLabel`, `ResetButton`, `MapButton` and `SkillCard/HowTo`
- Modify: `scenes/chapter_map.tscn`
  - a `ControlText` child under `UI/HintLabel`
- Modify: `scripts/boss_arena.gd:194-204` (`_show_skill_card`)
- Modify: `resources/gate_warden_tuning.tres`, `resources/roof_stalker_tuning.tres`, `resources/kagari_tuning.tres`
  (`skill_how_to`)
- Modify: `scripts/boss_tuning.gd:15` (the default `skill_how_to`)
- Modify: `tests/integration/test_controls.gd`, `tests/integration/test_boss_level.gd`
- Create: `tests/integration/test_control_hints.gd`

**Interfaces:**
- Consumes:
  - from Task 2: `ControlText.template`, `Controls.fill`, `Controls.device`;
  - from Task 1: the pad bindings, for pressing real pad buttons in the tests.
- Produces: the templates below. Keyboard output must match today's text exactly, except for the dive strike card (see
  the template table).

| Node / resource | Template |
|---|---|
| `HUD/ControlsLabel` | `{move+} move  -  {jump+} jump  -  {dash+} dash  -  {slash+} katana  -  {throw+} shuriken  -  {reset} reset  -  {map} map` |
| `HUD/ResetButton` | `Reset ({reset})` |
| `HUD/MapButton` | `Map ({map})` |
| `UI/HintLabel` (chapter map) | `{move_left} / {move_right} choose a level  -  {ui_accept} to play` |
| gate warden `skill_how_to` and the `boss_tuning.gd` default | `{dash} then {slash} on the ground: run the spear through every foe in your way` |
| roof stalker `skill_how_to` | `{move_down+} + {slash} in the air: plunge straight down, then burst on landing` |
| kagari `skill_how_to` | `{hook} ({move_up} + {hook} aims up, {move_down} + {hook} aims down): hook a ring to swing, or a foe to fly straight at it` |

On the keyboard the dive strike card reads "Down / S + C" where it read "Down (or S) + C". That is the one keyboard
wording change; the table's `kb+` column makes it.

`_show_skill_card` sets `card.get_node("HowTo/ControlText").template = _boss.tuning.skill_how_to` instead of setting
`HowTo.text` directly.

- [ ] **Step 1: Write the failing tests** in `tests/integration/test_control_hints.gd`:
  - `test_the_hud_line_reads_as_today_on_the_keyboard`: `HUD/ControlsLabel.text == "Arrows / A D move  -  Space / W
    jump  -  Z / L dash  -  C / J katana  -  X / K shuriken  -  R reset  -  M map"`.
  - `test_the_hud_line_names_pad_buttons_after_a_pad_press`: the text equals `"Stick / D-pad move  -  A jump  -  RT /
    RB dash  -  X katana  -  Y shuriken  -  View reset  -  Start map"`. Then one key press restores the keyboard line.
  - `test_the_reset_and_map_buttons_name_the_device`: `"Reset (R)"` / `"Map (M)"`, then `"Reset (View)"` /
    `"Map (Start)"`.
  - `test_the_chapter_map_hint_names_the_device`: `"Left / Right choose a level  -  Space / Enter or click to play"`,
    then `"Left / Right choose a level  -  A to play"`.
  - `test_the_skill_card_follows_a_device_change_while_shown`: drive the card the way
    `test_boss_level.gd:266`'s test does. With the keyboard, HowTo contains `"Z then C"`. After a pad button press
    while the card is visible, it contains `"RT then X"`.
  - `test_every_boss_how_to_fills_without_braces_left`: for each of the three tuning resources,
    `ControlPrompts.fill_for(skill_how_to, d)` contains no `{` or `}`, for both devices.
  - Each test resets `Controls.device` to KEYBOARD in `before_each`.

- [ ] **Step 2: Run them to see them fail**
  Run: `godot --headless -s addons/gut/gut_cmdln.gd -gselect=test_control_hints`
  Expected: the pad-side assertions FAIL.

- [ ] **Step 3: Add the ControlText children and the templates** to the scenes and resources, and change
  `_show_skill_card`. Leave each label's static `text` as its keyboard reading, so the editor preview stays sensible.

- [ ] **Step 4: Run the task's tests and the neighbours**
  Run: `-gselect=test_control_hints`, `-gselect=test_controls`, `-gselect=test_boss_level`,
  `-gselect=test_boss_tuning`, `-gselect=test_chapter_map`, `-gselect=test_level_reset`, `-gselect=test_level_finish`.
  Expected: PASS, pristine. `test_controls.gd`'s hint test and `test_boss_level.gd:266` pass unchanged (keyboard text).

- [ ] **Step 5: Commit and push**
  ```bash
  git add scenes/hud.tscn scenes/chapter_map.tscn scripts/boss_arena.gd scripts/boss_tuning.gd resources/*_tuning.tres tests/integration/test_control_hints.gd
  git commit -m "feat: name the pad's buttons on screen when it is in use"
  git push
  ```

### Task 4: Play a whole level with the pad, and document it

**Files:**
- Modify: `tests/e2e/route_bot.gd:927-931` (`static func send`)
- Modify: `tests/e2e/play_level.gd` (accept a `-- pad` argument)
- Modify: `run_tests.sh` (a new e2e line, plus the ABOUTME list)
- Modify: `README.md` (the Controls line near line 14, plus a pad table)
- Create: `docs/decisions/2026-12-19-cube-hopper-controller-support.md`

**Interfaces:**
- Consumes:
  - from Task 1: the pad bindings;
  - from Task 2: `Controls.device`.
- Produces:
  - `static var use_pad: bool = false` on RouteBot.
  - When `use_pad` is true, `send(action, pressed)` builds the pad event for the action instead of an
    `InputEventAction`:
    - `JoypadButton` for `jump`, `slash`, `throw`, `hook`, `reset`, `map`;
    - D-pad buttons for the four moves;
    - `JOY_AXIS_TRIGGER_RIGHT` at 1.0 / 0.0 for `dash`.
  - An action the bot sends with no pad mapping fails loudly (`push_error` and a non-zero exit through the bot's usual
    failure path), never a silent fallback to `InputEventAction`.

- [ ] **Step 1: Write the failing e2e.** Run `godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd -- pad`.
  - In pad mode the script sets `RouteBot.use_pad = true`.
  - It plays the same level `play_level.gd` plays, and asserts it reaches the goal with the same pass condition.
  - At the end it also asserts `Controls.device == ControlPrompts.Device.PAD`. This proves the run really used pad
    events.

  Expected before Step 2: FAIL, because `-- pad` is ignored and `Controls.device` stays KEYBOARD.

- [ ] **Step 2: Implement pad mode in `RouteBot.send` and the argument in `play_level.gd`.**

- [ ] **Step 3: Run both modes**
  Run: `godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd -- pad`, and the same without `-- pad`.
  Expected: both exit 0 with the same result as before.

- [ ] **Step 4: Add the e2e to `run_tests.sh`** after "End-to-end playthrough":
  `echo "== End-to-end playthrough on a pad =="` /
  `godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd -- pad`. Add "pad playthrough" to the ABOUTME list.

- [ ] **Step 5: Document it.**
  - In `README.md`, under Controls, add a "Controller" table with the layout from Global Constraints. Note that the
    on-screen text switches to the pad's buttons when the pad is used.
  - Write the decision log in the house format (Context / Decision / Rationale / Alternatives Considered /
    Consequences / Related Code). It covers:
    - approach A over B and C;
    - stick up not jumping;
    - full-speed stick;
    - `{action}` / `{action+}` templates;
    - the one keyboard wording change on the dive strike card.

- [ ] **Step 6: Run the full suite** (`./run_tests.sh`). Expected: exit 0, pristine, every e2e with its usual result.

- [ ] **Step 7: Commit and push**
  ```bash
  git add tests/e2e/route_bot.gd tests/e2e/play_level.gd run_tests.sh README.md docs/decisions/2026-12-19-cube-hopper-controller-support.md
  git commit -m "test: play a level with pad input only; document controller support"
  git push
  ```
