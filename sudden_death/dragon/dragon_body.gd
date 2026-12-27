class_name DragonBody
extends FighterBody
## What of a [Dragon] can be hurt. No blow stops it or throws it down, and nothing comes off.

const BLOOD_AT_DEATH: int = 40


func _physics_process(delta: float) -> void:
	if vitals == null:
		return
	if _splatter == null:
		_splatter = Splatter.find(self)
	if vitals.step(delta, rules):
		_die(Vector2.ZERO, BodyZone.Id.TORSO, get_zone_place(BodyZone.Id.TORSO))
	_show_bleeding(delta)


func take(blow: Blow) -> void:
	if is_dead():
		return
	blow.defender = self
	var goes_on: bool = false
	if blow.attacker != null:
		blow.attacker.combo.land(blow.clip, self)
		goes_on = blow.attacker.combo.get_next() >= 0
		if not goes_on and rules.attacks.find_drawn(blow.clip) == null and _is_ram(blow):
			blow.bounce = rules.body_bounce
		_pause(blow, rules.hit_pause)
	var outcome: Vitals.Outcome = vitals.take(blow, false, rules)
	_show_blow(blow, outcome, false)
	character.flash(blow.zone, HIT_FLASH)
	_show_cue(blow.point, FightCues.HIT, WOUND_SIZE / get_size(), "", FightCues.Shape.BURST, blow.direction)
	if outcome.died:
		_die(blow.direction * blow.push, blow.zone, blow.point)
	elif blow.attacker != null and blow.kind != AttackBook.Kind.KICK:
		blow.attacker.recover_from(blow)
	was_hit.emit(blow, outcome, false)


func rise(_is_face_down: bool) -> void:
	pass


func _die(_push: Vector2, _zone: int, point: Vector2) -> void:
	_body.collision_layer = 0
	if _splatter != null:
		_splatter.bleed(point, Vector2(0.0, -160.0), BLOOD_AT_DEATH, 2.4, 2.0)
	died.emit()
