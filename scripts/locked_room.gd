# ABOUTME: A locked fight room: a stretch of the level whose sliding doors shut when Hopmaru walks in and open once its
# ABOUTME: foes are all beaten (RoomRules). No safe ground is recorded inside it until then, so a pit fall comes back outside.
class_name LockedRoom
extends Area2D

## Every locked room joins this group; the Level keeps safe ground out of their no_safe_ground() rects.
const GROUP := &"locked_rooms"

## The room's sliding doors, one at each way in and out.
@export var doors: Array[NodePath] = []
## The foes it starts with; more join through add_foe.
@export var foes: Array[NodePath] = []
## The room's cells as rects, in level px (a level stands at the origin, so these are world coordinates too).
@export var spans: Array[Rect2] = []

var _rules := RoomRules.new()
var _doors: Array[SlidingDoor] = []
## Foes not yet beaten. Untyped, because a foe freed from the level stays listed until the next check finds it gone.
var _standing: Array = []


func _ready() -> void:
	add_to_group(GROUP)
	for path in doors:
		_doors.append(get_node(path) as SlidingDoor)
	for path in foes:
		add_foe(get_node(path) as Enemy)


## Counts foe among the room's pack: the room stays shut until it is beaten too.
func add_foe(foe: Enemy) -> void:
	_standing.append(foe)
	foe.defeated.connect(_on_foe_defeated.bind(foe))


func rules() -> RoomRules:
	return _rules


## Where Hopmaru is never brought back to after a fall: the whole room, until it is cleared.
func no_safe_ground() -> Array:
	if _rules.state == RoomRules.State.CLEARED:
		return []
	return spans.duplicate()


func _physics_process(_delta: float) -> void:
	_drop_vanished_foes()
	_watch_hopmaru()


## A foe that is no longer in the level (freed, or taken out of the tree) counts as beaten, so no room stays shut
## for good. A room left with no foes at all is cleared.
func _drop_vanished_foes() -> void:
	var before := _standing.size()
	_standing = _standing.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.is_inside_tree())
	if _standing.is_empty() or _standing.size() != before:
		_beaten()


func _on_foe_defeated(foe: Enemy) -> void:
	_standing.erase(foe)
	_beaten()


func _beaten() -> void:
	var was := _rules.state
	_rules.foe_beaten(_standing.size())
	if _rules.state != was:
		_apply_doors()


## Hopmaru (the level's Player, never Kasumi or a foe) enters the room when his body lies wholly inside one span: his
## collision rect is enclosed by it. The entry door is the door nearest him then. He has left once no part of his
## body is inside any span.
func _watch_hopmaru() -> void:
	var player := get_node_or_null("../Player") as Player
	if player == null:
		return
	var body := _body_rect(player)
	var was := _rules.state
	if _wholly_inside(body):
		_rules.enter(_nearest_door(player.global_position))
	elif not _touches(body):
		_rules.leave()
	if _rules.state != was:
		_apply_doors()


func _body_rect(player: Player) -> Rect2:
	var shape_node := player.get_node("CollisionShape2D") as CollisionShape2D
	var rect := shape_node.shape.get_rect()
	return Rect2(player.global_position + shape_node.position + rect.position, rect.size)


func _wholly_inside(body: Rect2) -> bool:
	for span in spans:
		if span.encloses(body):
			return true
	return false


func _touches(body: Rect2) -> bool:
	for span in spans:
		if span.intersects(body):
			return true
	return false


func _nearest_door(at: Vector2) -> int:
	var nearest := -1
	var best := INF
	for i in _doors.size():
		var distance := _doors[i].global_position.distance_to(at)
		if distance < best:
			best = distance
			nearest = i
	return nearest


func _apply_doors() -> void:
	for i in _doors.size():
		if _rules.door_shut(i):
			_doors[i].shut()
		else:
			_doors[i].open()
