#!/usr/bin/env bash
# ABOUTME: Runs every Cube Hopper test suite: the level generators' Python tests, GUT unit + integration tests, then the headless e2e runs (level 1, chapters 1
# ABOUTME: to 4, pad playthrough, reset, touch, sight, controls, skills, lost run, secret, ledge peek, bosses of chapters 1 to 3 and 4-8's Super Guard, hook, Kagari guard, temple monk, route bot hook course, early hooks in 4-1, 4-2 and 4-3, lever and iron gate, guard pack, route bot maze course, 4-7 oubliette, 4-8 Hook loop, the slot screen, script runs' save root). Non-zero on fail.
set -euo pipefail
cd "$(dirname "$0")"

echo "== Level generator tests (Python) =="
python3 -m unittest discover -s tools/levels -p 'test_*.py'

echo "== Importing project =="
godot --headless --import >/dev/null 2>&1

echo "== Unit + integration tests (GUT) =="
godot --headless -s addons/gut/gut_cmdln.gd

echo "== End-to-end playthrough =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd

echo "== End-to-end playthrough on a pad =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd -- pad

echo "== End-to-end chapter 1 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 1

echo "== End-to-end chapter 2 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 2

echo "== End-to-end chapter 3 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 3

echo "== End-to-end chapter 4 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd -- 4

echo "== End-to-end reset =="
godot --headless --fixed-fps 60 -s res://tests/e2e/reset_level.gd

echo "== End-to-end touching enemies =="
godot --headless --fixed-fps 60 -s res://tests/e2e/touch_enemy.gd

echo "== End-to-end line of sight =="
godot --headless --fixed-fps 60 -s res://tests/e2e/hide_behind_cover.gd

echo "== End-to-end sneak attack =="
godot --headless --fixed-fps 60 -s res://tests/e2e/sneak_attack.gd

echo "== End-to-end controls =="
godot --headless --fixed-fps 60 -s res://tests/e2e/controls.gd

echo "== End-to-end spear charge =="
godot --headless --fixed-fps 60 -s res://tests/e2e/spear_charge.gd

echo "== End-to-end dive strike =="
godot --headless --fixed-fps 60 -s res://tests/e2e/dive_strike.gd

echo "== End-to-end lost run =="
godot --headless --fixed-fps 60 -s res://tests/e2e/lose_a_run.gd

echo "== End-to-end secret heart =="
godot --headless --fixed-fps 60 -s res://tests/e2e/find_secret.gd

echo "== End-to-end ledge peek =="
godot --headless --fixed-fps 60 -s res://tests/e2e/ledge_peek.gd

echo "== End-to-end boss fight, chapter 1 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/beat_boss.gd -- 1

echo "== End-to-end boss fight, chapter 2 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/beat_boss.gd -- 2

echo "== End-to-end boss fight, chapter 3 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/beat_boss.gd -- 3

echo "== End-to-end semi-boss fight, chapter 4's level 4-8 (the Super Guard frees Kasumi) =="
godot --headless --fixed-fps 60 -s res://tests/e2e/beat_boss.gd -- 4 level_4_8

echo "== End-to-end hook =="
godot --headless --fixed-fps 60 -s res://tests/e2e/hook.gd

echo "== End-to-end Kagari guard and swing opening =="
godot --headless --fixed-fps 60 -s res://tests/e2e/kagari_guard.gd

echo "== End-to-end temple monk =="
godot --headless --fixed-fps 60 -s res://tests/e2e/temple_monk.gd

echo "== End-to-end route bot hook course =="
godot --headless --fixed-fps 60 -s res://tests/e2e/hook_course.gd

echo "== End-to-end early hook across 4-1's gap =="
godot --headless --fixed-fps 60 -s res://tests/e2e/early_hook.gd -- 4-1

echo "== End-to-end early hook across 4-2's ring gap =="
godot --headless --fixed-fps 60 -s res://tests/e2e/early_hook.gd -- 4-2-rings

echo "== End-to-end early hook across 4-2's tree and ring gap =="
godot --headless --fixed-fps 60 -s res://tests/e2e/early_hook.gd -- 4-2-tree

echo "== End-to-end early hook across 4-3's cave chasm =="
godot --headless --fixed-fps 60 -s res://tests/e2e/early_hook.gd -- 4-3-cave

echo "== End-to-end lever and iron gate =="
godot --headless --fixed-fps 60 -s res://tests/e2e/lever_gate.gd

echo "== End-to-end prison guard pack =="
godot --headless --fixed-fps 60 -s res://tests/e2e/guard_pack.gd

echo "== End-to-end route bot maze course =="
godot --headless --fixed-fps 60 -s res://tests/e2e/maze_course.gd

echo "== End-to-end 4-7 oubliette holds without the Hook =="
godot --headless --fixed-fps 60 -s res://tests/e2e/pit_escape.gd

echo "== End-to-end 4-8 Hook loop from real strikes =="
godot --headless --fixed-fps 60 -s res://tests/e2e/super_guard_hook_loop.gd

echo "== End-to-end save slots (new game in Slot 2, Slot 1 untouched) =="
godot --headless --fixed-fps 60 -s res://tests/e2e/save_slots.gd

echo "== End-to-end script runs keep their saves under test_saves =="
godot --headless --fixed-fps 60 -s res://tests/e2e/script_run_saves.gd
