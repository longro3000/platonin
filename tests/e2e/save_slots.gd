# ABOUTME: End-to-end test of the slot screen: seeds Slot 1, starts a new game in Slot 2 with real input, clears 1-1 with RouteBot,
# ABOUTME: goes back with the map key and checks the slot lines and that Slot 1's file is untouched. Run with `godot --headless --fixed-fps 60 -s res://tests/e2e/save_slots.gd`.
extends SceneTree

const RouteBot := preload("res://tests/e2e/route_bot.gd")
const FIRST_LEVEL := "res://scenes/main.tscn"
## Frames allowed for each wait: the slot screen's grace, the map's grace and the walk back.
const MAX_WAIT_FRAMES := 240
const MAX_LEVEL_FRAMES := 4000

enum Phase { PICK_SLOT, ON_MAP, PLAYING, BACK_ON_MAP, BACK_ON_SLOTS }

var _slots: SaveSlots
var _campaign: Campaign
var _slot_one_bytes := PackedByteArray()
var _title: TitleScreen
var _map: ChapterMap
var _level: Level
var _bot: RouteBot
var _phase := Phase.PICK_SLOT
var _frame := 0
var _phase_frame := 0
var _pressed_move := false
var _finished := false


func _initialize() -> void:
	# No use_file: a script run keeps its slots under user://test_saves/, apart from the player's.
	_slots = SaveSlots.new(SaveSlots.SCRIPT_RUN_ROOT)
	_campaign = load("res://resources/campaign.tres")
	_empty_script_run_saves()
	var progress := ChapterProgress.new()
	for path in _campaign.chapters[0].levels.slice(0, 2):
		progress.mark_cleared(path)
	SaveFile.write(_slots.slot_path(1), progress)
	_slot_one_bytes = FileAccess.get_file_as_bytes(_slots.slot_path(1))
	if _slot_one_bytes.is_empty():
		_fail("Slot 1 could not be seeded")
		return
	_title = load("res://scenes/title.tscn").instantiate()
	root.add_child(_title)
	current_scene = _title
	_title.slot_started.connect(_on_slot_started)


func _empty_script_run_saves() -> void:
	var dir := DirAccess.open(SaveSlots.SCRIPT_RUN_ROOT)
	if dir == null:
		return
	for file in dir.get_files():
		dir.remove(file)


func _physics_process(_delta: float) -> bool:
	if _finished:
		return true
	_frame += 1
	_phase_frame += 1
	if _phase != Phase.PLAYING and _phase_frame > MAX_WAIT_FRAMES:
		_fail("stuck in phase %s for %d frames" % [Phase.keys()[_phase], MAX_WAIT_FRAMES])
		return true
	match _phase:
		Phase.PICK_SLOT:
			_pick_slot_two()
		Phase.ON_MAP:
			_start_first_level()
		Phase.PLAYING:
			_play_level()
		Phase.BACK_ON_MAP:
			_leave_map()
		Phase.BACK_ON_SLOTS:
			_check_slots()
	return false


## Waits out the slot screen's grace, moves down to the empty Slot 2 and plays it.
func _pick_slot_two() -> void:
	if _title._deaf_left > 0.0:
		return
	if not _pressed_move:
		_pressed_move = true
		_press(&"move_down")
		return
	if _title.selected != 2:
		return
	_press(&"jump")


func _on_slot_started(map: ChapterMap) -> void:
	var store: ProgressStore = root.get_node("Progress")
	if store.active_slot() != 2:
		_fail("picking Slot 2 made slot %d the active one" % store.active_slot())
		return
	_map = map
	_map.level_started.connect(_on_level_started)
	_go(Phase.ON_MAP)


func _start_first_level() -> void:
	if current_scene == _map and _map.is_listening():
		_press(&"jump")


func _on_level_started(level: Level) -> void:
	if level.scene_file_path != FIRST_LEVEL:
		_fail("the map started %s, expected %s" % [level.scene_file_path, FIRST_LEVEL])
		return
	_level = level
	_bot = RouteBot.new(level)
	level.respawned.connect(func() -> void: _fail("player fell at x=%.0f" % level.player.global_position.x))
	level.restarted.connect(func(_fresh: Level) -> void: _fail("lost the run"))
	level.left_for_map.connect(_on_back_on_map)
	_go(Phase.PLAYING)


func _play_level() -> void:
	if _phase_frame > MAX_LEVEL_FRAMES and not _level.is_complete:
		_fail("timed out at x=%.0f" % _level.player.global_position.x)
		return
	_bot.step()


func _on_back_on_map(map: ChapterMap) -> void:
	_map = map
	_go(Phase.BACK_ON_MAP)


## Presses the map key once the map listens, which returns to the slot screen.
func _leave_map() -> void:
	if current_scene != _map or not _map.is_listening():
		return
	_press(&"map")
	_go(Phase.BACK_ON_SLOTS)


func _check_slots() -> void:
	if not current_scene is TitleScreen:
		return
	var lines: Array[String] = (current_scene as TitleScreen).slot_lines()
	var total := 0
	for chapter in _campaign.chapters:
		total += chapter.levels.size()
	if not lines[1].contains("1/%d cleared" % total):
		_fail("Slot 2 reads \"%s\", expected 1/%d cleared" % [lines[1], total])
		return
	if not lines[2].contains("Empty - New Game"):
		_fail("Slot 3 reads \"%s\", expected Empty - New Game" % lines[2])
		return
	if FileAccess.get_file_as_bytes(_slots.slot_path(1)) != _slot_one_bytes:
		_fail("Slot 1's file changed while Slot 2 was played")
		return
	print("E2E slots: %s | %s | %s" % [lines[0].strip_edges(), lines[1].strip_edges(), lines[2].strip_edges()])
	print("E2E PASS: save_slots")
	_empty_script_run_saves()
	_finished = true
	quit(0)


func _go(phase: Phase) -> void:
	_phase = phase
	_phase_frame = 0


## Presses and releases an action as a device would.
func _press(action: StringName) -> void:
	RealInput.send(action, true)
	RealInput.send(action, false)


func _fail(reason: String) -> void:
	if _finished:
		return
	printerr("E2E FAIL: " + reason)
	_finished = true
	quit(1)
