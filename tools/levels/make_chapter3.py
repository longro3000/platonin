# ABOUTME: Writes chapter 3's level scenes (bamboo forest: mossy floors, canopy walkways, bending bamboo, rope ninjas,
# ABOUTME: root caves and high ground) from compact specs. Run from the project root: python3 tools/levels/make_chapter3.py (then reimport in Godot).
import sys
import os
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
STONE, MOSS, BAMBOO, WOOD, CAVE = 2, 3, 4, 1, 5
FLOOR, CANOPY = 760, 480
# Root caves under the forest floor: the floor above them is a slab down to SLAB_BOTTOM, their floor is at CAVE_FLOOR
# (280px down, so a bending bamboo in the cave flings up through a sinkhole onto the forest floor beside it).
SLAB_BOTTOM, CAVE_FLOOR = 800, 1040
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
LOG_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/swinging_log.tscn" id="19_log"]
'''
CRUMBLE_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/crumbling_floor.tscn" id="20_crumble"]
'''
BREAKABLE_WALL_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/breakable_wall.tscn" id="21_breakable_wall"]
'''
SECRET_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/secret_heart.tscn" id="22_secret_heart"]
'''
SCENES = {"samurai": "11_samurai", "archer": "12_archer", "lantern": "5_lantern", "crate": "18_crate"}
TOP_Y = 140
BOTTOM_Y = 900
KILL_Y = 1000
RAVINE_SHADE = "Color(0.1, 0.17, 0.13, 0.94)"
CAVE_SHADE = "Color(0.06, 0.05, 0.07, 0.97)"
# Levels with root caves reach further down: the camera and the kill line go below the cave floor.
DEEP_BOTTOM = 1200
DEEP_KILL = 1300


def num(v):
    return ("%d" % v) if float(v).is_integer() else ("%g" % v)


def vec(x, y):
    return "Vector2(%s, %s)" % (num(x), num(y))


def level(spec):
    header = HEADER + (LOG_RESOURCE if "logs" in spec else "") + (CRUMBLE_RESOURCE if "crumbles" in spec else "") \
        + (BREAKABLE_WALL_RESOURCE if "secret" in spec or "gate_wall" in spec else "") \
        + (SECRET_RESOURCE if "secret" in spec else "")
    out = [header % (header.count("[ext_resource") + 1)]
    kill = spec.get("kill", KILL_Y)
    out.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1_level")\nkill_y = %s.0\nchapter = ExtResource("8_chapter")\nlevel_title = "%s"\n' % (spec["root"], kill, spec["title"]))
    out.append('[node name="Backdrop" parent="." instance=ExtResource("6_backdrop")]\nposition = Vector2(0, 200)\ntint = Color(%s, %s, %s, 1)\n' % spec["tint"])
    for name, left, right in spec.get("ravines", []):
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, FLOOR, right, kill, RAVINE_SHADE))
    for name, left, right, top, bottom in spec.get("caves", []):
        # The dark of a root cave, behind its walls and floor.
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, top, right, bottom, CAVE_SHADE))
    out.append('[node name="SpawnPoint" type="Marker2D" parent="."]\nposition = %s\n' % vec(*spec["spawn"]))
    tops, spans, bottoms = {}, {}, {}
    for p in spec["platforms"]:
        name, left, right, top, bottom, style = p[:6]
        tops[name] = top
        bottoms[name] = bottom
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
    for crumble in spec.get("crumbles", []):
        name, left, right = crumble[:3]
        top = crumble[3] if len(crumble) > 3 else FLOOR
        out.append('[node name="%s" parent="." instance=ExtResource("20_crumble")]\nposition = %s\nwidth = %s.0\n' % (name, vec((left + right) / 2, top + 8), right - left))
    for name, x, on, height in spec.get("bamboos", []):
        left, right = spans[on]
        assert left < x < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("15_bamboo")]\nposition = %s\nheight = %s.0\n' % (name, vec(x, tops[on]), height))
    # Breakable walls come before every foe in the tree, so an opened wall's dark inside is drawn under a foe who
    # follows Hopmaru into its chamber.
    if "secret" in spec:
        name, left, right, top, bottom, offset = spec["secret"]["wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_breakable_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\nhides = &"secret"\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), MOSS, vec(*offset)))
        out.append('[node name="SecretHeart" parent="." instance=ExtResource("22_secret_heart")]\nposition = %s\n' % vec(*spec["secret"]["heart"]))
    if "gate_wall" in spec:
        # A hidden gate: a breakable wall over the chamber; the Goal comes after it, so it is drawn over the chamber's
        # dark inside but under the wall's face until Hopmaru breaks it.
        name, left, right, top, bottom, offset = spec["gate_wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_breakable_wall")]\nposition = %s\nsize = %s\nstyle = %d\ntile_offset = %s\nhides = &"gate"\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), MOSS, vec(*offset)))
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
    for log in spec.get("logs", []):
        name, x, ceiling, swing, phase = log[:5]
        # Hung from a walkway's or slab's underside so its hitbox swings through the middle of a player standing on the
        # floor below (the forest floor, or the named floor).
        floor_top = tops[log[5]] if len(log) > 5 else FLOOR
        anchor_y = bottoms[ceiling]
        rope = floor_top - 16 + 6 - anchor_y
        lines = ['[node name="%s" parent="." instance=ExtResource("19_log")]' % name, "position = %s" % vec(x, anchor_y),
                 "rope_length = %s.0" % rope, "swing_degrees = %s.0" % swing]
        if phase:
            lines.append("phase = %s" % phase)
        out.append("\n".join(lines) + "\n")
    gx, on = spec["goal"]
    out.append('[node name="Goal" parent="." instance=ExtResource("4_goal")]\nposition = %s\n' % vec(gx, tops[on] - 56))
    out.append('[node name="Player" parent="." instance=ExtResource("2_player")]\n')
    out.append('[node name="Camera2D" type="Camera2D" parent="Player"]\nzoom = Vector2(1.5, 1.5)\nlimit_left = -40\nlimit_top = %d\nlimit_right = %d\nlimit_bottom = %d\nposition_smoothing_enabled = true\nscript = ExtResource("13_camera")\n' % (spec.get("top", TOP_Y), spec["width"] + 40, spec.get("bottom", BOTTOM_Y)))
    out.append('[node name="HUD" parent="." instance=ExtResource("7_hud")]\n')
    return "\n".join(out)


WALL_L = ("WallLeft", -40, 0, -100, KILL_Y, STONE)


def wall_r(x):
    return ("WallRight", x, x + 40, -100, KILL_Y, STONE)


# The outer walls of a level that reaches down into root caves.
WALL_L_DEEP = ("WallLeft", -40, 0, -100, DEEP_KILL, STONE)


def wall_r_deep(x):
    return ("WallRight", x, x + 40, -100, DEEP_KILL, STONE)


def floor(name, left, right):
    return (name, left, right, FLOOR, KILL_Y, MOSS)


def canopy(name, left, right):
    return (name, left, right, CANOPY, CANOPY + 32, BAMBOO)


def ground(name, left, right, top=FLOOR):
    """Moss ground (or a cliff, with a higher top) solid down past a deep level's kill line."""
    return (name, left, right, top, DEEP_KILL, MOSS)


def slab(name, left, right):
    """The forest floor as a slab over a root cave."""
    return (name, left, right, FLOOR, SLAB_BOTTOM, MOSS)


def cave(name, left, right):
    return (name, left, right, CAVE_FLOOR, DEEP_KILL, CAVE)


# A bending bamboo stands 60px short of its canopy's left end, 80px tall (a jump up onto it); its fling tops out
# 260px above its top, 60px over the canopy, so steering right once above the canopy lands on it.
LEVELS = {
  # A log under a walkway, the first rope ninja, a bamboo up over the ravine; the gate hides in the mossy bank the
  # walkway drops onto: on past the far foes, then back to the cracked face.
  "level_3_1.tscn": {
    "root": "BambooPath", "title": "Bamboo Path", "tint": ("0.84", "0.86", "0.84"), "spawn": (100, 720),
    "width": 4600,
    "platforms": [WALL_L, floor("FloorA", 0, 2200), canopy("CanopyLog", 950, 1250), canopy("CanopyA", 2160, 2900),
      floor("FloorB", 2900, 4600),
      # The bank: its top under the walkway's end, and the gate's chamber in its foot (2920..3100, 640..760).
      ("BankTop", 2900, 3100, 600, 640, MOSS), ("BankBack", 2900, 2920, 640, 760, MOSS),
      wall_r(4600)],
    "ravines": [("Ravine", 2200, 2900)],
    "bamboos": [("BambooA", 2100, "FloorA", 80)],
    "spikes": [("SpikesFloorA", 300, "FloorA", 64)],
    "logs": [("LogFloorA", 1100, "CanopyLog", 40, 0)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternGate", 3160, "FloorB"),
      ("lantern", "LanternEnd", 4560, "FloorB"),
      ("samurai", "SamuraiFloorA", 560, "FloorA"),
      ("ninja", "NinjaFloorA", 1700, "FloorA"),
      ("archer", "ArcherCanopyA", 2700, "CanopyA"),
      ("samurai", "SamuraiGate", 3300, "FloorB"), ("archer", "ArcherGate", 3440, "FloorB"),
      ("ninja", "NinjaFloorB", 3800, "FloorB"),
      ("samurai", "SamuraiFloorB", 4250, "FloorB")],
    "gate_wall": ("GateBank", 2920, 3100, 640, 760, (20, 40)),
    "goal": (3000, "FloorB"),
  },
  # Two bamboos in a row: up to a walkway with a ninja swinging over it, down to an island, up again; crumbling planks
  # over a ravine, a log under a walkway, and a third bamboo up to the gate's guarded walkway.
  "level_3_2.tscn": {
    "root": "SpringingStalks", "title": "Springing Stalks", "tint": ("0.88", "0.9", "0.86"), "spawn": (260, 720),
    "width": 5000,
    "platforms": [WALL_L, floor("FloorA", 0, 900),
      # A mossy bank at the very start, its lower part a breakable wall hiding the secret heart's chamber.
      ("BankTop", 0, 160, 640, 696, MOSS),
      canopy("CanopyA", 900, 1500), floor("Island", 1560, 1900), canopy("CanopyB", 1900, 2600),
      floor("FloorB", 2600, 2900), floor("FloorC", 3140, 5000), canopy("CanopyLog", 3300, 3600),
      canopy("CanopyC", 4300, 5000), wall_r(5000)],
    "ravines": [("RavineA", 900, 1560), ("RavineB", 1900, 2600), ("RavineC", 2900, 3140)],
    "bamboos": [("BambooA", 840, "FloorA", 80), ("BambooB", 1840, "Island", 80), ("BambooC", 4240, "FloorC", 80)],
    "crumbles": [("CrumbleA", 2900, 3020), ("CrumbleB", 3020, 3140)],
    "logs": [("LogFloorC", 3450, "CanopyLog", 40, 0)],
    "things": [("lantern", "LanternStart", 400, "FloorA"), ("lantern", "LanternEnd", 4960, "CanopyC"),
      ("samurai", "SamuraiFloorA", 560, "FloorA"),
      ("ninja", "NinjaCanopyA", 1250, "CanopyA"),
      ("archer", "ArcherCanopyB", 2400, "CanopyB"),
      ("samurai", "SamuraiFloorC", 3850, "FloorC"),
      ("ninja", "NinjaFloorC", 4050, "FloorC"),
      ("samurai", "SamuraiGate", 4550, "CanopyC"), ("archer", "ArcherGate", 4750, "CanopyC")],
    "secret": {"wall": ("SecretBank", 0, 160, 696, 760, (0, 56)), "heart": (60, 734)},
    "goal": (4900, "CanopyC"),
  },
  # A long walkway with a samurai and a ninja, a log and spikes on the floor below, a third bamboo to the last
  # walkway, and the gate up on a mossy ledge at the end, guarded.
  "level_3_3.tscn": {
    "root": "CanopyWalk", "title": "Canopy Walk", "tint": ("0.92", "0.93", "0.88"), "spawn": (100, 720),
    "width": 5400,
    "platforms": [WALL_L, floor("FloorA", 0, 1000), canopy("CanopyA", 1000, 2000), floor("FloorB", 2040, 3200),
      canopy("CanopyLog", 2250, 2550), canopy("CanopyC", 3200, 4000), floor("FloorC", 4000, 5000),
      ("Ledge", 5000, 5400, 680, KILL_Y, MOSS), wall_r(5400)],
    "ravines": [("RavineA", 1000, 2040), ("RavineC", 3200, 4000)],
    "bamboos": [("BambooA", 940, "FloorA", 80), ("BambooC", 3140, "FloorB", 80)],
    "spikes": [("SpikesFloorB", 2750, "FloorB", 64)],
    "logs": [("LogFloorB", 2400, "CanopyLog", 40, 0)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternEnd", 5360, "Ledge"),
      ("ninja", "NinjaFloorA", 600, "FloorA"),
      ("samurai", "SamuraiCanopyA", 1300, "CanopyA"),
      ("ninja", "NinjaCanopyA", 1750, "CanopyA"),
      ("archer", "ArcherFloorB", 3000, "FloorB"),
      ("ninja", "NinjaCanopyC", 3700, "CanopyC"),
      ("samurai", "SamuraiFloorC", 4400, "FloorC"),
      ("samurai", "SamuraiGate", 5130, "Ledge"), ("archer", "ArcherGate", 5270, "Ledge")],
    "goal": (5340, "Ledge"),
  },
  # Everything together: a log, a raft over the ravine, a bamboo to a guarded walkway, ninjas on floor and walkway,
  # and a last bamboo up to a walkway that ends in a cliff, the gate hidden in its cracked face.
  "level_3_4.tscn": {
    "root": "MistyRavine", "title": "Misty Ravine", "tint": ("0.96", "0.97", "0.92"), "spawn": (100, 720),
    "width": 5800,
    "platforms": [WALL_L, floor("FloorA", 0, 1300), canopy("CanopyLog", 750, 1050), floor("FloorB", 2060, 3100),
      canopy("CanopyB", 3060, 3800), floor("FloorC", 3840, 5400), canopy("CanopyD", 5000, 5400),
      # The cliff: the gate's chamber at walkway height in its face (5400..5580, 380..480).
      ("CliffTop", 5400, 5800, 300, 380, MOSS), ("CliffFace", 5580, 5800, 380, 480, MOSS),
      ("CliffBase", 5400, 5800, 480, KILL_Y, MOSS),
      wall_r(5800)],
    "ravines": [("RavineA", 1300, 2060), ("RavineC", 3100, 3840)],
    "rafts": [("RaftA", 1300, 1460, FLOOR, (580, 0), 120, 0.8)],
    "bamboos": [("BambooB", 3000, "FloorB", 80), ("BambooD", 4940, "FloorC", 80)],
    "spikes": [("SpikesFloorA", 300, "FloorA", 64), ("SpikesFloorB", 2700, "FloorB", 64)],
    "logs": [("LogFloorA", 900, "CanopyLog", 40, 0)],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternGate", 5040, "CanopyD"),
      ("samurai", "SamuraiFloorA", 550, "FloorA"),
      ("ninja", "NinjaFloorB", 2400, "FloorB"),
      ("archer", "ArcherCanopyB", 3250, "CanopyB"),
      ("ninja", "NinjaCanopyB", 3600, "CanopyB"),
      ("samurai", "SamuraiFloorC", 4200, "FloorC"),
      ("ninja", "NinjaFloorC", 4600, "FloorC"),
      ("samurai", "SamuraiGate", 5120, "CanopyD"), ("archer", "ArcherGate", 5280, "CanopyD")],
    "gate_wall": ("GateCliff", 5400, 5580, 380, 480, (0, 80)),
    "goal": (5490, "CanopyD"),
  },
  # Under and over the forest: a sinkhole drops into a root cave (a log, a ninja), a bamboo flings back out, then
  # bamboos climb a walkway to a cliff; the gate hides in the cracked face of the crag at the cliff's end.
  "level_3_5.tscn": {
    "root": "RootHollow", "title": "Root Hollow", "tint": ("0.98", "0.98", "0.95"), "spawn": (100, 720),
    "width": 5600, "top": 20, "bottom": DEEP_BOTTOM, "kill": DEEP_KILL,
    "caves": [("Hollow", 1000, 2500, FLOOR, CAVE_FLOOR)],
    "platforms": [WALL_L_DEEP, ground("FloorA", 0, 1000), cave("CaveA", 1000, 2500), slab("SlabB", 1300, 2400),
      ground("FloorC", 2500, 3900), canopy("CanopyD", 3160, 3900), ground("Cliff", 3900, 5600, 260),
      # The crag: the gate's chamber in its face, at cliff-top height (5400..5580, 140..260).
      ("CragTop", 5400, 5600, 100, 140, MOSS), ("CragFace", 5580, 5600, 140, 260, MOSS),
      wall_r_deep(5600)],
    "bamboos": [("BambooCave", 2440, "CaveA", 80), ("BambooD", 3100, "FloorC", 80), ("BambooE", 3840, "CanopyD", 80)],
    "spikes": [("SpikesFloorA", 300, "FloorA", 64), ("SpikesCliff", 4700, "Cliff", 64)],
    "logs": [("LogCave", 1700, "SlabB", 40, 0, "CaveA")],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternCave", 1100, "CaveA"),
      ("lantern", "LanternGate", 5340, "Cliff"),
      ("samurai", "SamuraiFloorA", 520, "FloorA"),
      ("ninja", "NinjaFloorA", 800, "FloorA"),
      ("samurai", "SamuraiCave", 1400, "CaveA"),
      ("ninja", "NinjaCave", 2150, "CaveA"),
      ("samurai", "SamuraiFloorC", 2800, "FloorC"),
      ("archer", "ArcherCanopyD", 3500, "CanopyD"),
      ("ninja", "NinjaCliff", 4300, "Cliff"),
      ("samurai", "SamuraiGate", 5080, "Cliff"), ("archer", "ArcherGate", 5260, "Cliff")],
    "gate_wall": ("GateCrag", 5400, 5580, 140, 260, (0, 40)),
    "goal": (5490, "Cliff"),
  },
  # Up first: bamboos to a walkway and on to a ridge, crumbling planks over the gorge to the next ridge, down by a
  # walkway to the floor, then a sinkhole into the tunnel under the forest, where a ninja swings in before the gate.
  "level_3_6.tscn": {
    "root": "RidgeTunnel", "title": "Ridge Tunnel", "tint": ("1", "1", "0.98"), "spawn": (100, 720),
    "width": 6000, "top": 20, "bottom": DEEP_BOTTOM, "kill": DEEP_KILL,
    "ravines": [("Gorge", 2900, 3140)],
    "caves": [("Tunnel", 4700, 6000, FLOOR, CAVE_FLOOR)],
    "platforms": [WALL_L_DEEP, ground("FloorA", 0, 1200), canopy("CanopyA", 1160, 2000),
      ground("Ridge", 2000, 2900, 260), ground("Ridge2", 3140, 3800, 260), canopy("CanopyC", 3800, 4200),
      ground("FloorC", 3800, 4700), cave("TunnelFloor", 4700, 6000), slab("SlabD", 5000, 6000),
      wall_r_deep(6000)],
    "bamboos": [("BambooA", 1100, "FloorA", 80), ("BambooB", 1940, "CanopyA", 80)],
    "crumbles": [("CrumbleGorgeA", 2900, 3020, 260), ("CrumbleGorgeB", 3020, 3140, 260)],
    "spikes": [("SpikesRidge", 2700, "Ridge", 64)],
    "logs": [("LogTunnel", 5150, "SlabD", 40, 0, "TunnelFloor")],
    "things": [("lantern", "LanternStart", 160, "FloorA"), ("lantern", "LanternRidge", 2050, "Ridge"),
      ("lantern", "LanternTunnel", 4760, "TunnelFloor"),
      ("samurai", "SamuraiFloorA", 500, "FloorA"),
      ("archer", "ArcherCanopyA", 1450, "CanopyA"),
      ("ninja", "NinjaCanopyA", 1750, "CanopyA"),
      ("samurai", "SamuraiRidge", 2400, "Ridge"),
      ("ninja", "NinjaRidge2", 3450, "Ridge2"),
      ("samurai", "SamuraiFloorC", 4450, "FloorC"),
      ("samurai", "SamuraiGate", 5500, "TunnelFloor"),
      ("ninja", "NinjaTunnel", 5750, "TunnelFloor"), ("archer", "ArcherGate", 5880, "TunnelFloor")],
    "goal": (5950, "TunnelFloor"),
  },
}

for fname, spec in LEVELS.items():
    open("%s/scenes/levels/%s" % (ROOT, fname), "w").write(level(spec))
print("wrote", len(LEVELS))
