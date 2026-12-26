@tool
class_name DragonCharacter
extends DamageableCharacter
## The drawing of a [Dragon]. It has other parts than a fighter and wears nothing that could come off.

## The bones that the middle of each part of it goes along, and the places on them where it starts and ends.
## The neck and the tail count as legs: a blow there does less.
const LINES: Dictionary[int, Array] = {
	BodyZone.Id.HEAD: [&"head", Vector2(0.0, -8.0), &"head", Vector2(9.0, -11.0)],
	BodyZone.Id.TORSO: [&"body", Vector2(12.0, -1.0), &"tail_1", Vector2.ZERO],
	BodyZone.Id.NEAR_THIGH: [&"neck_1", Vector2.ZERO, &"head", Vector2.ZERO],
	BodyZone.Id.NEAR_SHIN: [&"tail_1", Vector2.ZERO, &"tail_4", Vector2.ZERO],
}


## How it holds itself. The way it turns around is shown with it.
var posture: DragonPosture


func has_zone(zone: int) -> bool:
	return LINES.has(zone)


func get_zone_bone(zone: int) -> StringName:
	return LINES[zone][0] if LINES.has(zone) else &""


func get_zone_line(zone: int) -> PackedVector2Array:
	if not LINES.has(zone) or _bones.is_empty():
		return []
	var line: Array = LINES[zone]
	return [get_bone(line[0]).to_global(line[1]), get_bone(line[2]).to_global(line[3])]


func _move_bones() -> void:
	super()
	if posture != null and posture.turn > 0.0 and posture.turn < 1.0:
		DragonTurn.show(_context.bones_parent_first, _bones, posture.turn)


func has_human_body() -> bool:
	return false


## Nothing about the drawing changes in a fight, so there is nothing to build again.
func restore() -> void:
	if _rig_root == null or _rebuild_queued:
		_rebuild()
		return
	hit_layer.reset()
	recoil.reset()
	open_for = 0.0
	_put_out()
	rebuilt.emit()


func mark(
	_zone: int, _kind: StringName, _point: Vector2, _way: Vector2, _size: float, _on_plate: bool = false
) -> void:
	pass


## All of it lights up when it is hit.
func _sort_parts() -> void:
	_zone_parts.clear()
	var parts: Array = _own.parts.filter(func(part: BodyPart) -> bool: return part is FilledPart)
	for zone: BodyZone in BodyZone.all():
		_zone_parts.append(parts)


func _find_armor() -> void:
	body_size = 1.0
	_plates.clear()
	_mail.clear()
	_under.clear()
	armor_strengths.resize(BodyZone.COUNT)
	armor_strengths.fill(0.0)
	armor_weights.resize(BodyZone.COUNT)
	armor_weights.fill(0.0)
	for zone: BodyZone in BodyZone.all():
		_plates.append([])
		_mail.append([])


func _add_stumps() -> void:
	_stumps.clear()
