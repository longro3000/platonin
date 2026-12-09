# ABOUTME: The temple monk's guard rules, pure: while aware and not staggered he blocks the katana attacks and shuriken
# ABOUTME: that strike his front; the Hook and the dive strike get through, and the Hook breaks his guard.
class_name MonkGuard
extends RefCounted

## What his front blocks: every katana attack that comes at him along the ground, and shuriken.
const BLOCKED := [&"slash", &"spin", &"dash_slash", &"spear_charge", &"shuriken"]


## True when his guard stops a hit of this kind. from_direction is the way the hit pushes (the way its striker
## faces), so it came from his front when it pushes against his facing; a hit with no push counts as from the front.
static func blocks(kind: StringName, from_direction: float, facing: float, aware: bool, broken: bool) -> bool:
	if not aware or broken or kind not in BLOCKED:
		return false
	return from_direction == 0.0 or signf(from_direction) == -facing


## True when a hit of this kind knocks his guard down for a while.
static func breaks_guard(kind: StringName) -> bool:
	return kind == &"hook"
