class_name VitalsView
extends Label
## Plain text with the health, armor and lost limbs of [member body], for testing.

@export var body: FighterBody
@export var title: String


func _process(_delta: float) -> void:
	var vitals: Vitals = body.vitals
	if vitals == null:
		return
	var lines: PackedStringArray = [
		"%s: health %d / %d" % [title, ceili(vitals.health), roundi(body.rules.health)]
	]
	if vitals.is_dead():
		lines[0] = "%s: dead" % title
	elif vitals.bleeding > 0.0:
		lines[0] += "    bleeding"
	if not vitals.is_dead():
		lines[0] += _describe_state()
	if vitals.shield > 0.0:
		lines.append("Shield %d" % ceili(vitals.shield))
	for zone: BodyZone in BodyZone.all():
		var strength: float = body.character.armor_strengths[zone.id]
		if not vitals.has(zone.id):
			lines.append("%s: gone" % zone.label)
		elif strength > 0.0:
			var left: float = vitals.armor[zone.id]
			var state: String = "%d / %d" % [ceili(left), ceili(strength)]
			lines.append("%s armor: %s" % [zone.label, state if left > 0.0 else "broken"])
	text = "\n".join(lines)


func _describe_state() -> String:
	var state: String = ""
	var dummy: Dummy = body.get_parent() as Dummy
	if dummy != null and dummy.stamina != null:
		state = "    stamina %d" % roundi(dummy.stamina.amount)
	if body.is_rolling():
		return state + "    rolls, cannot be hit"
	if body.is_down():
		return state + "    knocked down"
	if body.is_staggered():
		return state + "    staggered"
	if body.is_guarding():
		return state + "    blocks"
	return state
