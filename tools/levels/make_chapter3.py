# ABOUTME: Writes chapter 3's level scenes (bamboo forest: mossy floors, canopy walkways, bending bamboo, rope ninjas)
# ABOUTME: from compact specs. Run from the project root: python3 tools/levels/make_chapter3.py (then reimport in Godot).
import sys
import os
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
STONE, MOSS, BAMBOO, WOOD = 2, 3, 4, 1
FLOOR, CANOPY = 760, 480
ROPE = 170          # rope ninja rope_length: the bottom of his swing is a standing ninja's height over the floor
HEADER = '''[gd_scene load_steps=%d format=3]

[ext_resource type="Script" path="res://scripts/level.gd" id="1_level"]
[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="2_player"]
[ext_resource type="PackedScene" path="res://scenes/platform.tscn" id="3_platform"]
[ext_resource type="PackedScene" path="res://scenes/goal.tscn" id="4_goal"]
[ext_resource type="PackedScene" path="res://scenes/stone_lantern.tscn" id="5_lantern"]
[ext_resource type="PackedScene" path="res://scenes/bamboo_backdrop.tscn" id="6_backdrop"]
[ext_resource type="PackedScene" path="res://scenes/hud.tscn" id="7_hud"]
[ext_resource type="Resource" path="res://resources/chapter_3.tres" id="8_chapter"]
[ext_resource type="PackedScene" path="res://scenes/samurai.tscn" id="11_samurai"]
[ext_resource type="PackedScene" path="res://scenes/archer.tscn" id="12_archer"]
[ext_resource type="Script" path="res://scripts/shake_camera.gd" id="13_camera"]
[ext_resource type="PackedScene" path="res://scenes/rope_ninja.tscn" id="14_ninja"]
[ext_resource type="PackedScene" path="res://scenes/bending_bamboo.tscn" id="15_bamboo"]
[ext_resource type="PackedScene" path="res://scenes/spikes.tscn" id="17_spikes"]
[ext_resource type="PackedScene" path="res://scenes/crate.tscn" id="18_crate"]
'''
SECRET_RESOURCES = '''[ext_resource type="PackedScene" path="res://scenes/false_wall.tscn" id="21_false_wall"]
[ext_resource type="PackedScene" path="res://scenes/secret_heart.tscn" id="22_secret_heart"]
'''
SCENES = {"samurai": "11_samurai", "archer": "12_archer", "lantern": "5_lantern", "crate": "18_crate"}
TOP_Y = 140
BOTTOM_Y = 900
KILL_Y = 1000
RAVINE_SHADE = "Color(0.1, 0.17, 0.13, 0.94)"


def num(v):
    return ("%d" % v) if float(v).is_integer() else ("%g" % v)


def vec(x, y):
    return "Vector2(%s, %s)" % (num(x), num(y))


def level(spec):
    header = HEADER + (SECRET_RESOURCES if "secret" in spec else "")
    out = [header % (header.count("[ext_resource") + 1)]
    out.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1_level")\nkill_y = %s.0\nchapter = ExtResource("8_chapter")\nlevel_title = "%s"\n' % (spec["root"], KILL_Y, spec["title"]))
    out.append('[node name="Backdrop" parent="." instance=ExtResource("6_backdrop")]\nposition = Vector2(0, 200)\ntint = Color(%s, %s, %s, 1)\n' % spec["tint"])
    for name, left, right in spec.get("ravines", []):
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, FLOOR, right, KILL_Y, RAVINE_SHADE))
    out.append('[node name="SpawnPoint" type="Marker2D" parent="."]\nposition = %s\n' % vec(*spec["spawn"]))
    tops, spans = {}, {}
    for p in spec["platforms"]:
        name, left, right, top, bottom, style = p[:6]
        tops[name] = top
        spans[name] = (left, right)
        w, h = right - left, bottom - top
        lines = ['[node name="%s" parent="." instance=ExtResource("3_platform")]' % name,
                 "position = %s" % vec(left + w / 2, top + h / 2), "size = %s" % vec(w, h)]
        if style:
            lines.append("style = %d" % style)
        if len(p) > 6:
            lines.append("tile_offset = %s" % vec(*p[6]))
        out.append("\n".join(lines) + "\n")
    for name, left, right, top, travel, speed, pause in spec.get("rafts", []):
        tops[name] = top
        spans[name] = (left, right)
        out.append('[node name="%s" parent="." instance=ExtResource("3_platform")]\nposition = %s\nsize = %s\nstyle = %d\ntravel = %s\ntravel_speed = %s.0\nend_pause = %s\n' % (
            name, vec((left + right) / 2, top + 16), vec(right - left, 32), BAMBOO, vec(*travel), speed, pause))
    for name, x, on, height in spec.get("bamboos", []):
        left, right = spans[on]
        assert left < x < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("15_bamboo")]\nposition = %s\nheight = %s.0\n' % (name, vec(x, tops[on]), height))
    for kind, name, x, on in spec["things"]:
        top = tops[on]
        left, right = spans[on]
        assert left < x < right, (name, on)
        if kind == "ninja":
            out.append('[node name="%s" parent="." instance=ExtResource("14_ninja")]\nposition = %s\n' % (name, vec(x, top - 16 - ROPE)))
            continue
        y = top - 16 if kind in ("samurai", "archer") else top
        out.append('[node name="%s" parent="." instance=ExtResource("%s")]\nposition = %s\n' % (name, SCENES[kind], vec(x, y)))
    for name, x, on, width in spec.get("spikes", []):
        left, right = spans[on]
        assert left < x - width / 2 and x + width / 2 < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("17_spikes")]\nposition = %s\nwidth = %s.0\n' % (name, vec(x, tops[on]), width))
    if "secret" in spec:
        name, left, right, top, bottom, offset = spec["secret"]["wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_false_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), MOSS, vec(*offset)))
        out.append('[node name="SecretHeart" parent="." instance=ExtResource("22_secret_heart")]\nposition = %s\n' % vec(*spec["secret"]["heart"]))
    gx, on = spec["goal"]
    out.append('[node name="Goal" parent="." instance=ExtResource("4_goal")]\nposition = %s\n' % vec(gx, tops[on] - 56))
    out.append('[node name="Player" parent="." instance=ExtResource("2_player")]\n')
    out.append('[node name="Camera2D" type="Camera2D" parent="Player"]\nzoom = Vector2(1.5, 1.5)\nlimit_left = -40\nlimit_top = %d\nlimit_right = %d\nlimit_bottom = %d\nposition_smoothing_enabled = true\nscript = ExtResource("13_camera")\n' % (TOP_Y, spec["width"] + 40, BOTTOM_Y))
    out.append('[node name="HUD" parent="." instance=ExtResource("7_hud")]\n')
    return "\n".join(out)


WALL_L = ("WallLeft", -40, 0, -100, KILL_Y, STONE)


def wall_r(x):
    return ("WallRight", x, x + 40, -100, KILL_Y, STONE)


def floor(name, left, right):
    return (name, left, right, FLOOR, KILL_Y, MOSS)


def canopy(name, left, right):
    return (name, left, right, CANOPY, CANOPY + 32, BAMBOO)


# A bending bamboo stands 60px short of its canopy's left end, 80px tall (a jump up onto it); its fling tops out
# 260px above its top, 60px over the canopy, so steering right once above the canopy lands on it.
LEVELS = {
  # The first rope ninja alone over open ground, then a bamboo up to a walkway over a ravine.
  "level_3_1.tscn": {
    "root": "BambooPath", "title": "Bamboo Path", "tint": ("0.84", "0.86", "0.84"), "spawn": (100, 720),
    "width": 3900,
    "platforms": [WALL_L, floor("FloorA", 0, 2200), canopy("CanopyA", 2160, 2900), floor("FloorB", 2900, 3900),
      wall_r(3900)],
    "ravines": [("Ravine", 2200, 2900)],
    "bamboos": [("BambooA", 2100, "FloorA", 80)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternEnd", 3860, "FloorB"),
      ("samurai", "SamuraiFloorA", 640, "FloorA"),
      ("ninja", "NinjaFloorA", 1500, "FloorA"),
      ("archer", "ArcherCanopyA", 2700, "CanopyA"),
      ("ninja", "NinjaFloorB", 3300, "FloorB")],
    "goal": (3800, "FloorB"),
  },
  # Two bamboos in a row: up to a walkway with a ninja swinging over it, down to an island, up again.
  "level_3_2.tscn": {
    "root": "SpringingStalks", "title": "Springing Stalks", "tint": ("0.88", "0.9", "0.86"), "spawn": (260, 720),
    "width": 3700,
    "platforms": [WALL_L, floor("FloorA", 0, 900),
      # A mossy bank at the very start, its lower part a false wall hiding the secret heart's chamber.
      ("BankTop", 0, 160, 640, 696, MOSS),
      canopy("CanopyA", 900, 1500), floor("Island", 1560, 1900), canopy("CanopyB", 1900, 2600),
      floor("FloorB", 2600, 3700), wall_r(3700)],
    "ravines": [("RavineA", 900, 1560), ("RavineB", 1900, 2600)],
    "bamboos": [("BambooA", 840, "FloorA", 80), ("BambooB", 1840, "Island", 80)],
    "things": [("lantern", "LanternStart", 400, "FloorA"), ("lantern", "LanternEnd", 3660, "FloorB"),
      ("samurai", "SamuraiFloorA", 560, "FloorA"),
      ("ninja", "NinjaCanopyA", 1250, "CanopyA"),
      ("archer", "ArcherCanopyB", 2400, "CanopyB"),
      ("samurai", "SamuraiFloorB", 2850, "FloorB"),
      ("ninja", "NinjaFloorB", 3300, "FloorB")],
    "secret": {"wall": ("SecretBank", 0, 160, 696, 760, (0, 56)), "heart": (60, 734)},
    "goal": (3600, "FloorB"),
  },
  # A long walkway with a samurai and a ninja, spikes on the floor below, and a third bamboo to the last walkway.
  "level_3_3.tscn": {
    "root": "CanopyWalk", "title": "Canopy Walk", "tint": ("0.92", "0.93", "0.88"), "spawn": (100, 720),
    "width": 4800,
    "platforms": [WALL_L, floor("FloorA", 0, 1000), canopy("CanopyA", 1000, 2000), floor("FloorB", 2040, 3200),
      canopy("CanopyC", 3200, 4000), floor("FloorC", 4000, 4800), wall_r(4800)],
    "ravines": [("RavineA", 1000, 2040), ("RavineC", 3200, 4000)],
    "bamboos": [("BambooA", 940, "FloorA", 80), ("BambooC", 3140, "FloorB", 80)],
    "spikes": [("SpikesFloorB", 2400, "FloorB", 64)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternEnd", 4760, "FloorC"),
      ("ninja", "NinjaFloorA", 600, "FloorA"),
      ("samurai", "SamuraiCanopyA", 1300, "CanopyA"),
      ("ninja", "NinjaCanopyA", 1750, "CanopyA"),
      ("archer", "ArcherFloorB", 2900, "FloorB"),
      ("ninja", "NinjaCanopyC", 3700, "CanopyC"),
      ("samurai", "SamuraiFloorC", 4400, "FloorC")],
    "goal": (4700, "FloorC"),
  },
  # Everything together: a raft over the ravine, a bamboo to a guarded walkway, and ninjas on floor and walkway.
  "level_3_4.tscn": {
    "root": "MistyRavine", "title": "Misty Ravine", "tint": ("0.96", "0.97", "0.92"), "spawn": (100, 720),
    "width": 4800,
    "platforms": [WALL_L, floor("FloorA", 0, 1000), floor("FloorB", 1760, 2800), canopy("CanopyB", 2760, 3500),
      floor("FloorC", 3540, 4800), wall_r(4800)],
    "ravines": [("RavineA", 1000, 1760), ("RavineC", 2800, 3540)],
    "rafts": [("RaftA", 1000, 1160, FLOOR, (580, 0), 120, 0.8)],
    "bamboos": [("BambooB", 2700, "FloorB", 80)],
    "spikes": [("SpikesFloorA", 300, "FloorA", 64), ("SpikesFloorB", 2400, "FloorB", 64)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternEnd", 4760, "FloorC"),
      ("samurai", "SamuraiFloorA", 500, "FloorA"),
      ("ninja", "NinjaFloorB", 2100, "FloorB"),
      ("archer", "ArcherCanopyB", 2950, "CanopyB"),
      ("ninja", "NinjaCanopyB", 3300, "CanopyB"),
      ("samurai", "SamuraiFloorC", 3900, "FloorC"),
      ("ninja", "NinjaFloorC", 4300, "FloorC")],
    "goal": (4700, "FloorC"),
  },
}

for fname, spec in LEVELS.items():
    open("%s/scenes/levels/%s" % (ROOT, fname), "w").write(level(spec))
print("wrote", len(LEVELS))
