class_name SwiftGroundProfile
extends GroundProfile
## Finds the same ground as [GroundProfile], but asks the physics directly and with the same question
## object every time. All fighters together look at the ground more than a hundred times a tick.

## The highest ground anywhere near, in rig space. What is above that is out of the ground.
var top: float = NONE
## Whoever stands on the ground.
var character: DamageableCharacter
## How often it really looked, to tell when there is something new.
var looks: int = 0

## Where it looked last and what else the answer depends on. The ground itself never moves.
var _seen_from: Array = []
var _query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()


func look(context: MotionContext, mask: int) -> void:
	if not character.sees_real_ground():
		super(context, mask)
		_seen_from.clear()
	else:
		var from: Array = [context.rig_to_world, context.leg_length, mask, context.input.on_floor]
		if _is_found and from == _seen_from:
			return
		_seen_from = from
		_look_directly(context, mask)
	looks += 1
	top = NONE
	for spot: int in SPOTS:
		top = minf(top, _heights[spot])


func _look_directly(context: MotionContext, mask: int) -> void:
	_reach = REACH * context.leg_length
	_rig_to_world = context.rig_to_world
	_world_to_rig = context.rig_to_world.affine_inverse()
	_heights.resize(SPOTS)
	_edges.resize(SPOTS)
	_edges.fill(0.5)
	var space: PhysicsDirectSpaceState2D = character.get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = _query
	query.collision_mask = mask
	if character.body != null:
		query.exclude = [character.body.get_rid()]
	var above: float = -ABOVE * context.leg_length
	var below: float = BELOW * context.leg_length
	for spot: int in SPOTS:
		var x: float = lerpf(-_reach, _reach, float(spot) / (SPOTS - 1))
		query.from = _rig_to_world * Vector2(x, above)
		query.to = _rig_to_world * Vector2(x, below)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			_heights[spot] = NONE
		else:
			var place: Vector2 = hit["position"]
			_heights[spot] = (_world_to_rig * place).y
	for spot: int in SPOTS - 1:
		if _breaks_off(spot):
			_edges[spot] = _find_edge(spot, context, mask)
	if context.input.on_floor and _heights.count(NONE) == SPOTS:
		_heights.fill(0.0)
	_remember_shape()
