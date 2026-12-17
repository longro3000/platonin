# ABOUTME: Writes chapter 2's level scenes (stacked roof / street / cellar tiers with hazards) from compact specs.
# ABOUTME: Run from the project root: python3 tools/levels/make_chapter2.py (then reimport in Godot).
import sys
import os
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
GROUND, WOOD, STONE = 0, 1, 2
HEADER = '''[gd_scene load_steps=%d format=3]

[ext_resource type="Script" path="res://scripts/level.gd" id="1_level"]
[ext_resource type="PackedScene" path="res://scenes/player.tscn" id="2_player"]
[ext_resource type="PackedScene" path="res://scenes/platform.tscn" id="3_platform"]
[ext_resource type="PackedScene" path="res://scenes/goal.tscn" id="4_goal"]
[ext_resource type="PackedScene" path="res://scenes/stone_lantern.tscn" id="5_lantern"]
[ext_resource type="PackedScene" path="res://scenes/backdrop.tscn" id="6_backdrop"]
[ext_resource type="PackedScene" path="res://scenes/hud.tscn" id="7_hud"]
[ext_resource type="Resource" path="res://resources/chapter_2.tres" id="8_chapter"]
[ext_resource type="PackedScene" path="res://scenes/samurai.tscn" id="11_samurai"]
[ext_resource type="PackedScene" path="res://scenes/archer.tscn" id="12_archer"]
[ext_resource type="Script" path="res://scripts/shake_camera.gd" id="13_camera"]
[ext_resource type="PackedScene" path="res://scenes/crate.tscn" id="15_crate"]
[ext_resource type="PackedScene" path="res://scenes/barrel.tscn" id="16_barrel"]
[ext_resource type="PackedScene" path="res://scenes/spikes.tscn" id="17_spikes"]
[ext_resource type="PackedScene" path="res://scenes/crumbling_floor.tscn" id="18_crumble"]
[ext_resource type="PackedScene" path="res://scenes/swinging_log.tscn" id="19_log"]
[ext_resource type="PackedScene" path="res://scenes/shoji_wall.tscn" id="20_shoji"]
'''
BREAKABLE_WALL_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/breakable_wall.tscn" id="21_breakable_wall"]
'''
SECRET_RESOURCE = '''[ext_resource type="PackedScene" path="res://scenes/secret_heart.tscn" id="22_secret_heart"]
'''
SCENES = {"samurai": "11_samurai", "archer": "12_archer", "crate": "15_crate", "barrel": "16_barrel", "lantern": "5_lantern"}
TOP_Y = 80        # camera top
BOTTOM_Y = 1240   # camera bottom and the floor of every cellar
KILL_Y = 1300
CELLAR_SHADE = "Color(0.08, 0.07, 0.14, 0.88)"

def num(v):
    return ("%d" % v) if float(v).is_integer() else ("%g" % v)

def vec(x, y):
    return "Vector2(%s, %s)" % (num(x), num(y))

def level(spec):
    header = HEADER + (BREAKABLE_WALL_RESOURCE if "secret" in spec or "gate_wall" in spec else "") \
        + (SECRET_RESOURCE if "secret" in spec else "")
    out = [header % (header.count("[ext_resource") + 1)]
    out.append('[node name="%s" type="Node2D"]\nscript = ExtResource("1_level")\nkill_y = %s.0\nchapter = ExtResource("8_chapter")\nlevel_title = "%s"\n' % (spec["root"], KILL_Y, spec["title"]))
    out.append('[node name="Backdrop" parent="." instance=ExtResource("6_backdrop")]\nposition = Vector2(0, 260)\ntint = Color(%s, %s, %s, 1)\n' % spec["tint"])
    for name, left, right, top in spec.get("shades", []):
        top = 760  # from street height down, so gaps between street slabs show the dark cellar too
        out.append('[node name="%s" type="ColorRect" parent="."]\noffset_left = %s.0\noffset_top = %s.0\noffset_right = %s.0\noffset_bottom = %s.0\nmouse_filter = 2\ncolor = %s\n' % (name, left, top, right, BOTTOM_Y, CELLAR_SHADE))
    out.append('[node name="SpawnPoint" type="Marker2D" parent="."]\nposition = %s\n' % vec(*spec["spawn"]))
    tops = {}
    spans = {}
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
    # Rafts and lifts: moving WOOD platforms placed at their near end (left, or bottom for a lift).
    for name, left, right, top, travel, speed, pause in spec.get("rafts", []):
        tops[name] = top
        spans[name] = (left, right)
        out.append('[node name="%s" parent="." instance=ExtResource("3_platform")]\nposition = %s\nsize = %s\nstyle = 1\ntravel = %s\ntravel_speed = %s.0\nend_pause = %s\n' % (
            name, vec((left + right) / 2, top + 16), vec(right - left, 32), vec(*travel), speed, pause))
    for c in spec.get("crumbles", []):
        name, left, right, top = c
        out.append('[node name="%s" parent="." instance=ExtResource("18_crumble")]\nposition = %s\nwidth = %s.0\n' % (name, vec((left + right) / 2, top + 8), right - left))
    # Breakable walls come before every foe in the tree, so an opened wall's dark inside is drawn under a foe who
    # follows Hopmaru into its chamber.
    if "secret" in spec:
        # A breakable wall (drawn before the player, so its dark inside sits behind him) and the heart in the chamber.
        name, left, right, top, bottom, offset = spec["secret"]["wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_breakable_wall")]\nposition = %s\nsize = %s\ntile_offset = %s\nhides = &"secret"\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), vec(*offset)))
        out.append('[node name="SecretHeart" parent="." instance=ExtResource("22_secret_heart")]\nposition = %s\n' % vec(*spec["secret"]["heart"]))
    if "gate_wall" in spec:
        # A hidden gate: a breakable wall over the chamber; the Goal comes after it, so it is drawn over the chamber's
        # dark inside but under the wall's face until Hopmaru breaks it.
        name, left, right, top, bottom, offset = spec["gate_wall"]
        out.append('[node name="%s" parent="." instance=ExtResource("21_breakable_wall")]\nposition = %s\nsize = %s\ntile_offset = %s\nhides = &"gate"\n' % (name, vec((left + right) / 2, (top + bottom) / 2), vec(right - left, bottom - top), vec(*offset)))
    for kind, name, x, on in spec["things"]:
        top = tops[on]
        left, right = spans[on]
        assert left < x < right, (name, on)
        y = top - 16 if kind in ("samurai", "archer") else top
        out.append('[node name="%s" parent="." instance=ExtResource("%s")]\nposition = %s\n' % (name, SCENES[kind], vec(x, y)))
    for name, x, on, width in spec.get("spikes", []):
        left, right = spans[on]
        assert left < x - width / 2 and x + width / 2 < right, (name, on)
        out.append('[node name="%s" parent="." instance=ExtResource("17_spikes")]\nposition = %s\nwidth = %s.0\n' % (name, vec(x, tops[on]), width))
    for name, x, anchor_y, on, swing, phase in spec.get("logs", []):
        # The log's hitbox sits 6px above its node; hang it so the hitbox is centered at a standing player's middle.
        rope = tops[on] - 16 + 6 - anchor_y
        lines = ['[node name="%s" parent="." instance=ExtResource("19_log")]' % name, "position = %s" % vec(x, anchor_y),
                 "rope_length = %s.0" % rope, "swing_degrees = %s.0" % swing]
        if phase:
            lines.append("phase = %s" % phase)
        out.append("\n".join(lines) + "\n")
    for name, x, top, bottom in spec.get("shojis", []):
        out.append('[node name="%s" parent="." instance=ExtResource("20_shoji")]\nposition = %s\nsize = %s\n' % (name, vec(x, (top + bottom) / 2), vec(32, bottom - top)))
    gx, on = spec["goal"]
    out.append('[node name="Goal" parent="." instance=ExtResource("4_goal")]\nposition = %s\n' % vec(gx, tops[on] - 56))
    out.append('[node name="Player" parent="." instance=ExtResource("2_player")]\n')
    out.append('[node name="Camera2D" type="Camera2D" parent="Player"]\nzoom = Vector2(1.5, 1.5)\nlimit_left = -40\nlimit_top = %d\nlimit_right = %d\nlimit_bottom = %d\nposition_smoothing_enabled = true\nscript = ExtResource("13_camera")\n' % (TOP_Y, spec["width"] + 40, BOTTOM_Y))
    out.append('[node name="HUD" parent="." instance=ExtResource("7_hud")]\n')
    return "\n".join(out)

WALL_L = ("WallLeft", -40, 0, -100, KILL_Y, STONE)

def wall_r(x):
    return ("WallRight", x, x + 40, -100, KILL_Y, STONE)

# Tier tops: roofs 400-520, street 760, cellar 1080. Shafts are 112px between faces; a wall that stands taller than
# the floor you climb onto sits on the far side, so the climb can only come out one way.
LEVELS = {
  # Roofs, a cellar raft, then the gate hidden in a cellar vault: drop through the street at the end and double back.
  "level_2_1.tscn": {
    "root": "TiledRooftops", "title": "Tiled Rooftops", "tint": ("0.56", "0.58", "0.84"), "spawn": (100, 720),
    "width": 4700,
    "shades": [("CellarShade", 1800, 4700, 840)],
    "platforms": [WALL_L,
      ("StreetA", 0, 900, 760, 1240, GROUND),
      ("ShaftPillarA", 748, 788, 360, 680, STONE),
      ("RoofA", 900, 1300, 420, 452, WOOD), ("HouseA", 900, 1300, 452, 1240, STONE),
      ("RoofB", 1420, 1800, 420, 452, WOOD), ("HouseB", 1420, 1800, 452, 696, STONE),
      # A secret chamber cut into HouseB's street-level face (1640..1800, 696..760), its pieces' bricks lined up.
      ("HouseBLeft", 1420, 1640, 696, 1240, STONE, (0, 244)), ("HouseBBase", 1640, 1800, 760, 1240, STONE, (220, 308)),
      ("StreetB", 1800, 2150, 760, 840, GROUND),
      ("StreetC1", 2290, 2700, 760, 840, GROUND),
      ("StreetPillarC", 2660, 2700, 680, 760, STONE),
      ("ShaftWallCL", 2660, 2700, 840, 980, STONE),
      ("StreetC2", 2812, 3700, 760, 840, GROUND),
      ("ShaftWallCR", 2812, 2852, 840, 980, STONE),
      ("CellarA", 1800, 2440, 1080, 1240, GROUND),
      ("CellarA2", 2600, 3400, 1080, 1240, GROUND),
      # The vault: a wall between the cellars, and the gate's chamber under the street (3440..3620, 960..1080).
      ("CellarWallC", 3400, 3440, 840, 1240, STONE),
      ("VaultD", 3440, 3620, 840, 960, STONE),
      ("CellarB", 3440, 4700, 1080, 1240, GROUND),
      ("StreetD", 3840, 4500, 760, 840, GROUND),
      ("StreetD2", 4600, 4700, 760, 840, GROUND),
      wall_r(4700)],
    "rafts": [("RaftCellar", 2440, 2520, 1080, (80, 0), 70, 0.8)],
    "crumbles": [("CrumbleRoof", 1300, 1420, 420)],
    "spikes": [("SpikesStreet", 300, "StreetA", 64), ("SpikesStreetD", 4200, "StreetD", 64)],
    "logs": [("LogCellarB", 4300, 840, "CellarB", 40, 0.3)],
    "things": [("lantern", "LanternStart", 160, "StreetA"), ("lantern", "LanternRoof", 960, "RoofA"),
      ("lantern", "LanternCellar", 1900, "CellarA"), ("lantern", "LanternVault", 3660, "CellarB"),
      ("lantern", "LanternEnd", 4440, "StreetD"),
      ("samurai", "SamuraiStreet", 620, "StreetA"),
      ("archer", "ArcherRoofA", 1150, "RoofA"), ("archer", "ArcherRoofB", 1610, "RoofB"),
      ("samurai", "SamuraiCellar", 2280, "CellarA"),
      ("samurai", "SamuraiEnd", 3150, "StreetC2"), ("archer", "ArcherStreetC2", 3460, "StreetC2"),
      ("samurai", "SamuraiVault", 3780, "CellarB"), ("archer", "ArcherVault", 3940, "CellarB"),
      ("archer", "ArcherStreetD", 4380, "StreetD")],
    "secret": {"wall": ("SecretWall", 1640, 1800, 696, 760, (220, 244)), "heart": (1680, 734)},
    "gate_wall": ("GateVault", 3440, 3620, 960, 1080, (0, 120)),
    "goal": (3500, "CellarB"),
  },
  # Cellar logs, the canal bridge, then a raft across a second canal to a guarded roof; the gate hides in the tower.
  "level_2_2.tscn": {
    "root": "CanalCellars", "title": "Canal Cellars", "tint": ("0.5", "0.52", "0.8"), "spawn": (100, 720),
    "width": 5000,
    "shades": [("CellarShade", 0, 1900, 840)],
    "platforms": [WALL_L,
      ("StreetA", 0, 700, 760, 840, GROUND),
      ("CellarA", 0, 1900, 1080, 1240, GROUND),
      ("StreetB", 1050, 1640, 760, 840, GROUND),
      ("StreetPillarB", 1600, 1640, 680, 760, STONE),
      ("ShaftWallBL", 1600, 1640, 840, 980, STONE),
      ("StreetC", 1752, 2400, 760, 840, GROUND),
      ("ShaftWallBR", 1752, 1792, 840, 980, STONE),
      ("CellarEnd", 1900, 1940, 840, 1240, STONE),
      ("StreetD", 2760, 3100, 760, 1240, GROUND),
      ("StepD1", 3100, 3200, 680, 1240, STONE),
      ("StepD2", 3200, 3300, 600, 1240, STONE),
      ("RoofD", 3300, 3700, 520, 552, WOOD), ("HouseD", 3300, 3700, 552, 1240, STONE),
      ("RoofE", 4100, 4480, 520, 552, WOOD), ("HouseE", 4100, 4480, 552, 1240, STONE),
      # The watchtower: its roof-height face hides the gate's chamber (4480..4660, 400..520).
      ("TowerTop", 4480, 5000, 300, 400, STONE), ("TowerFace", 4660, 5000, 400, 520, STONE),
      ("TowerBase", 4480, 5000, 520, 1240, STONE),
      wall_r(5000)],
    "rafts": [("RaftE", 3720, 3860, 520, (220, 0), 80, 0.8)],
    "crumbles": [("CrumbleCanal1", 2400, 2520, 760), ("CrumbleCanal2", 2520, 2640, 760),
      ("CrumbleCanal3", 2640, 2760, 760)],
    "spikes": [("SpikesStreetC", 2050, "StreetC", 64)],
    "logs": [("LogCellarA", 1180, 840, "CellarA", 40, 0), ("LogCellarB", 1400, 840, "CellarA", 40, 0.7)],
    "shojis": [("ShojiCellar", 1560, 840, 1080)],
    "things": [("lantern", "LanternStart", 160, "StreetA"), ("lantern", "LanternCellar", 60, "CellarA"),
      ("lantern", "LanternStreetC", 1830, "StreetC"), ("lantern", "LanternRoof", 3340, "RoofD"),
      ("lantern", "LanternTower", 4450, "RoofE"),
      ("samurai", "SamuraiStreet", 420, "StreetA"), ("samurai", "SamuraiCellar", 820, "CellarA"),
      ("archer", "ArcherStreetB", 1300, "StreetB"),
      ("archer", "ArcherStreetC", 1960, "StreetC"), ("samurai", "SamuraiStreetC", 2240, "StreetC"),
      ("samurai", "SamuraiStreetD", 2930, "StreetD"), ("archer", "ArcherRoof", 3500, "RoofD"),
      ("samurai", "SamuraiTower", 4220, "RoofE"), ("archer", "ArcherTower", 4370, "RoofE")],
    "gate_wall": ("GateTower", 4480, 4660, 400, 520, (0, 100)),
    "goal": (4570, "RoofE"),
  },
  # The keep climb, then a cellar raft at the end of the cellar branch, and the gate in plain sight at the cellar's
  # far end, guarded; the street branch drops into the same cellar.
  "level_2_3.tscn": {
    "root": "LanternKeep", "title": "Lantern Keep", "tint": ("0.44", "0.45", "0.76"), "spawn": (100, 720),
    "width": 5200,
    "shades": [("CellarShade", 2700, 5200, 840)],
    "platforms": [WALL_L,
      ("StreetA", 0, 820, 760, 1240, GROUND),
      ("StreetB", 960, 1612, 760, 1240, GROUND),
      ("EaveB", 1100, 1420, 560, 592, WOOD),
      ("ShaftPillarB", 1460, 1500, 360, 680, STONE),
      ("KeepRoof", 1612, 2000, 400, 432, WOOD), ("Keep", 1612, 2000, 432, 1240, STONE),
      ("RoofC", 2240, 2700, 400, 432, WOOD), ("HouseC", 2240, 2700, 432, 1240, STONE),
      ("CourtyardD", 2700, 3000, 760, 840, GROUND),
      ("StreetE1", 3140, 4240, 760, 840, GROUND),
      ("StreetE2", 4352, 4700, 760, 840, GROUND),
      ("StreetE3", 4800, 5200, 760, 840, GROUND),
      ("CellarE", 2700, 4000, 1080, 1240, GROUND),
      ("CellarE2", 4200, 5200, 1080, 1240, GROUND),
      wall_r(5200)],
    "rafts": [("RaftCellar", 4000, 4080, 1080, (120, 0), 70, 0.8)],
    "crumbles": [("CrumbleRoof1", 2000, 2120, 400), ("CrumbleRoof2", 2120, 2240, 400)],
    "spikes": [("SpikesStreet", 250, "StreetA", 64), ("SpikesRoof", 2620, "RoofC", 64),
      ("SpikesCellar", 4400, "CellarE2", 64)],
    "logs": [("LogStreet", 1280, 592, "StreetB", 40, 0), ("LogCellar", 3360, 840, "CellarE", 45, 0)],
    "shojis": [("ShojiGate", 620, 632, 760), ("ShojiCellar", 3640, 840, 1080)],
    "things": [("lantern", "LanternStart", 140, "StreetA"), ("lantern", "LanternKeep", 1660, "KeepRoof"),
      ("lantern", "LanternCourtyard", 2740, "CourtyardD"), ("lantern", "LanternGate", 5160, "CellarE2"),
      ("samurai", "SamuraiStreet", 470, "StreetA"),
      ("archer", "ArcherKeep", 1800, "KeepRoof"), ("samurai", "SamuraiRoofC", 2440, "RoofC"),
      ("samurai", "SamuraiCourtyard", 2900, "CourtyardD"),
      ("archer", "ArcherCellar", 3880, "CellarE"),
      ("samurai", "SamuraiStreetE", 3640, "StreetE1"), ("samurai", "SamuraiStreetE2", 3900, "StreetE1"),
      ("samurai", "SamuraiGateA", 4640, "CellarE2"),
      ("archer", "ArcherGate", 5040, "CellarE2")],
    "goal": (5120, "CellarE2"),
  },
  # Moving platforms, with foes riding them: a first raft alone over a cellar canal (a lift climbs back out), a
  # samurai on a raft over a pit, roof rafts carrying a samurai and an archer above a hazard-lined street, then a lift
  # up beside the last house to the gate on its high roof, guarded.
  "level_2_4.tscn": {
    "root": "DriftingEaves", "title": "Drifting Eaves", "tint": ("0.4", "0.41", "0.72"), "spawn": (100, 720),
    "width": 5800,
    "shades": [("CellarShade", 700, 1120, 840)],
    "platforms": [WALL_L,
      ("StreetA", 0, 700, 760, 1240, GROUND),
      ("CellarA", 700, 1120, 1080, 1240, GROUND),
      ("StreetB", 1120, 1500, 760, 1240, GROUND),
      ("StreetC", 2100, 2632, 760, 1240, GROUND),
      ("ShaftPillarC", 2480, 2520, 360, 680, STONE),
      ("RoofC", 2632, 2940, 420, 452, WOOD), ("HouseC", 2632, 2940, 452, 1240, STONE),
      ("StreetD1", 2940, 3800, 760, 1240, GROUND),
      ("RoofE", 3520, 3760, 420, 452, WOOD), ("HouseE", 3520, 3760, 452, 600, STONE),
      ("StreetD2", 4040, 5300, 760, 1240, GROUND),
      ("RoofG", 4320, 4560, 420, 452, WOOD), ("HouseG", 4320, 4560, 452, 600, STONE),
      ("RoofH", 5300, 5800, 360, 392, WOOD), ("HouseH", 5300, 5800, 392, 1240, STONE),
      wall_r(5800)],
    "rafts": [("RaftA", 720, 880, 760, (160, 0), 90, 0.6), ("LiftA", 1040, 1120, 1048, (0, -288), 90, 0.8),
      ("RaftB", 1520, 1800, 760, (200, 0), 80, 0.8),
      ("RaftD", 2980, 3260, 440, (220, 0), 90, 0.8), ("RaftF", 3800, 4080, 440, (200, 0), 90, 0.8),
      ("LiftH", 5220, 5300, 728, (0, -368), 90, 0.8)],
    "crumbles": [("CrumbleStreet1", 3800, 3920, 760), ("CrumbleStreet2", 3920, 4040, 760)],
    "spikes": [("SpikesStreet", 300, "StreetA", 64), ("SpikesCellar", 860, "CellarA", 64),
      ("SpikesStreetD", 3150, "StreetD1", 64), ("SpikesStreetD2", 4250, "StreetD2", 64)],
    "logs": [("LogStreetE", 3640, 600, "StreetD1", 40, 0), ("LogStreetG", 4440, 600, "StreetD2", 40, 0.5)],
    "shojis": [("ShojiStreetD", 3360, 632, 760), ("ShojiStreetG", 4890, 632, 760)],
    "things": [("lantern", "LanternStart", 140, "StreetA"), ("lantern", "LanternStreetB", 1160, "StreetB"),
      ("lantern", "LanternRoofE", 3560, "RoofE"), ("lantern", "LanternRoofH", 5760, "RoofH"),
      ("samurai", "SamuraiStreet", 500, "StreetA"),
      ("samurai", "SamuraiRaftB", 1660, "RaftB"),
      ("archer", "ArcherRoofC", 2800, "RoofC"),
      ("samurai", "SamuraiRaftD", 3120, "RaftD"),
      ("archer", "ArcherRaftF", 3940, "RaftF"),
      ("samurai", "SamuraiStreetD", 3520, "StreetD1"),
      ("samurai", "SamuraiStreetD2", 4780, "StreetD2"), ("archer", "ArcherStreetD2", 5060, "StreetD2"),
      ("samurai", "SamuraiRoofH", 5440, "RoofH"), ("archer", "ArcherRoofH", 5620, "RoofH")],
    "goal": (5730, "RoofH"),
  },
}

for fname, spec in LEVELS.items():
    open("%s/scenes/levels/%s" % (ROOT, fname), "w").write(level(spec))
print("wrote", len(LEVELS))
