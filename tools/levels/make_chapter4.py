# ABOUTME: Writes chapter 4's level scenes (mountain temple: stone steps, lacquered walkways, hook trees, hook rings, monks,
# ABOUTME: tunnels inside the mountain) from compact specs. Run from the project root: python3 tools/levels/make_chapter4.py (then reimport in Godot).
import sys
import os
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
STONE, CAVE, TEMPLE = 2, 5, 6
# The temple grounds' floor, and the great stage deck up on its pillars.
FLOOR, STAGE = 760, 520
# Tunnels inside the mountain: the floor above them is a slab down to SLAB_BOTTOM, their floor is at CAVE_FLOOR.
SLAB_BOTTOM, CAVE_FLOOR = 800, 1040
ROPE = 170          # rope ninja rope_length: the bottom of his swing is a standing ninja's height over the floor
# Hidden gates and the secret heart, picked at random for 4-1..4-3:
#   python3 -c "import random; h=random.sample(['4-1','4-2','4-3'], random.choice([1,2])); print('hidden:', h, 'secret:', random.choice(['4-1','4-2','4-3']))"
#   hidden: ['4-2'] secret: 4-2
HEADER = '''[gd_scene load_steps=%d format=3]

[ext_resource type="Script" path="res://scripts/level.gd" id="1_level"]
[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="2_player"]
[ext_resource type="PackedScene" path="res://scenes/platform.tscn" id="3_platform"]
[ext_resource type="PackedScene" path="res://scenes/goal.tscn" id="4_goal"]
[ext_resource type="PackedScene" path="res://scenes/stone_lantern.tscn" id="5_lantern"]
[ext_resource type="PackedScene" path="res://scenes/temple_backdrop.tscn" id="6_backdrop"]
[ext_resource type="PackedScene" path="res://scenes/hud.tscn" id="7_hud"]
[ext_resource type="Resource" path="res://resources/chapter_4.tres" id="8_chapter"]
[ext_resource type="PackedScene" path="res://scenes/samurai.tscn" id="11_samurai"]
[ext_resource type="PackedScene" path="res://scenes/archer.tscn" id="12_archer"]
[ext_resource type="Script" path="res://scripts/shake_camera.gd" id="13_camera"]
[ext_resource type="PackedScene" path="res://scenes/rope_ninja.tscn" id="14_ninja"]
[ext_resource type="PackedScene" path="res://scenes/temple_monk.tscn" id="16_monk"]
[ext_resource type="PackedScene" path="res://scenes/spikes.tscn" id="17_spikes"]
[ext_resource type="PackedScene" path="res://scenes/crate.tscn" id="18_crate"]
'''
LOG_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/swinging_log.tscn" id="19_log"]
'''
CRUMBLE_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/crumbling_floor.tscn" id="20_crumble"]
'''
FALSE_WALL_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/false_wall.tscn" id="21_false_wall"]
'''
SECRET_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/secret_heart.tscn" id="22_secret_heart"]
'''
TREE_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/hook_tree.tscn" id="23_tree"]
'''
RING_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/hook_ring.tscn" id="24_ring"]
'''
TORII_RESOURCE = '''[ext_resource type="Texture2D" path="res://assets/sprites/torii.png" id="25_torii"]
'''
SCENES = {"samurai": "11_samurai", "archer": "12_archer", "monk": "16_monk", "lantern": "5_lantern", "crate": "18_crate"}
TOP_Y = 140
BOTTOM_Y = 900
KILL_Y = 1000
RAVINE_SHADE = "Color(0.13, 0.1, 0.14, 0.94)"
CAVE_SHADE = "Color(0.06, 0.05, 0.07, 0.97)"
# Levels with tunnels reach further down: the camera and the kill line go below the cave floor.
DEEP_BOTTOM = 1200
DEEP_KILL = 1300
# The torii art is 48px tall, drawn at 2x and centred: this far above the floor its posts stand on.
TORII_HALF_HEIGHT = 48
# Gates up the approach are shaded a little, so they read as scenery set back from the path, not as the goal's gate.
TORII_SHADE = "Color(0.74, 0.7, 0.78, 1)"


def num(v):
    return ("%d" % v) if float(v).is_integer() else ("%g" % v)


def vec(x, y):
    return "Vector2(%s, %s)" % (num(x), num(y))


def level(spec):
    header = HEADER + (LOG_RESOURCE if "logs" in spec else "") + (CRUMBLE_RESOURCE if "crumbles" in spec else "") \
        + (FALSE_WALL_RESOURCE if "secret" in spec or "gate_wall" in spec else "") \
        + (SECRET_RESOURCE if "secret" in spec else "") + (TREE_RESOURCE if "trees" in spec else "") \
        + (RING_RESOURCE if "rings" in spec else "") + (TORII_RESOURCE if "gates" in spec else "")
    out = [header % (header.count("[ext_resource") + 1)]
    kill = spec.get("kill", KILL_Y)
    out.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1_level")\nkill_y = %s.0\nchapter = ExtResource("8_chapter")\nlevel_title = "%s"\n' % (spec["root"], kill, spec["title"]))
    out.append('[node name="Backdrop" parent="." instance=ExtResource("6_backdrop")]\nposition = Vector2(0, 200)\ntint = Color(%s, %s, %s, 1)\n' % spec["tint"])
    for ravine in spec.get("ravines", []):
        # The drop below a gap, from its floors' height (the temple grounds' floor unless given) down to the kill line.
        name, left, right = ravine[:3]
        top = ravine[3] if len(ravine) > 3 else FLOOR
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, top, right, kill, RAVINE_SHADE))
    for name, left, right, top, bottom in spec.get("caves", []):
        # The dark of a tunnel inside the mountain, behind its walls and floor.
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, top, right, bottom, CAVE_SHADE))
    out.append('[node name="SpawnPoint" type="Marker2D" parent="."]\nposition = %s\n' % vec(*spec["spawn"]))
    tops, spans, bottoms = {}, {}, {}
    for p in spec["platforms"]:
        name, left, right, top, bottom = p[:5]
        tops[name] = top
        bottoms[name] = bottom
        spans[name] = (left, right)
    for name, x, on in spec.get("gates", []):
        # Red gates up the approach: scenery behind everything else, their posts standing on the floor.
        left, right = spans[on]
        assert left < x < right, (name, on)
        out.append('[node name="%s" type="Sprite2D" parent="."]\nself_modulate = %s\nposition = %s\nscale = Vector2(2, 2)\ntexture = ExtResource("25_torii")\n' % (name, TORII_SHADE, vec(x, tops[on] - TORII_HALF_HEIGHT)))
    for p in spec["platforms"]:
        name, left, right, top, bottom, style = p[:6]
        w, h = right - left, bottom - top
        lines = ['[node name="%s" parent="." instance=ExtResource("3_platform")]' % name,
                 "position = %s" % vec(left + w / 2, top + h / 2), "size = %s" % vec(w, h)]
        if style:
            lines.append("style = %d" % style)
        if len(p) > 6:
            lines.append("tile_offset = %s" % vec(*p[6]))
        out.append("\n".join(lines) + "\n")
    for crumble in spec.get("crumbles", []):
        name, left, right = crumble[:3]
        top = crumble[3] if len(crumble) > 3 else FLOOR
        out.append('[node name="%s" parent="." instance=ExtResource("20_crumble")]\nposition = %s\nwidth = %s.0\n' % (name, vec((left + right) / 2, top + 8), right - left))
    for tree in spec.get("trees", []):
        # A hook tree's origin is its trunk's foot, on the floor's top.
        name, x, on, trunk_height, canopy_width, branch_side = tree[:6]
        left, right = spans[on]
        assert left < x < right, (name, on)
        lines = ['[node name="%s" parent="." instance=ExtResource("23_tree")]' % name, "position = %s" % vec(x, tops[on]),
                 "trunk_height = %s.0" % trunk_height, "canopy_width = %s.0" % canopy_width, "branch_side = %d" % branch_side]
        if len(tree) > 6:
            lines.append("branch_reach = %s.0" % tree[6])
        out.append("\n".join(lines) + "\n")
    for name, x, y, stalk_on in spec.get("rings", []):
        # A ring on a stalk standing on a floor, or (without one) bolted in place, such as into a cave roof.
        lines = ['[node name="%s" parent="." instance=ExtResource("24_ring")]' % name, "position = %s" % vec(x, y)]
        if stalk_on:
            left, right = spans[stalk_on]
            assert left < x < right and y < tops[stalk_on], (name, stalk_on)
            lines.append("stalk_height = %s.0" % (tops[stalk_on] - y))
        out.append("\n".join(lines) + "\n")
    for kind, name, x, on in spec["things"]:
        top = tops[on]
        left, right = spans[on]
        assert left < x < right, (name, on)
        if kind == "ninja":
            out.append('[node name="%s" parent="." instance=ExtResource("14_ninja")]\nposition = %s\n' % (name, vec(x, top - 16 - ROPE)))
            continue
        y = top - 16 if kind in ("samurai", "archer", "monk") else top
        out.append('[node name="%s" parent="." instance=ExtResource("%s")]\nposition = %s\n' % (name, SCENES[kind], vec(x, y)))
    for name, x, on, width in spec.get("spikes", []):
        left, right = spans[on]
        assert left < x - width / 2 and x + width / 2 < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("17_spikes")]\nposition = %s\nwidth = %s.0\n' % (name, vec(x, tops[on]), width))
    for log in spec.get("logs", []):
        name, x, ceiling, swing, phase = log[:5]
        # Hung from a walkway's or slab's underside so its hitbox swings through the middle of a player standing on the
        # floor below (the temple grounds' floor, or the named floor).
        floor_top = tops[log[5]] if len(log) > 5 else FLOOR
        anchor_y = bottoms[ceiling]
        rope = floor_top - 16 + 6 - anchor_y
        lines = ['[node name="%s" parent="." instance=ExtResource("19_log")]' % name, "position = %s" % vec(x, anchor_y),
                 "rope_length = %s.0" % rope, "swing_degrees = %s.0" % swing]
        if phase:
            lines.append("phase = %s" % phase)
        out.append("\n".join(lines) + "\n")
    if "secret" in spec:
        name, left, right, top, bottom, offset = spec["secret"]["wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_false_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), STONE, vec(*offset)))
        out.append('[node name="SecretHeart" parent="." instance=ExtResource("22_secret_heart")]\nposition = %s\n' % vec(*spec["secret"]["heart"]))
    if "gate_wall" in spec:
        # A hidden gate: a cracked false wall (the hint) over the chamber; the Goal comes after it, so it is drawn over
        # the chamber's dark inside but under the wall's face until Hopmaru steps in.
        name, left, right, top, bottom, offset = spec["gate_wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_false_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\ncracked = true\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), STONE, vec(*offset)))
    gx, on = spec["goal"]
    out.append('[node name="Goal" parent="." instance=ExtResource("4_goal")]\nposition = %s\n' % vec(gx, tops[on] - 56))
    out.append('[node name="Player" parent="." instance=ExtResource("2_player")]\n')
    out.append('[node name="Camera2D" type="Camera2D" parent="Player"]\nzoom = Vector2(1.5, 1.5)\nlimit_left = -40\nlimit_top = %d\nlimit_right = %d\nlimit_bottom = %d\nposition_smoothing_enabled = true\nscript = ExtResource("13_camera")\n' % (spec.get("top", TOP_Y), spec["width"] + 40, spec.get("bottom", BOTTOM_Y)))
    out.append('[node name="HUD" parent="." instance=ExtResource("7_hud")]\n')
    return "\n".join(out)


WALL_L = ("WallLeft", -40, 0, -100, KILL_Y, STONE)


def wall_r(x):
    return ("WallRight", x, x + 40, -100, KILL_Y, STONE)


# The outer walls of a level that reaches down into the tunnels.
WALL_L_DEEP = ("WallLeft", -40, 0, -100, DEEP_KILL, STONE)


def wall_r_deep(x):
    return ("WallRight", x, x + 40, -100, DEEP_KILL, STONE)


def floor(name, left, right):
    return (name, left, right, FLOOR, KILL_Y, STONE)


def step(name, left, right, top):
    """Stone steps, terraces and ledges: solid down to the kill line, their top wherever the slope puts it."""
    return (name, left, right, top, KILL_Y, STONE)


def walkway(name, left, right, top=STAGE):
    """A lacquered wooden walkway or deck, 32px thick (the great stage's deck unless given another height)."""
    return (name, left, right, top, top + 32, TEMPLE)


def ground(name, left, right, top=FLOOR):
    """Stone ground (or a cliff, with a higher top) solid down past a deep level's kill line."""
    return (name, left, right, top, DEEP_KILL, STONE)


def slab(name, left, right):
    """The temple grounds' floor as a slab over a tunnel."""
    return (name, left, right, FLOOR, SLAB_BOTTOM, STONE)


def cave(name, left, right):
    return (name, left, right, CAVE_FLOOR, DEEP_KILL, CAVE)


# Trees are (name, trunk x, floor, trunk height, canopy width, branch side[, branch reach]). A tree's hook point hangs
# 120px (or the branch reach) out to its branch side and 40px under its canopy top; standing on its canopy, Down + I
# hooks a foe below. Every canopy has a floor beside it, a hop below it, to climb on from.
LEVELS = {
  # Up the stone steps under red gates to a veranda, a hop onto a maple over a samurai at the edge of the gap, then two
  # maples' long branches to swing across it (a far veranda gives the far maple a perch too); up to an overlook, onto
  # the canopy above the first monk, through the courtyard and up the last steps to the stage, where the gate stands
  # guarded.
  "level_4_1.tscn": {
    "root": "TempleApproach", "title": "Temple Approach", "tint": ("1", "0.97", "0.92"), "spawn": (100, 720),
    "width": 5500,
    "platforms": [WALL_L, floor("FloorA", 0, 1200),
      step("StepA", 1200, 1340, 710), step("StepB", 1340, 1480, 660), step("StepC", 1480, 1620, 610),
      step("StepD", 1620, 1760, 560),
      # The veranda runs on from the top step over the terrace, ending a hop short of the near maple's canopy.
      walkway("Veranda", 1760, 2050, 560), step("Terrace", 1760, 2200, 700),
      # The far veranda hangs over FloorB a hop below the far maple's canopy; a hop up from the step beyond reaches it.
      step("FloorB", 2720, 3120, 700), walkway("VerandaFar", 2860, 3060, 580), step("StepFar", 3120, 3300, 640),
      step("Overlook", 3300, 3600, 600),
      floor("Courtyard", 3600, 4400),
      step("StepF", 4400, 4540, 700), step("StepG", 4540, 4680, 640), step("StepH", 4680, 4820, 580),
      walkway("Stage", 4820, 5500), step("StageBase", 4820, 5500, STAGE + 32),
      wall_r(5500)],
    "ravines": [("Ravine", 2200, 2720, 700)],
    "gates": [("ToriiLower", 420, "FloorA"), ("ToriiUpper", 1690, "StepD")],
    # The gap is 520px, too wide for a dash jump and its air dash (they clear about 444px): the near maple's point is
    # 140px out from the terrace's edge, the far maple's 240px on from it, and 140px short of the far floor.
    "trees": [("TreeNear", 2180, "Terrace", 200, 160, 1, 160), ("TreeFar", 2740, "FloorB", 200, 160, -1, 160),
      ("TreeCourtyard", 3720, "Courtyard", 200, 200, 1)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternOverlook", 3420, "Overlook"),
      ("lantern", "LanternEnd", 5470, "Stage"),
      ("samurai", "SamuraiFloorA", 640, "FloorA"),
      ("ninja", "NinjaFloorA", 1000, "FloorA"),
      ("archer", "ArcherVeranda", 1910, "Veranda"),
      ("samurai", "SamuraiTerrace", 2090, "Terrace"),
      ("samurai", "SamuraiFloorB", 2830, "FloorB"),
      ("monk", "MonkCourtyard", 3720, "Courtyard"),
      ("ninja", "NinjaCourtyard", 4100, "Courtyard"),
      ("samurai", "SamuraiGate", 5000, "Stage"), ("monk", "MonkGate", 5180, "Stage"),
      ("archer", "ArcherGate", 5340, "Stage")],
    "goal": (5420, "Stage"),
  },
}

for fname, spec in LEVELS.items():
    open("%s/scenes/levels/%s" % (ROOT, fname), "w").write(level(spec))
print("wrote", len(LEVELS))
