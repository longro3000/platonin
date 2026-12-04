#!/usr/bin/env bash
# ABOUTME: Runs every Cube Hopper test suite: GUT unit + integration tests, then the headless e2e runs (level 1, chapter 1,
# ABOUTME: reset, contact, sight and controls). Exits non-zero if any suite fails.
set -euo pipefail
cd "$(dirname "$0")"

echo "== Importing project =="
godot --headless --import >/dev/null 2>&1

echo "== Unit + integration tests (GUT) =="
godot --headless -s addons/gut/gut_cmdln.gd

echo "== End-to-end playthrough =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd

echo "== End-to-end chapter 1 =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_chapter.gd

echo "== End-to-end reset =="
godot --headless --fixed-fps 60 -s res://tests/e2e/reset_level.gd

echo "== End-to-end contact damage =="
godot --headless --fixed-fps 60 -s res://tests/e2e/touch_enemy.gd

echo "== End-to-end line of sight =="
godot --headless --fixed-fps 60 -s res://tests/e2e/hide_behind_cover.gd

echo "== End-to-end controls =="
godot --headless --fixed-fps 60 -s res://tests/e2e/controls.gd
