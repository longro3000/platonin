# ABOUTME: Level rules: spawning, pits (a heart, then back on safe ground), lost runs (more foes or a tougher boss till
# ABOUTME: cleared or back on the map), secret hearts, freed Kasumi, a boss arena, gate pans, darkness, goal, reset, map; HUD.
class_name Level
extends Node2D

signal respawned
signal completed
## Emitted with the fresh level that replaces this one after a reset.
signal restarted(fresh: Level)
## Emitted with the chapter map once it replaces this level (after the goal, or on the Map key or button).
signal left_for_map(map: ChapterMap)

## Any player position below this y counts as falling into a pit.
@export var kill_y: float = 900.0
## The chapter this level belongs to; reaching the goal saves the level as cleared in it.
@export var chapter: Chapter
## Name shown in the HUD next to the level code, e.g. "1-2  Rooftop Run".
@export var level_title: String = ""
## Seconds the completion message stays up before the chapter map comes back.
@export var advance_delay: float = 1.5
@export_file("*.tscn") var map_scene: String = "res://scenes/chapter_map.tscn"
## Seconds a HUD notice (a lost run, a secret heart) stays up.
@export var notice_time: float = 2.5
## How dark the level is, from 0 (as drawn) to 1 (DARK_TINT). Anything above 0 dims the whole level with a
## CanvasModulate and lights the lanterns' glows; the HUD, on its own canvas layer, and the lanterns (unshaded) keep
## their light.
@export_range(0.0, 1.0) var darkness: float = 0.0
## A prison maze's text grid, one string per row (see tools/levels/maze_grid.py), written by the level generator so
## rule tests can walk the maze's cells. Empty for levels not drawn as a grid.
@export var maze_rows: PackedStringArray = PackedStringArray()

## How far to the right of its original an extra foe stands. Enemies stand at least 100px from their floor's ends.
const EXTRA_FOE_OFFSET := 56.0
## A level holding prison guards gains whole packs from lost runs instead, at most this many.
const MAX_EXTRA_PACKS := 2
## How far behind the one before it each extra pack stands: three guards' spacing plus a gap.
const PACK_STRIDE := 3.0 * PrisonGuard.GUARD_SPACING + 40.0
## A gate opening out of view: the camera pans there in PAN_TIME, holds PAN_HOLD while it rises, and pans back.
const PAN_TIME := ShakeCamera.PAN_TIME
const PAN_HOLD := 0.7
## The colour a level at full darkness is multiplied by: a cold, dim blue-grey.
const DARK_TINT := Color(0.42, 0.4, 0.48)
## A lantern's Glow energy in a dark level is this plus the level's darkness: 0.8 at 0.4, 1.3 at 0.9.
const GLOW_BASE := 0.4
## In a dark level a lantern (unshaded) burns this much brighter than drawn, so it outshines what its pool lights.
const LANTERN_BURN := Color(1.4, 1.3, 1.15)
## Once she is freed, every level brings Kasumi along from this scene.
const KASUMI_SCENE := "res://scenes/kasumi.tscn"

@onready var player: Player = $Player
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var goal: Goal = $Goal
@onready var complete_label: Label = $HUD/CompleteLabel
@onready var health_bar: HealthBar = $HUD/HealthBar
@onready var reset_button: Button = $HUD/ResetButton
@onready var level_label: Label = $HUD/LevelLabel
@onready var map_button: Button = $HUD/MapButton
@onready var foes_label: Label = $HUD/FoesLabel
@onready var notice_label: Label = $HUD/NoticeLabel
## A boss level's arena, or null.
@onready var boss_arena: BossArena = get_node_or_null("BossArena")

var is_complete: bool = false
## Set on the fresh level that replaces one whose run was just lost, so it can say so.
var after_lost_run: bool = false
## Set on every fresh level that replaces this scene (a reset or a lost run), so a boss intro is not shown again.
var is_replay: bool = false

## Set once this level is being replaced (reset or map), so it is only swapped out once.
var _leaving: bool = false
## Seconds left before the chapter map comes back; counts only after the goal.
var _advance_left: float = -1.0
## How many foes the level was built with, before any extra ones; extra foes can at most double it.
var _original_foes: int = 0
var _safe_ground: SafeGround
var _notice_left: float = 0.0
## True while the level holds still for a camera pan to an opening gate.
var _holding: bool = false
## Kasumi, brought along because she was freed before this level started; null until then.
var _kasumi: Kasumi = null


func _ready() -> void:
	player.respawn_at(spawn_point.global_position)
	_bring_kasumi()
	_safe_ground = SafeGround.new(spawn_point.global_position)
	_darken()
	_bring_extra_foes()
	_pace_foes()
	if boss_arena:
		_prepare_boss_fight()
	notice_label.visible = false
	if after_lost_run:
		_notice(_lost_run_notice())
	goal.reached.connect(_on_goal_reached)
	complete_label.visible = false
	player.health_changed.connect(health_bar.show_health)
	player.died.connect(_on_player_died)
	player.raise_max_hearts(ProgressStore.of(self).progress.secret_hearts())
	for skill in ProgressStore.of(self).progress.skills():
		player.learn_skill(skill)
	_hide_or_watch_secret_hearts()
	health_bar.show_health(player.health.hp, player.health.max_hp)
	reset_button.pressed.connect(restart)
	map_button.pressed.connect(back_to_map)
	level_label.text = _level_name()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"reset"):
		restart()
	elif event.is_action_pressed(&"map"):
		back_to_map()


## Throws this level away and puts a fresh copy of the same scene in its place, at the end of the frame.
## Everything goes back to its starting state: player, hearts, enemies, dummies and the goal.
func restart() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_in_fresh_copy.call_deferred()


func is_holding() -> bool:
	return _holding


## The Kasumi following Hopmaru here (or waiting at a boss arena's entry): the one the level brought along once she
## was freed, else the one just freed from a cage in this level; null when neither is.
func kasumi() -> Kasumi:
	if _kasumi:
		return _kasumi
	var cage := boss_arena.cage() if boss_arena else null
	return cage.kasumi() if cage and cage.kasumi().is_following() else null


## Once 4-8 is cleared in this save, Kasumi starts the level beside Hopmaru and follows him. In 4-8 itself her cage
## then stands empty and open.
func _bring_kasumi() -> void:
	if not ProgressStore.of(self).progress.is_cleared(Kasumi.FREED_BY):
		return
	_kasumi = load(KASUMI_SCENE).instantiate()
	_kasumi.name = "Kasumi"
	add_child(_kasumi)
	_kasumi.follow(player)
	var cage := boss_arena.cage() if boss_arena else null
	if cage:
		cage.stand_empty()


## Shows Hopmaru a gate opening out of his view. The whole level holds still (foes, projectiles, timers and Hopmaru,
## who can't be hurt meanwhile) while the camera pans to the gate, holds while it rises, and pans back; then play
## resumes exactly where it stopped. A gate already in view, or a hold already running, gets no hold. The SceneTree
## is never paused (tests share it): the level is disabled, and only the camera and the gate are let run.
func hold_for_gate(gate: IronGate) -> void:
	var camera := _camera()
	if _holding or camera == null or _in_view(gate, camera):
		return
	_holding = true
	player.unhurtable = true
	var modes := {self: process_mode, camera: camera.process_mode, gate: gate.process_mode}
	# The gate stays shut until the camera reaches it; then it rises in full view.
	gate.process_mode = PROCESS_MODE_DISABLED
	# A pull lands inside a physics callback (the katana's), where Godot won't take that hitbox out of the physics
	# world, so the rest of the level holds still from the end of this frame.
	_hold_still.call_deferred(camera)
	var panned := camera.pan_to(gate.global_position, PAN_HOLD)
	await camera.pan_arrived
	gate.process_mode = PROCESS_MODE_ALWAYS
	await panned
	for node: Node in modes:
		node.process_mode = modes[node]
	player.unhurtable = false
	_holding = false


## A dark level gets a CanvasModulate tinting everything on the level's canvas toward DARK_TINT, and every lit lantern
## burns at LANTERN_BURN and switches on its Glow, a warm pool of light around it, so the lanterns are the brightest
## things in the dark. The darker the level, the stronger the pool (GLOW_BASE + darkness), so it stays easy to follow.
func _darken() -> void:
	if darkness <= 0.0:
		return
	var shade := CanvasModulate.new()
	shade.name = "Darkness"
	shade.color = Color.WHITE.lerp(DARK_TINT, darkness)
	add_child(shade)
	for lantern in get_tree().get_nodes_in_group("lanterns"):
		if is_ancestor_of(lantern) and lantern.is_lit():
			shine(lantern)


## In a dark level, a lit lantern burns at LANTERN_BURN and switches on its Glow; in a lit level it keeps its look. A
## lantern lit during play calls this too, so it shines like one that started lit.
func shine(lantern: CanvasItem) -> void:
	if darkness <= 0.0:
		return
	var glow := lantern.get_node("Glow") as PointLight2D
	glow.energy = GLOW_BASE + darkness
	glow.enabled = true
	lantern.self_modulate = LANTERN_BURN


## Stops everything in the level but the camera.
func _hold_still(camera: ShakeCamera) -> void:
	camera.process_mode = PROCESS_MODE_ALWAYS
	process_mode = PROCESS_MODE_DISABLED


func _camera() -> ShakeCamera:
	for child in player.get_children():
		if child is ShakeCamera:
			return child
	return null


## Whether the whole gate is inside what the camera shows.
func _in_view(gate: IronGate, camera: ShakeCamera) -> bool:
	var view_size := get_viewport_rect().size / camera.zoom
	var view := Rect2(camera.get_screen_center_position() - view_size / 2.0, view_size)
	return view.encloses(gate.world_rect())


## Leaves for the chapter map at the end of the frame. Only a level reached through its goal counts as cleared.
func back_to_map() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_in_map.call_deferred(scene_file_path if is_complete else "")


func _swap_in_fresh_copy(lost_run: bool = false) -> void:
	var fresh: Level = load(scene_file_path).instantiate()
	fresh.after_lost_run = lost_run
	fresh.is_replay = true
	SceneSwap.replace(self, fresh)
	restarted.emit(fresh)


func _swap_in_map(just_cleared: String) -> void:
	var map: ChapterMap = load(map_scene).instantiate()
	map.just_cleared = just_cleared
	map.came_from = scene_file_path
	SceneSwap.replace(self, map)
	left_for_map.emit(map)


func _physics_process(delta: float) -> void:
	_tick_advance(delta)
	_tick_notice(delta)
	if _leaving:
		return
	if player.global_position.y > kill_y:
		player.fall_into_pit(_safe_ground.position())
		if not player.health.is_dead():
			respawned.emit()
		return
	_safe_ground.observe(player.global_position, player.still_ground(), _danger_zones(), player.health.is_invulnerable())


## Losing every heart loses the run: the level gains a foe (saved, up to double its own) and starts over fresh.
func _on_player_died() -> void:
	if _leaving or is_complete:
		return
	ProgressStore.of(self).add_extra_foe(scene_file_path, _penalty_cap())
	_leaving = true
	_swap_in_fresh_copy.call_deferred(true)


func _enemies() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for child in get_children():
		if child is Enemy:
			found.append(child)
	return found


## Adds one copy beside each of the first N foes, for the N extra foes this level has gained from lost runs.
func _bring_extra_foes() -> void:
	var originals := _enemies()
	_original_foes = originals.size()
	if _has_guards():
		_bring_extra_packs()
		return
	var extra := mini(ProgressStore.of(self).progress.extra_foes(scene_file_path), _original_foes)
	for i in extra:
		var copy: Enemy = originals[i].duplicate()
		copy.name = "%sExtra" % originals[i].name
		copy.position = originals[i].position + Vector2(EXTRA_FOE_OFFSET, 0)
		originals[i].add_sibling(copy)
	foes_label.visible = extra > 0
	foes_label.text = "Extra foes: %d / %d" % [extra, _original_foes]


## Guard levels: each lost run duplicates the first pack's guards as a pack of their own (so it takes its own turns),
## up to MAX_EXTRA_PACKS. In a level with extra pack spots, pack k stands in a line from spot k at GUARD_SPACING and
## joins that spot's locked room (so no more packs come than there are spots); in a level without them, each pack
## stands one PACK_STRIDE further behind the one before.
func _bring_extra_packs() -> void:
	var spots := _extra_pack_spots()
	var extra := mini(ProgressStore.of(self).progress.extra_foes(scene_file_path), MAX_EXTRA_PACKS)
	if not spots.is_empty():
		extra = mini(extra, spots.size())
	var first_pack := _guards()[0].pack
	var originals := _guards().filter(func(guard: PrisonGuard) -> bool: return guard.pack == first_pack)
	for k in range(1, extra + 1):
		var spot: Marker2D = spots[k - 1] if not spots.is_empty() else null
		for i in originals.size():
			var original: PrisonGuard = originals[i]
			var copy: PrisonGuard = original.duplicate()
			copy.name = "%sPack%d" % [original.name, k]
			copy.pack = StringName("%s+%d" % [first_pack, k])
			if spot:
				copy.position = spot.position + Vector2(i * PrisonGuard.GUARD_SPACING, -_feet_of(original))
			else:
				copy.position = original.position - Vector2(_facing_of(original) * PACK_STRIDE * k, 0)
			# In the tree before its room counts it: a room drops a foe that is not in the level.
			original.add_sibling(copy)
			if spot:
				(spot.get_node(spot.get_meta("room")) as LockedRoom).add_foe(copy)
	foes_label.visible = extra > 0
	foes_label.text = "Extra packs: %d / %d" % [extra, MAX_EXTRA_PACKS]


## The level's extra pack spots, ExtraPackSpot1 onward: the generator numbers them the room with the most floor first.
func _extra_pack_spots() -> Array[Marker2D]:
	var found: Array[Marker2D] = []
	var spot := get_node_or_null("ExtraPackSpot1") as Marker2D
	while spot:
		found.append(spot)
		spot = get_node_or_null("ExtraPackSpot%d" % (found.size() + 1)) as Marker2D
	return found


## How far below a guard's origin his feet are: the bottom of his body's collision shape.
func _feet_of(guard: PrisonGuard) -> float:
	var shape_node := guard.get_node("CollisionShape2D") as CollisionShape2D
	return shape_node.position.y + shape_node.shape.get_rect().end.y


func _guards() -> Array[PrisonGuard]:
	var found: Array[PrisonGuard] = []
	for enemy in _enemies():
		if enemy is PrisonGuard:
			found.append(enemy)
	return found


func _has_guards() -> bool:
	return not _guards().is_empty()


## The way a guard faces when the level starts (a guard with no start_facing faces left).
func _facing_of(guard: PrisonGuard) -> float:
	return signf(guard.start_facing) if guard.start_facing != 0.0 else -1.0


## Later chapters' foes act quicker: each takes its chapter's foe_pace.
func _pace_foes() -> void:
	if chapter == null or chapter.foe_pace == 1.0:
		return
	for enemy in _enemies():
		enemy.set_pace(chapter.foe_pace)


## On a boss level a lost run makes the boss tougher, up to his max_rage, instead of adding foes.
func _prepare_boss_fight() -> void:
	var tuning := boss_arena.boss().tuning
	var rage := mini(ProgressStore.of(self).progress.extra_foes(scene_file_path), tuning.max_rage)
	boss_arena.prepare($HUD, rage, is_replay)
	foes_label.visible = rage > 0
	foes_label.text = tuning.strength_label(rage)


func _lost_run_notice() -> String:
	if boss_arena:
		return "Run lost - %s grows stronger" % boss_arena.boss().tuning.called
	if _has_guards():
		return "Run lost - another guard pack joins this level"
	return "Run lost - an extra foe joins this level"


## How many lost runs this level keeps count of: its own foe count, a boss's max_rage, or a guard level's extra packs.
func _penalty_cap() -> int:
	if boss_arena:
		return boss_arena.boss().tuning.max_rage
	return MAX_EXTRA_PACKS if _has_guards() else _original_foes


## A secret heart already found is gone; one still hidden is watched for Hopmaru picking it up.
func _hide_or_watch_secret_hearts() -> void:
	for child in get_children():
		if child is SecretHeart:
			if ProgressStore.of(self).progress.is_secret_found(scene_file_path):
				child.free()
			else:
				child.collected.connect(_on_secret_heart_collected)


func _on_secret_heart_collected() -> void:
	ProgressStore.of(self).mark_secret_found(scene_file_path)
	player.raise_max_hearts(1)
	_notice("Secret heart!  Max hearts +1")


## Where Hopmaru is never brought back to after a fall: hazards' danger zones, and every locked room not yet cleared.
func _danger_zones() -> Array:
	var zones := []
	for node in get_tree().get_nodes_in_group(Hazard.DANGER_ZONES):
		if is_ancestor_of(node):
			zones.append(node.danger_zone())
	for room in get_tree().get_nodes_in_group(LockedRoom.GROUP):
		if is_ancestor_of(room):
			zones.append_array(room.no_safe_ground())
	return zones


## Shows a short message in the middle of the HUD for notice_time seconds.
func _notice(text: String) -> void:
	notice_label.text = text
	notice_label.visible = true
	_notice_left = notice_time


func _tick_notice(delta: float) -> void:
	if _notice_left <= 0.0:
		return
	_notice_left -= delta
	if _notice_left <= 0.0:
		notice_label.visible = false


func _on_goal_reached() -> void:
	if is_complete:
		return
	is_complete = true
	var last := chapter != null and chapter.is_last(scene_file_path)
	complete_label.text = "Chapter complete!" if last else "Level complete!"
	complete_label.visible = true
	if chapter:
		ProgressStore.of(self).mark_cleared(scene_file_path)
		_advance_left = advance_delay
	completed.emit()


func _tick_advance(delta: float) -> void:
	if _advance_left < 0.0 or _leaving:
		return
	_advance_left -= delta
	if _advance_left <= 0.0:
		back_to_map()


## "1-2  Rooftop Run": the level code from the chapter, then the title.
func _level_name() -> String:
	var code := chapter.level_code(scene_file_path) if chapter else ""
	return ("%s  %s" % [code, level_title]).strip_edges()
