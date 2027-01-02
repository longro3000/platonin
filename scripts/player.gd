# ABOUTME: Hopmaru the player: moves, dashes and wall jumps via PlatformerMotion, fights via CombatState, takes hits.
# ABOUTME: Movement and combat feel come from the MovementTuning and CombatTuning resources assigned in the scene.
class_name Player
extends CharacterBody2D

signal health_changed(hp: int, max_hp: int)
signal died
## Emitted each time an air spin slash starts.
signal spin_slashed
## Emitted each time a dash (ground or air) starts.
signal dashed
## Emitted each time a dash slash starts.
signal dash_slashed
## Emitted each time a spear charge starts.
signal spear_charged
## Emitted when a dive strike starts, and when it lands (with its burst).
signal dive_struck
signal dive_landed
## Emitted when the Hook catches a ring or a foe.
signal hooked

const ShurikenScene := preload("res://scenes/shuriken.tscn")
## Bodies in this group (a tree's one-way canopy) don't block the Hook's sight or pull while he stands on them.
const SEE_THROUGH_GROUP := &"hook_see_through"
## Where a thrown shuriken appears, relative to the player when facing right.
const THROW_OFFSET := Vector2(20, -2)
## Seconds per on/off step of the invulnerability blink.
const BLINK_STEP := 0.08
const HOOK_ROPE_COLOR := Color(0.94, 0.49, 0.34)

@export var tuning: MovementTuning
@export var combat: CombatTuning

var health: Health
## Off while a cutscene (a boss intro) holds him still: no moves, jumps, dashes or attacks, but he still falls.
var controls_enabled: bool = true
## Set while his level holds still (a camera pan to an opening gate): no hit lands on him.
var unhurtable: bool = false

var _motion: PlatformerMotion
var _combat: CombatState
var _air_slashes: AirSlashes
var _facing_left: bool = false
var _hurt_timer: float = 0.0
## Seconds left in which a recent hit lets the player walk through enemies.
var _pass_through_timer: float = 0.0
## The floor the player last stood on; kept while airborne so a jump does not change it.
var _standing_on: Node = null
## Targets already struck by the current katana swing, so each is hit once per swing.
var _slash_hits: Array[Area2D] = []
## Targets already struck by the current dash slash strike, and which strike that is (-1 = none).
var _dash_slash_hits: Array[Area2D] = []
var _dash_slash_strike: int = -1
## Targets the current spear charge already ran through.
var _spear_hits: Array[Area2D] = []
## Targets the current dive strike already struck on the way down.
var _dive_hits: Array[Area2D] = []
## Skills learned from bosses (&"spear_charge", &"dive_strike", &"hook"), name -> true.
var _skills: Dictionary = {}
## The Hook: his swing on a caught ring and that ring, or the foe it pulls him to and the seconds that pull has left.
var _swing: HookSwing = null
var _hooked_ring: HookRing = null
var _pull_target: Area2D = null
var _pull_left: float = 0.0
## The see-through ledge he stands on as a swing or pull starts: he passes through it until that ends.
var _hook_through: PhysicsBody2D = null
## Seconds the last I press has left to catch something (see hook_catch_window).
var _hook_catch_left: float = 0.0
## Where he was when the Hook last caught a ring or a foe.
var _hook_caught_from: Vector2 = Vector2.ZERO
## The ring the Hook would catch right now, lit up for him to see.
var _lit_ring: HookRing = null
var _hook_rope: Line2D

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _attack_pivot: Node2D = $AttackPivot
@onready var _katana: Area2D = $AttackPivot/KatanaHitbox
@onready var _slash_arc: AnimatedSprite2D = $AttackPivot/SlashArc
@onready var _spin_arc: Node2D = $SpinArc
@onready var _spin_hitbox: Area2D = $SpinHitbox
@onready var _dash_slash_arc: AnimatedSprite2D = $AttackPivot/DashSlashArc
@onready var _dash_slash_hitbox: Area2D = $AttackPivot/DashSlashHitbox
@onready var _spear_thrust: AnimatedSprite2D = $AttackPivot/SpearThrust
@onready var _spear_hitbox: Area2D = $AttackPivot/SpearHitbox
@onready var _dive_hitbox: Area2D = $DiveHitbox


func _ready() -> void:
	add_to_group("player")
	_motion = PlatformerMotion.new(tuning)
	_combat = CombatState.new(combat)
	_air_slashes = AirSlashes.new(combat)
	($SpinHitbox/CollisionShape2D.shape as CircleShape2D).radius = combat.spin_radius
	_spin_hitbox.area_entered.connect(_on_spin_area_entered)
	health = Health.new(combat.player_max_hp, combat.invulnerable_time)
	_katana.area_entered.connect(_on_katana_area_entered)
	_slash_arc.animation_finished.connect(_slash_arc.hide)
	_dash_slash_arc.animation_finished.connect(_dash_slash_arc.hide)
	_fit_dash_slash_hitbox()
	_fit_spear_hitbox()
	_hook_rope = Line2D.new()
	_hook_rope.top_level = true
	_hook_rope.width = 2.0
	_hook_rope.default_color = HOOK_ROPE_COLOR
	_hook_rope.visible = false
	add_child(_hook_rope)


func _physics_process(delta: float) -> void:
	health.tick(delta)
	_hurt_timer = maxf(_hurt_timer - delta, 0.0)
	_pass_through_timer = maxf(_pass_through_timer - delta, 0.0)
	_update_enemy_collision()
	var stunned := _hurt_timer > 0.0 or not controls_enabled
	var hooking_now := _try_hook(delta, stunned)
	if _hook_step(delta, stunned, hooking_now):
		_remember_floor()
		_air_slashes.tick(delta, is_on_floor())
		_update_combat(delta, stunned)
		_update_hook_visuals()
		_update_sprite()
		return

	# A half-tilted stick runs at full speed, like a key.
	var input_dir := 0.0 if stunned else signf(Input.get_axis("move_left", "move_right"))
	var was_dashing := _motion.is_dashing()
	var was_carrying := _motion.carries_dash()
	var wall := wall_side()
	velocity = _motion.step(
		velocity,
		input_dir,
		not stunned and Input.is_action_just_pressed("jump"),
		not stunned and Input.is_action_pressed("jump"),
		is_on_floor(),
		delta,
		not stunned and Input.is_action_just_pressed("dash"),
		facing(),
		wall
	)
	# A dash pressed just after a jump turns the jump into a dash jump without a dash of its own: still a dash.
	var dash_jumped := _motion.carries_dash() and not was_carrying and not was_dashing
	if (_motion.is_dashing() and not was_dashing) or dash_jumped:
		dashed.emit()
	if _combat.is_dive_striking():
		velocity = Vector2(0.0, combat.dive_strike_speed)
	move_and_slide()
	_remember_floor()
	if is_dashing():
		_tear_through_what_was_dashed_into()
	_air_slashes.tick(delta, is_on_floor())
	_facing_left = PlayerAnimation.faces_left(input_dir, _facing_left)
	_update_combat(delta, stunned)
	_update_hook_visuals()
	_update_sprite()


func respawn_at(spawn_position: Vector2) -> void:
	_combat.end_dive_strike()
	_drop_hook()
	global_position = spawn_position
	velocity = Vector2.ZERO
	_standing_on = null


## A fall into a pit: costs a heart even while invulnerable. With hearts left he comes back at back_at; on the last
## heart he dies where he fell.
func fall_into_pit(back_at: Vector2) -> void:
	health.lose(1)
	_hurt_timer = 0.0
	health_changed.emit(health.hp, health.max_hp)
	if health.is_dead():
		died.emit()
		return
	respawn_at(back_at)


## The world rect of the still ground he stands on right now, or an empty rect when airborne or on ground that moves
## or crumbles.
func still_ground() -> Rect2:
	var ground := _standing_on as Platform
	if not is_on_floor() or ground == null or not ground.is_still():
		return Rect2()
	return ground.world_rect()


## Shoves him away the way direction points (1 right, -1 left), like a hit's knockback but without the damage.
func knock_back(direction: float) -> void:
	velocity = Vector2(direction * combat.knockback.x, combat.knockback.y)
	_hurt_timer = combat.hurt_stun_time


## Flings him straight up, high enough to rise height pixels whether or not jump is held (a bending bamboo).
func fling_up(height: float) -> void:
	_combat.end_dive_strike()
	velocity = Vector2(velocity.x, -_motion.launch_speed(height))
	_motion.launch()


## Teaches him a skill learned from a boss, such as &"spear_charge".
func learn_skill(skill: StringName) -> void:
	_skills[skill] = true


func knows_skill(skill: StringName) -> bool:
	return _skills.has(skill)


## Raises max hearts (secret hearts); the added hearts come full.
func raise_max_hearts(count: int) -> void:
	health.raise_max(count)
	health_changed.emit(health.hp, health.max_hp)


## The platform the player last stood on (still that one mid-jump), or null before landing anywhere.
func standing_on() -> Node:
	return _standing_on


## True while he swings from a ring the Hook caught.
func is_swinging() -> bool:
	return _swing != null


## True while the Hook pulls him to a foe it caught.
func is_hook_pulling() -> bool:
	return _pull_target != null


## The ring he swings from, or null.
func hooked_ring() -> HookRing:
	return _hooked_ring


## His global position at the moment the Hook last caught a ring or a foe (a foe like the Super Guard judges a Hook by
## where it was thrown from, not where the pull ends).
func hook_caught_from() -> Vector2:
	return _hook_caught_from


## The see-through ledge he stood on as the current swing or pull started (he passes through it until that ends), or
## null when it started off the ground or from anything else. A foe like the Super Guard reads it as the Hook strikes,
## to tell a Hook thrown from a ledge.
func hook_through() -> PhysicsBody2D:
	return _hook_through


## The pose his movement alone shows (idle, run, jump, fall, dash or wall_slide), leaving out attacks and hurt.
func motion_pose() -> StringName:
	return PlayerAnimation.pick(velocity, is_on_floor(), &"", is_dashing(), _motion.is_wall_sliding())


## True during a ground or air dash.
func is_dashing() -> bool:
	return _motion.is_dashing()


## True from a dash jump (or running off a ledge mid-dash) until landing: he flies on at dash speed.
func is_dash_jumping() -> bool:
	return _motion.carries_dash()


## The side of a level wall Hopmaru touched in his last move while airborne: 1.0 right, -1.0 left, 0.0 none.
## Only level geometry counts, not enemies.
func wall_side() -> float:
	if is_on_floor():
		return 0.0
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var normal := collision.get_normal()
		var body := collision.get_collider() as CollisionObject2D
		if absf(normal.x) > 0.7 and body and body.collision_layer & Combat.WORLD_LAYER:
			return -signf(normal.x)
	return 0.0


## 1.0 when facing right, -1.0 when facing left.
func facing() -> float:
	return -1.0 if _facing_left else 1.0


## Called by the Hurtbox when an enemy attack lands. from_direction is the way the hit travels.
func take_hit(damage: int, from_direction: float = 0.0) -> void:
	if unhurtable:
		return
	if _combat.is_spear_charging():
		return  # nothing lands during a spear charge: he runs straight through
	if not health.apply_damage(damage):
		return
	var push := from_direction if from_direction != 0.0 else -facing()
	velocity = Vector2(push * combat.knockback.x, combat.knockback.y)
	_hurt_timer = combat.hurt_stun_time
	_pass_through_timer = combat.pass_through_time
	_update_enemy_collision()
	HitEffects.flash(_sprite)
	HitEffects.damage_number(get_parent(), global_position, damage, HitEffects.PLAYER_HURT_COLOR)
	HitEffects.sparks(get_parent(), global_position, push, Color(1, 0.4, 0.4))
	HitEffects.shake(get_tree(), 0.6)
	health_changed.emit(health.hp, health.max_hp)
	if health.is_dead():
		died.emit()


## True while enemies do not block the player: shortly after a hit, and for as long as the player is still inside one.
func passes_through_enemies() -> bool:
	return collision_mask & Combat.ENEMY_BODY_LAYER == 0


## Enemies block the player except during the pass-through window after a hit. When the window ends while the
## player overlaps an enemy, they stay passable until clear, so the physics never shoves them out of the enemy.
func _update_enemy_collision() -> void:
	var passing := _pass_through_timer > 0.0 or _combat.is_spear_charging() \
		or (passes_through_enemies() and _overlaps_enemy_body())
	if passing:
		collision_mask &= ~Combat.ENEMY_BODY_LAYER
	else:
		collision_mask |= Combat.ENEMY_BODY_LAYER


func _overlaps_enemy_body() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _body_shape.shape
	query.transform = _body_shape.global_transform
	query.collision_mask = Combat.ENEMY_BODY_LAYER
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## An I press keeps trying to catch something for hook_catch_window. True on the frame the Hook catches.
func _try_hook(delta: float, stunned: bool) -> bool:
	if stunned or not knows_skill(&"hook"):
		_hook_catch_left = 0.0
		return false
	if Input.is_action_just_pressed("hook"):
		_hook_catch_left = tuning.hook_catch_window
	elif _hook_catch_left <= 0.0:
		return false
	if _fire_hook():
		_hook_catch_left = 0.0
		return true
	_hook_catch_left -= delta
	return false


## The Hook (I): catches what HookAim picks the way he aims (Up held: overhead; Down held: straight down; otherwise the
## way he faces). A ring starts a swing; a foe starts a pull toward it.
## False when there is nothing to catch.
func _fire_hook() -> bool:
	var target := _hook_target()
	if target == null:
		return false
	_drop_hook()
	_hook_caught_from = global_position
	_hook_through = _see_through_ledge()
	if _hook_through:
		add_collision_exception_with(_hook_through)
	if target is HookRing:
		_hooked_ring = target
		_swing = HookSwing.new(_hooked_ring.anchor(), global_position, velocity)
		_combat.end_dive_strike()
	else:
		_pull_target = target
		_pull_left = tuning.hook_pull_time
	hooked.emit()
	return true


## What the Hook would catch right now: the nearest ring or foe in reach along his aim, in plain sight, or null. A foe
## not shown (hiding in the mist) is never caught.
func _hook_target() -> Node2D:
	var aim := Vector2(facing(), 0.0)
	if Input.is_action_pressed("move_up"):
		aim = Vector2.UP
	elif Input.is_action_pressed("move_down"):
		aim = Vector2.DOWN
	var targets: Array[Node2D] = []
	var points: Array[Vector2] = []
	for ring: HookRing in get_tree().get_nodes_in_group(HookRing.GROUP):
		if ring != _hooked_ring and not _is_own_tree_point(ring) and _in_sight(ring.anchor()):
			targets.append(ring)
			points.append(ring.anchor())
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe is Area2D and foe.is_visible_in_tree() and not foe.health.is_dead() and _in_sight(foe.global_position):
			targets.append(foe)
			points.append(foe.global_position)
	var picked := HookAim.pick(global_position, aim, points, tuning.hook_reach, tuning.hook_cone_degrees)
	return targets[picked] if picked >= 0 else null


## True for a ring hanging from the ledge he stands on: a tree's own point, which he never hooks by accident.
## Once he leaves that ledge (jumping off toward the branch), its point is fair game again.
func _is_own_tree_point(ring: HookRing) -> bool:
	return ring.ledge != null and is_on_floor() and ring.ledge == _standing_on


## The ledge he stands on when it is in SEE_THROUGH_GROUP, else null.
func _see_through_ledge() -> PhysicsBody2D:
	var ledge := _standing_on as PhysicsBody2D
	if is_on_floor() and ledge and ledge.is_in_group(SEE_THROUGH_GROUP):
		return ledge
	return null


## True when no level wall or platform stands between him and point. The ledge he stands on may be see-through.
func _in_sight(point: Vector2) -> bool:
	var excluded: Array[RID] = [get_rid()]
	var ledge := _see_through_ledge()
	if ledge:
		excluded.append(ledge.get_rid())
	var query := PhysicsRayQueryParameters2D.create(global_position, point, Combat.WORLD_LAYER, excluded)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Moves him along a swing or a pull. Returns true when it did, so the usual running and jumping sit this frame out.
## A hit knocks him off; Jump lets go of a swing with its speed and a lift, Dash lets go and dashes.
## On the frame the Hook catches (just_hooked), a Jump press is the one that comes with Up (W and the Up arrow aim and
## jump alike), so it doesn't let go.
func _hook_step(delta: float, stunned: bool, just_hooked: bool) -> bool:
	if _swing:
		if stunned:
			_let_go(false)
			return false
		if Input.is_action_just_pressed("dash"):
			_let_go(false)
			return false
		if Input.is_action_just_pressed("jump") and not just_hooked:
			_let_go(true)
			move_and_slide()
			return true
		_swing.reel(delta, tuning.hook_rope_length, tuning.hook_reel_speed)
		_swing.step(delta, signf(Input.get_axis("move_left", "move_right")), tuning.gravity, tuning.swing_pump)
		velocity = (_swing.position() - global_position) / delta
		move_and_slide()
		if get_slide_collision_count() > 0:
			_let_go(false)
		return true
	if _pull_target:
		_pull_left -= delta
		if stunned or _pull_left <= 0.0 or not is_instance_valid(_pull_target) \
				or not _pull_target.is_inside_tree():
			_pull_target = null
			_release_ledge()
			return false
		velocity = (_pull_target.global_position - global_position).normalized() * tuning.hook_pull_speed
		move_and_slide()
		if global_position.distance_to(_pull_target.global_position) <= tuning.hook_contact:
			_strike_pulled_foe()
		return true
	return false


## Lets go of the swing, flying on with its speed (and a lift upward when he jumped off).
func _let_go(lift: bool) -> void:
	velocity = _swing.velocity() + (Vector2(0.0, -tuning.swing_release_lift) if lift else Vector2.ZERO)
	_swing = null
	_hooked_ring = null
	_release_ledge()
	_motion.launch()


## The pull reaches its foe: the Hook strikes it, and he bounces back off it.
func _strike_pulled_foe() -> void:
	var direction := Combat.away_from(global_position.x, _pull_target.global_position.x, facing())
	Combat.melee_hit(_pull_target, combat.hook_strike_damage, direction, &"hook")
	velocity = Vector2(-direction * 150.0, -260.0)
	_pull_target = null
	_release_ledge()
	_motion.launch()


func _drop_hook() -> void:
	_swing = null
	_hooked_ring = null
	_pull_target = null
	_release_ledge()


## Makes the ledge he passed through solid again.
func _release_ledge() -> void:
	if _hook_through and is_instance_valid(_hook_through):
		remove_collision_exception_with(_hook_through)
	_hook_through = null


## The rope out to his ring or foe, and the glow on the ring the Hook would catch next.
func _update_hook_visuals() -> void:
	var end := Vector2.ZERO
	if _swing:
		end = _swing.anchor
	elif _pull_target and is_instance_valid(_pull_target):
		end = _pull_target.global_position
	_hook_rope.visible = end != Vector2.ZERO
	if _hook_rope.visible:
		_hook_rope.points = [global_position, end]
	var ring: HookRing = null
	if knows_skill(&"hook") and _pull_target == null:
		ring = _hook_target() as HookRing
	if ring != _lit_ring:
		if is_instance_valid(_lit_ring):
			_lit_ring.lit = false
		_lit_ring = ring
		if ring:
			ring.lit = true


## A dash tears through anything it runs into that only dashes can break (shoji screens).
func _tear_through_what_was_dashed_into() -> void:
	for i in get_slide_collision_count():
		var body := get_slide_collision(i).get_collider()
		if body and body.has_method("smash_by_dash"):
			body.smash_by_dash(facing())


func _remember_floor() -> void:
	if not is_on_floor():
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		if collision.get_normal().dot(up_direction) > 0.7:
			_standing_on = collision.get_collider() as Node
			return


func _update_combat(delta: float, stunned: bool) -> void:
	_combat.tick(delta)
	_attack_pivot.scale.x = facing()
	if not stunned and Input.is_action_just_pressed("slash"):
		_slash_or_spin()
	if not stunned and Input.is_action_just_pressed("throw") and _combat.try_throw():
		_throw_shuriken()
	if _katana.monitoring != _combat.is_slashing():
		_katana.set_deferred("monitoring", _combat.is_slashing())
	if _spin_hitbox.monitoring != _combat.is_spinning():
		_spin_hitbox.set_deferred("monitoring", _combat.is_spinning())
	_update_dash_slash()
	_update_spear_charge()
	_update_dive_strike()


## Once the dive strike is learned, Down + C in the air plunges. Once the spear charge is learned, mid-dash it is a
## spear charge on the ground and a dash slash in the air. Otherwise on the ground it slashes forward and in the air it
## spins, if an air spin is left (see AirSlashes).
func _slash_or_spin() -> void:
	if not is_on_floor() and Input.is_action_pressed("move_down") and knows_skill(&"dive_strike"):
		if _combat.try_dive_strike():
			_start_dive_strike()
	elif is_dashing() and knows_skill(&"spear_charge"):
		if _motion.is_air_dashing():
			if _combat.try_dash_slash():
				_start_dash_slash()
		elif _combat.try_spear_charge(tuning.dash_time):
			_motion.restart_dash()
			_start_spear_charge()
	elif is_on_floor():
		if _combat.try_slash():
			_start_slash()
	elif _air_slashes.can_use() and _combat.try_spin():
		_air_slashes.try_use()
		_start_spin()


func _start_spin() -> void:
	_slash_hits.clear()
	_slash_arc.hide()
	_spin_arc.rotation = 0.0
	_spin_arc.show()
	for arc: AnimatedSprite2D in _spin_arc.get_children():
		arc.play(&"swing")
	var tween := create_tween()
	tween.tween_property(_spin_arc, "rotation", TAU * facing(), combat.spin_active_time)
	tween.tween_callback(_spin_arc.hide)
	spin_slashed.emit()


func _on_spin_area_entered(area: Area2D) -> void:
	if area in _slash_hits or not area.has_method("take_hit"):
		return
	_slash_hits.append(area)
	Combat.melee_hit(area, combat.spin_damage, Combat.away_from(global_position.x, area.global_position.x, facing()),
		&"spin")


func _start_dash_slash() -> void:
	_slash_arc.hide()
	_dash_slash_arc.show()
	_dash_slash_arc.play(&"double")
	dash_slashed.emit()


func _start_spear_charge() -> void:
	_spear_hits.clear()
	_slash_arc.hide()
	_dash_slash_arc.hide()
	_spear_thrust.show()
	_spear_thrust.play(&"thrust")
	spear_charged.emit()


## For the whole spear charge, runs the spear through everything in reach: each target is struck once and tossed
## back behind him (the way he came), and anything only a dash can break is smashed.
func _update_spear_charge() -> void:
	var charging := _combat.is_spear_charging()
	if _spear_hitbox.monitoring != charging:
		_spear_hitbox.set_deferred("monitoring", charging)
	if not charging:
		_spear_thrust.hide()
		return
	if not _spear_hitbox.monitoring:
		return
	for area in _spear_hitbox.get_overlapping_areas():
		if area.has_method("smash_by_dash"):
			area.smash_by_dash(facing())
			continue
		if area in _spear_hits or not area.has_method("take_hit"):
			continue
		_spear_hits.append(area)
		Combat.melee_hit(area, combat.spear_charge_damage, facing(), &"spear_charge")
		if area.has_method("shove"):
			area.shove(-facing(), combat.spear_charge_shove)


func _start_dive_strike() -> void:
	_dive_hits.clear()
	_slash_arc.hide()
	_dive_hitbox.set_deferred("monitoring", true)
	dive_struck.emit()


## While plunging, strikes each target the katana meets below him once; on landing, bursts around his feet.
func _update_dive_strike() -> void:
	if not _combat.is_dive_striking():
		if _dive_hitbox.monitoring:
			_dive_hitbox.set_deferred("monitoring", false)
		return
	if _dive_hitbox.monitoring:
		for area in _dive_hitbox.get_overlapping_areas():
			if area in _dive_hits or not area.has_method("take_hit"):
				continue
			_dive_hits.append(area)
			Combat.melee_hit(area, combat.dive_strike_damage, facing(), &"dive_strike")
	if is_on_floor():
		_land_dive_strike()


## The landing: every target within dive_burst_radius of his feet not already struck on the way down takes the burst.
func _land_dive_strike() -> void:
	_combat.end_dive_strike()
	_dive_hitbox.set_deferred("monitoring", false)
	var feet := global_position + Vector2(0.0, _body_shape.shape.get_rect().size.y / 2.0)
	var circle := CircleShape2D.new()
	circle.radius = combat.dive_burst_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, feet)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = _dive_hitbox.collision_mask
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var area := hit.collider as Area2D
		if area == null or area in _dive_hits or not area.has_method("take_hit"):
			continue
		_dive_hits.append(area)
		Combat.melee_hit(area, combat.dive_burst_damage, Combat.away_from(feet.x, area.global_position.x, facing()),
			&"dive_strike")
	HitEffects.sparks(get_parent(), feet, 0.0, Color(0.85, 0.9, 1.0), 14)
	HitEffects.shake(get_tree(), 0.35)
	dive_landed.emit()


## Sizes the spear hitbox to reach spear_charge_reach ahead of Hopmaru's center.
func _fit_spear_hitbox() -> void:
	var shape_node: CollisionShape2D = $AttackPivot/SpearHitbox/CollisionShape2D
	var shape := (shape_node.shape as RectangleShape2D).duplicate() as RectangleShape2D
	var near := 8.0
	shape.size.x = combat.spear_charge_reach - near
	shape_node.shape = shape
	shape_node.position.x = near + shape.size.x / 2.0


## Keeps the dash slash hitbox watching for the whole move, and strikes whatever is inside it once per strike.
## Overlaps are polled rather than signalled, so a target that stays inside is struck again by the second strike.
func _update_dash_slash() -> void:
	if _dash_slash_hitbox.monitoring != _combat.is_dash_slashing():
		_dash_slash_hitbox.set_deferred("monitoring", _combat.is_dash_slashing())
	var strike := _combat.dash_slash_strike()
	if strike != _dash_slash_strike:
		_dash_slash_strike = strike
		_dash_slash_hits.clear()
	if strike < 0 or not _dash_slash_hitbox.monitoring:
		return
	for area in _dash_slash_hitbox.get_overlapping_areas():
		if area.has_method("smash_by_dash"):
			area.smash_by_dash(facing())
			continue
		if area in _dash_slash_hits or not area.has_method("take_hit"):
			continue
		_dash_slash_hits.append(area)
		Combat.melee_hit(area, combat.dash_slash_damage, facing(), &"dash_slash")


## Sizes the dash slash hitbox to reach dash_slash_reach ahead of Hopmaru's center.
func _fit_dash_slash_hitbox() -> void:
	var shape_node: CollisionShape2D = $AttackPivot/DashSlashHitbox/CollisionShape2D
	var shape := shape_node.shape as RectangleShape2D
	var near := 8.0
	shape.size.x = combat.dash_slash_reach - near
	shape_node.position.x = near + shape.size.x / 2.0


func _start_slash() -> void:
	_slash_hits.clear()
	_slash_arc.show()
	_slash_arc.play(&"swing")


func _throw_shuriken() -> void:
	var star: Projectile = ShurikenScene.instantiate()
	star.launch(facing(), combat.shuriken_speed, combat.shuriken_range, combat.shuriken_damage)
	star.global_position = global_position + Vector2(THROW_OFFSET.x * facing(), THROW_OFFSET.y)
	get_parent().add_child(star)


func _on_katana_area_entered(area: Area2D) -> void:
	if area in _slash_hits or not area.has_method("take_hit"):
		return
	_slash_hits.append(area)
	Combat.melee_hit(area, combat.slash_damage, facing(), &"slash")


func _update_sprite() -> void:
	_sprite.flip_h = _facing_left
	var pose := &"hurt" if _hurt_timer > 0.0 else _combat.attack_pose()
	_sprite.play(PlayerAnimation.pick(velocity, is_on_floor(), pose, is_dashing(), _motion.is_wall_sliding()))
	var blink_off := health.is_invulnerable() and int(Time.get_ticks_msec() / (BLINK_STEP * 1000.0)) % 2 == 0
	_sprite.modulate.a = 0.35 if blink_off else 1.0
