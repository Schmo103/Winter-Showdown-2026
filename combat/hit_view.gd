class_name HitView
extends Node2D
## Shows what the fighting is worked out with: the shapes that can be hit, the line of each weapon,
## where a blow is aimed, and what a block covers. Every blow that lands stops the game for a moment
## and says what was hit and why. Put one in the level. A key turns it on and off.

const KEY: Key = KEY_B
## How long the game stops at each blow, in milliseconds.
const FREEZE_MSEC: int = 1100
## Ticks from a blow until the game stops, so that what is drawn has caught up with it.
const SETTLE_TICKS: int = 2
const OPEN: Color = Color(1.0, 0.45, 0.35)
const PLAIN: Color = Color(1.0, 0.85, 0.3)
const COVERED: Color = Color(0.4, 0.8, 1.0)
const BLADE: Color = Color(1.0, 1.0, 1.0)
const AIM: Color = Color(0.5, 1.0, 0.5)
const INK: Color = Color(0.03, 0.04, 0.08, 0.85)
const FONT_SIZE: int = 32
const FONT_SCALE: float = 0.26

var _is_on: bool = false
var _blow: Blow
var _reason: String = ""
var _hit_body: FighterBody
var _ticks_left: int = -1
var _frozen_since: int = -1


func _ready() -> void:
	z_index = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# After every blow of the tick has landed.
	process_physics_priority = 20
	for node: Node in get_tree().get_nodes_in_group(FighterBody.GROUP):
		watch(node as FighterBody)


func _exit_tree() -> void:
	let_go()


## Also shows the blows that land on [param fighter], for one who came after this view.
func watch(fighter: FighterBody) -> void:
	fighter.was_hit.connect(_on_hit.bind(fighter))


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY:
		turn_on(not _is_on)


func turn_on(on: bool) -> void:
	_is_on = on
	let_go()
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _ticks_left < 0:
		return
	_ticks_left -= 1
	if _ticks_left < 0:
		get_tree().paused = true
		_frozen_since = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if _frozen_since >= 0 and Time.get_ticks_msec() - _frozen_since > FREEZE_MSEC:
		let_go()
	if _is_on:
		queue_redraw()


## Lets the game go on if a blow stopped it.
func let_go() -> void:
	if _frozen_since >= 0:
		get_tree().paused = false
	_frozen_since = -1
	_ticks_left = -1
	_blow = null
	_hit_body = null


func _on_hit(blow: Blow, outcome: Vitals.Outcome, _was_blocked: bool, who: FighterBody) -> void:
	if not _is_on or _frozen_since >= 0:
		return
	_blow = blow
	_hit_body = who
	_reason = _explain(blow, outcome, who)
	_ticks_left = SETTLE_TICKS


## Says in a few words what became of [param blow], and why.
func _explain(blow: Blow, outcome: Vitals.Outcome, who: FighterBody) -> String:
	var part: String = BodyZone.all()[blow.zone].label
	var needed: GuardStance.Id = who.get_stance_for(blow.zone, blow.point, blow.kind)
	var needed_name: String = GuardStance.NAMES[needed].to_lower()
	var guard: String = GuardStance.NAMES[who.stance].to_lower()
	match blow.result:
		Blow.Result.PARRIED:
			return "PARRIED\n%s, guarded %s just in time" % [part, guard]
		Blow.Result.BROKE_GUARD:
			return "GUARD BROKEN\na kick opens every stance"
		Blow.Result.BLOCKED:
			if who.is_guarding():
				return "BLOCKED\n%s, guarded %s" % [part, guard]
			return "CLASHED\nweapon met weapon"
	var text: String = "HIT\n%s" % part
	if outcome.stopped > outcome.health_lost:
		text = "ARMOR HIT\n%s, armor took %.0f of %.0f" % [part, outcome.stopped, blow.total()]
	if not who.is_guarding():
		return text
	if not who.is_facing(blow.attacker):
		return text + ", from behind the guard"
	return text + ", needs %s guard" % needed_name


func _draw() -> void:
	if not _is_on:
		return
	for node: Node in get_tree().get_nodes_in_group(FighterBody.GROUP):
		var fighter: FighterBody = node as FighterBody
		if not fighter.is_dead():
			_draw_fighter(fighter)
	if _blow != null and is_instance_valid(_hit_body):
		draw_circle(_blow.point, 3.4, INK)
		draw_circle(_blow.point, 2.2, BLADE)
		var top: Vector2 = _hit_body.character.global_position
		_write(_reason, top + Vector2(0.0, -132.0 * _hit_body.get_size()), BLADE)


func _draw_fighter(fighter: FighterBody) -> void:
	for zone: BodyZone in BodyZone.all():
		var line: PackedVector2Array = fighter.get_zone_line(zone)
		if line.is_empty():
			continue
		var color: Color = PLAIN
		if fighter.is_guarding():
			var is_covered: bool = fighter.covers(zone.id, fighter.get_zone_place(zone.id))
			color = COVERED if is_covered else OPEN
		var is_struck: bool = _blow != null and _hit_body == fighter and _blow.zone == zone.id
		_draw_capsule(line, zone.radius * fighter.get_size(), color, 0.75 if is_struck else 0.16)
	var unit: float = fighter.character.get_leg_length() * fighter.get_size()
	var ground: Vector2 = fighter.character.global_position
	if fighter.is_guarding():
		for border: float in [fighter.rules.stance_borders.x, fighter.rules.stance_borders.y]:
			var from: Vector2 = ground + Vector2(-30.0, -border * unit)
			draw_dashed_line(from, from + Vector2(60.0, 0.0), Color(COVERED, 0.7), 0.8, 3.0)
		_write(GuardStance.NAMES[fighter.stance], ground + Vector2(0.0, 12.0), COVERED)
	var weapon: PackedVector2Array = fighter.character.get_weapon_line()
	if not weapon.is_empty():
		draw_line(weapon[0], weapon[1], INK, 2.6)
		draw_line(weapon[0], weapon[1], BLADE, 1.2)
	if fighter.is_swinging() or fighter.character.aim_layer.aim_at != Vector2.INF:
		var goal: Vector2 = fighter.get_aim()
		draw_line(goal - Vector2(4.0, 0.0), goal + Vector2(4.0, 0.0), AIM, 1.0)
		draw_line(goal - Vector2(0.0, 4.0), goal + Vector2(0.0, 4.0), AIM, 1.0)


func _draw_capsule(line: PackedVector2Array, radius: float, color: Color, fill: float) -> void:
	var along: float = (line[1] - line[0]).angle()
	var edge: PackedVector2Array = []
	for step: int in 9:
		edge.append(line[1] + Vector2.from_angle(along - PI * 0.5 + PI * step / 8.0) * radius)
	for step: int in 9:
		edge.append(line[0] + Vector2.from_angle(along + PI * 0.5 + PI * step / 8.0) * radius)
	draw_colored_polygon(edge, Color(color, fill))
	edge.append(edge[0])
	draw_polyline(edge, Color(color, 0.95), 0.8, true)


func _write(text: String, place: Vector2, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var row: float = 0.0
	for line: String in text.split("\n"):
		var width: float = font.get_string_size(
			line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE
		).x
		var at: Vector2 = place + Vector2(-width * 0.5, row) * FONT_SCALE
		draw_set_transform(at, 0.0, Vector2.ONE * FONT_SCALE)
		draw_string_outline(
			font, Vector2.ZERO, line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, 12, INK
		)
		draw_string(font, Vector2.ZERO, line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, color)
		row += FONT_SIZE * 1.15
	draw_set_transform(Vector2.ZERO)
