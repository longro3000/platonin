# ABOUTME: The Super Guard's armor as pure rules: katana attacks and side hooks are blocked, shuriken chip him,
# ABOUTME: and only a hook from above hurts him fully and knocks him off balance.
class_name SuperGuardRules
extends RefCounted

## Attack kinds his armor stops from any side.
const BLOCKED: Array[StringName] = [&"slash", &"spin", &"dash_slash", &"spear_charge", &"dive_strike"]


## True when his armor stops a hit of this kind. A hook is only stopped from the side.
static func blocks(kind: StringName, hook_from_above: bool) -> bool:
	if kind == &"hook":
		return not hook_from_above
	return kind in BLOCKED


## Hearts of damage a hit of this kind deals, 0 when it is blocked.
static func damage_for(kind: StringName, base_damage: int, hook_from_above: bool) -> int:
	return 0 if blocks(kind, hook_from_above) else base_damage


## True when a hit of this kind staggers him.
static func staggers(kind: StringName, hook_from_above: bool) -> bool:
	return kind == &"hook" and hook_from_above
