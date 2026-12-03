# ABOUTME: Shared combat constants: physics layers for attacks and the method name targets implement.
# ABOUTME: Anything with take_hit(damage: int) on the HITTABLE layer can be struck by the katana or a shuriken.
class_name Combat
extends RefCounted

## Platforms, walls and the player body live on layer 1.
const WORLD_LAYER := 1
## Targets (training dummies, later enemies) live on layer 3.
const HITTABLE_LAYER := 4
