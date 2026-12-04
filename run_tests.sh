#!/usr/bin/env bash
# ABOUTME: Runs every Cube Hopper test suite: GUT unit + integration tests, then the headless e2e playthrough, reset, contact, sight and controls runs.
# ABOUTME: Exits non-zero if any suite fails.
set -euo pipefail
cd "$(dirname "$0")"

echo "== Importing project =="
godot --headless --import >/dev/null 2>&1

echo "== Unit + integration tests (GUT) =="
godot --headless -s addons/gut/gut_cmdln.gd

echo "== End-to-end playthrough =="
godot --headless --fixed-fps 60 -s res://tests/e2e/play_level.gd

echo "== End-to-end reset =="
godot --headless --fixed-fps 60 -s res://tests/e2e/reset_level.gd

echo "== End-to-end contact damage =="
godot --headless --fixed-fps 60 -s res://tests/e2e/touch_enemy.gd

echo "== End-to-end line of sight =="
godot --headless --fixed-fps 60 -s res://tests/e2e/hide_behind_cover.gd

echo "== End-to-end controls =="
godot --headless --fixed-fps 60 -s res://tests/e2e/controls.gd
