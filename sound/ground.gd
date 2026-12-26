class_name Ground
extends RefCounted
## Knows what the ground is made of: snow, or stone, bone and wood.

## Bodies of the maps with nothing soft on them, by the start of their names.
const HARD: Array[String] = [
	"ArchTop", "Tower", "Ledge", "Monolith", "Rib", "SpanRib", "HunterStand", "Bridge", "Bone",
]
const LOOKS_UP: float = 6.0
const LOOKS_DOWN: float = 14.0


## Returns whether [param place], where [param near] is, is on something hard.
static func is_hard(near: Node2D, place: Vector2) -> bool:
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		place - Vector2(0.0, LOOKS_UP), place + Vector2(0.0, LOOKS_DOWN), 1
	)
	var hit: Dictionary = near.get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and is_hard_body(hit["collider"])


static func is_hard_body(ground: Object) -> bool:
	if not ground is Node:
		return false
	var name: String = (ground as Node).name
	return HARD.any(func(start: String) -> bool: return name.begins_with(start))
