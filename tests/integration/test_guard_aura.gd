# ABOUTME: Integration tests for guarded foes: the GuardAura shell that shows a foe's guard is up, and the BLOCK effect
# ABOUTME: (HitEffects.blocked) that confirms a hit struck home but did no damage. Any foe with a guard can use both.
extends GutTest

const AT := Vector2(300, 200)

var aura: GuardAura


func before_each() -> void:
	aura = GuardAura.new()
	aura.position = AT
	add_child_autofree(aura)


func after_each() -> void:
	for group in ["damage_numbers", "hit_sparks"]:
		for node in get_tree().get_nodes_in_group(group):
			node.free()


func _block_words() -> Array[Node]:
	return get_tree().get_nodes_in_group("damage_numbers").filter(
		func(label: Node) -> bool: return (label as Label).text == "BLOCK")


func _block_flashes() -> Array[Node]:
	return get_tree().get_nodes_in_group("hit_sparks").filter(func(node: Node) -> bool: return node is BlockFlash)


func test_a_blocked_hit_says_block_over_the_target() -> void:
	HitEffects.blocked(self, AT, 1.0)
	var words := _block_words()
	assert_eq(words.size(), 1)
	var label := words[0] as Label
	assert_almost_eq(label.global_position.x + label.size.x * label.scale.x / 2.0, AT.x, 1.0, "centered over it")
	assert_lt(label.global_position.y, AT.y, "above it")
	assert_ne(label.modulate, HitEffects.ENEMY_HURT_COLOR, "not a damage number's color")


func test_a_blocked_hit_flashes_a_deflecting_arc_on_the_striker_s_side() -> void:
	HitEffects.blocked(self, AT, 1.0)
	var flashes := _block_flashes()
	assert_eq(flashes.size(), 1)
	assert_lt((flashes[0] as Node2D).global_position.x, AT.x, "a hit pushing right came from the left")
	HitEffects.blocked(self, AT, -1.0)
	assert_gt((_block_flashes()[1] as Node2D).global_position.x, AT.x)


func test_the_deflecting_arc_fades_and_frees_itself() -> void:
	HitEffects.blocked(self, AT, 1.0)
	await wait_seconds(BlockFlash.LIFETIME + 0.1)
	assert_eq(_block_flashes().size(), 0)


func test_the_aura_is_hidden_until_the_guard_goes_up() -> void:
	await wait_physics_frames(2)
	assert_false(aura.visible)


func test_the_aura_shows_while_the_guard_is_up_and_fades_when_it_drops() -> void:
	aura.guarded = true
	await wait_seconds(GuardAura.FADE_TIME + 0.05)
	assert_true(aura.visible)
	assert_almost_eq(aura.modulate.a, 1.0, 0.01)
	aura.guarded = false
	await wait_seconds(GuardAura.FADE_TIME + 0.05)
	assert_false(aura.visible)


func test_blocking_flashes_the_shell_and_says_block() -> void:
	aura.guarded = true
	await wait_seconds(GuardAura.FADE_TIME + 0.05)
	aura.block(self, -1.0)
	assert_gt(aura.flash_amount(), 0.9, "the shell flashes")
	assert_eq(_block_words().size(), 1)
	assert_eq(_block_flashes().size(), 1)
	await wait_seconds(GuardAura.FLASH_TIME + 0.05)
	assert_eq(aura.flash_amount(), 0.0)
	assert_true(aura.visible, "the guard is still up")


func test_a_block_with_the_guard_down_shows_the_shell_for_its_flash_only() -> void:
	aura.block(self, 1.0)
	await wait_physics_frames(1)
	assert_true(aura.visible, "the shell shows what stopped the hit")
	await wait_seconds(GuardAura.FLASH_TIME + 0.05)
	assert_false(aura.visible)
