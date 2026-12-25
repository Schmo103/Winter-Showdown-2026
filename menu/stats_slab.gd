class_name StatsSlab
extends Control
## A slab under a character on the join screen that says what their weapon and their body are like.
##
## The longer a blade, the better: a whole one is the best there is, and the shortest one the worst.

const RULES: CombatRules = preload("res://combat/combat_rules.tres")
## Room for what of the slab reaches over its edges, as the rest is cut off while it opens.
const EDGE: float = 4.0
const SIDE: float = 20.0
const WEAPON_AT: float = 31.0
const TITLE_SIZE: int = 25
const TEXT_SIZE: int = 18
const ROW_HIGH: float = 20.5
## From the base line of a heading to that of its first row, and from the last row to the next heading.
const AFTER_HEADING: float = 22.0
const BEFORE_HEADING: float = 29.0
const LINE_AFTER: float = 7.0
## Where the blades start, how long and high the longest is, and how long the shortest.
const BLADE_FROM: float = 104.0
const BLADE_LONG: float = 88.0
const BLADE_HIGH: float = 10.0
const SHORTEST: float = 0.16
## No blade at all is drawn for less than this.
const NOTHING: float = 0.02
const TIP: float = 8.0
const INK: float = 2.0
const GROOVE: Color = Color(0.13, 0.13, 0.17)
const STEEL: Color = Color(0.62, 0.68, 0.76)
const STEEL_SHADE: Color = Color(0.36, 0.4, 0.49)
const CHANGE_TIME: float = 0.18
## What is at least this share of the way from the worst to the best is called medium, and high.
const MEDIUM_FROM: float = 0.22
const HIGH_FROM: float = 0.6
## A light blow that lands sooner than the first one is fast, and one later than the second one slow.
const FAST_BELOW: float = 0.585
const SLOW_ABOVE: float = 0.625


## One line with a blade.
class Row:
	extends RefCounted
	var title: String
	var value: String
	## How long the blade is, as a share of the longest.
	var share: float

	## [param good] says where it is between the worst, 0, and the best, 1.
	func _init(title_now: String, value_now: String, good: float) -> void:
		title = title_now
		value = value_now
		share = lerpf(SHORTEST, 1.0, clampf(good, 0.0, 1.0))


static var _all: Array[WeaponFacts] = []

var _weapon: WeaponFacts
var _body: BodyFacts
var _weapon_rows: Array[Row] = []
var _body_rows: Array[Row] = []
## The blades of the character before, which grow or shrink to the new ones.
var _from: PackedFloat32Array = []
var _changed: float = 1.0
var _change: Tween
var _shown: CharacterDefinition


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param definition].
func show_character(definition: CharacterDefinition) -> void:
	if definition == _shown:
		return
	_shown = definition
	if _all.is_empty():
		_all = WeaponFacts.read_all(RULES)
	var now: PackedFloat32Array = []
	for index: int in _weapon_rows.size() + _body_rows.size():
		now.append(_share_of(index))
	_from = now
	_weapon = WeaponFacts.read(RULES, definition)
	_body = _measure(definition)
	_weapon_rows = _make_weapon_rows()
	_body_rows = _make_body_rows()
	if _change != null:
		_change.kill()
	_change = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_change.tween_method(_set_changed, 0.0, 1.0, CHANGE_TIME)
	_set_changed(0.0)


func _set_changed(value: float) -> void:
	_changed = value
	queue_redraw()


## Builds the fighter for a moment to see what armor it wears.
func _measure(definition: CharacterDefinition) -> BodyFacts:
	var fighter: DamageableCharacter = DamageableCharacter.new()
	fighter.rules = RULES
	fighter.definition = definition
	fighter.hide()
	add_child(fighter)
	# Like at the start of a round. Only the second time it knows its bones, and with them its size.
	fighter.restore()
	var facts: BodyFacts = BodyFacts.read(fighter)
	remove_child(fighter)
	fighter.queue_free()
	return facts


func _make_weapon_rows() -> Array[Row]:
	if _weapon == null:
		return []
	var push: float = _rank(func(facts: WeaponFacts) -> float: return facts.knockback)
	var push_word: String = "Low"
	if push >= HIGH_FROM:
		push_word = "High"
	elif push >= MEDIUM_FROM:
		push_word = "Medium"
	var speed_word: String = "Medium"
	if _weapon.light_time < FAST_BELOW:
		speed_word = "Fast"
	elif _weapon.light_time > SLOW_ABOVE:
		speed_word = "Slow"
	return [
		Row.new(
			"Reach", str(roundi(_weapon.reach)),
			_rank(func(facts: WeaponFacts) -> float: return facts.reach)
		),
		Row.new(
			"Light hit", _describe_span(_weapon.light_damage),
			_rank(func(facts: WeaponFacts) -> float: return facts.light_damage.y)
		),
		Row.new(
			"Heavy hit", _describe_span(_weapon.heavy_damage),
			_rank(func(facts: WeaponFacts) -> float: return facts.heavy_damage.y)
		),
		Row.new(
			"Speed", speed_word, _rank(func(facts: WeaponFacts) -> float: return -facts.light_time)
		),
		Row.new("Knockback", push_word, push),
	]


func _make_body_rows() -> Array[Row]:
	var small: float = BodySize.LIMITS.x
	var large: float = BodySize.LIMITS.y
	var least: float = RULES.health_for(small)
	var slowest: float = 1.0 - RULES.burden_for(large, 1.0)
	var fastest: float = 1.0 - RULES.burden_for(small, 0.0)
	var armor: Row = Row.new("Armor", "%d%%" % roundi(_body.armor * 100.0), 0.0)
	# Here nothing is really nothing.
	armor.share = minf(_body.armor, 1.0)
	return [
		Row.new(
			"Health", str(roundi(_body.health)),
			inverse_lerp(least, RULES.health_for(large), _body.health)
		),
		armor,
		Row.new(
			"Moves", "%d%%" % roundi(_body.speed * 100.0), inverse_lerp(slowest, fastest, _body.speed)
		),
	]


## Returns where the weapon is between the worst, 0, and the best, 1, of all weapons in what
## [param pick] returns for one.
func _rank(pick: Callable) -> float:
	var all: Array = _all.map(pick)
	return inverse_lerp(all.min(), all.max(), pick.call(_weapon))


func _describe_span(span: Vector2) -> String:
	return "%d - %d" % [roundi(span.x), roundi(span.y)]


## Returns how long the blade of a row is now. Those of the body come after those of the weapon.
func _share_of(index: int) -> float:
	var is_weapon: bool = index < _weapon_rows.size()
	var row: Row = _weapon_rows[index] if is_weapon else _body_rows[index - _weapon_rows.size()]
	return lerpf(_from[index] if index < _from.size() else 0.0, row.share, _changed)


func _draw() -> void:
	if _body == null:
		return
	draw_style_box(get_theme_stylebox(&"panel", &"PanelContainer"), Rect2(EDGE, 0.0, size.x - EDGE * 2.0, SeatPanel.STATS_HIGH - EDGE))
	var base: float = WEAPON_AT
	if _weapon != null:
		_write_heading(base, _weapon.name, _weapon.describe_types())
		base = _draw_rows(base + AFTER_HEADING, _weapon_rows, 0)
		_write(base, "Combo", Ink.FADED)
		_write(base, _weapon.describe_combo(), Ink.CREAM, true)
		_draw_line(base + LINE_AFTER)
		base += BEFORE_HEADING
	_write_heading(base, "Body", _body.describe())
	_draw_rows(base + AFTER_HEADING, _body_rows, _weapon_rows.size())


## Draws [param rows] from [param base] down. Returns the base line of what comes next.
func _draw_rows(base: float, rows: Array[Row], first: int) -> float:
	for index: int in rows.size():
		_write(base, rows[index].title, Ink.FADED)
		_write(base, rows[index].value, Ink.CREAM, true)
		var top: float = base - TEXT_SIZE * 0.3 - BLADE_HIGH * 0.5
		_draw_blade(Vector2(BLADE_FROM, top), _share_of(first + index))
		base += ROW_HIGH
	return base


func _write_heading(base: float, text: String, note: String) -> void:
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(SIDE, base), text, TITLE_SIZE)
	Ink.draw_text(
		self, Ink.TITLE_FONT, Vector2(size.x - SIDE, base), note, TITLE_SIZE, Ink.FROST,
		HORIZONTAL_ALIGNMENT_RIGHT
	)


## Writes on the left, or up to the right side.
func _write(base: float, text: String, color: Color, on_right: bool = false) -> void:
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(size.x - SIDE if on_right else SIDE, base), text, TEXT_SIZE, color,
		HORIZONTAL_ALIGNMENT_RIGHT if on_right else HORIZONTAL_ALIGNMENT_LEFT
	)


## Draws a scratch across the slab at [param y].
func _draw_line(y: float) -> void:
	var from: Vector2 = Vector2(SIDE, y)
	var to: Vector2 = Vector2(size.x - SIDE, y)
	draw_line(from, to, Ink.BLACK, 2.0)
	draw_line(from + Vector2(0.0, 1.5), to + Vector2(0.0, 1.5), STEEL_SHADE, 1.0)


## Draws a blade in a groove that is as long as the longest one.
func _draw_blade(place: Vector2, share: float) -> void:
	draw_colored_polygon(_shape(place, BLADE_LONG, INK), Ink.BLACK)
	draw_colored_polygon(_shape(place, BLADE_LONG), GROOVE)
	var long: float = BLADE_LONG * share
	if share < NOTHING:
		return
	draw_colored_polygon(_shape(place, long, INK * 0.5), Ink.BLACK)
	draw_colored_polygon(_shape(place, long), STEEL_SHADE)
	# The light comes from above, so the lower half stays dark.
	draw_colored_polygon(
		[
			place, place + Vector2(maxf(long - TIP, 1.0), 0.0),
			place + Vector2(maxf(long, TIP), BLADE_HIGH * 0.5), place + Vector2(0.0, BLADE_HIGH * 0.5),
		],
		STEEL
	)


## Returns a blade that is [param long], with its point, and [param grown] bigger on all sides.
func _shape(place: Vector2, long: float, grown: float = 0.0) -> PackedVector2Array:
	var body: float = maxf(long - TIP, 1.0)
	return [
		place + Vector2(-grown, -grown), place + Vector2(body + grown * 0.5, -grown),
		place + Vector2(maxf(long, TIP) + grown * 1.5, BLADE_HIGH * 0.5),
		place + Vector2(body + grown * 0.5, BLADE_HIGH + grown),
		place + Vector2(-grown, BLADE_HIGH + grown),
	]
