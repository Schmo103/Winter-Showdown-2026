class_name WeaponSlab
extends Control
## A slab under a character on the join screen that says what their weapon is like: its type, how far it
## reaches, what it does and how fast, and its combo. The longer a blade, the better, and a whole one
## is the best weapon of all for that.

const RULES: CombatRules = preload("res://combat/combat_rules.tres")
const SIDE: float = 17.0
const NAME_AT: float = 28.0
const TRAIT_AT: float = 45.0
const FIRST_ROW_AT: float = 63.0
const ROW_HIGH: float = 16.5
const COMBO_AT: float = 146.0
const NAME_SIZE: int = 23
const TEXT_SIZE: int = 16
const SMALL_SIZE: int = 15
## Where the blades of the rows start and how long and high the longest is.
const BLADE_FROM: float = 88.0
const BLADE_LONG: float = 78.0
const BLADE_HIGH: float = 8.0
const TIP: float = 7.0
const INK: float = 2.0
const GROOVE: Color = Color(0.13, 0.13, 0.17)
const STEEL: Color = Color(0.62, 0.68, 0.76)
const STEEL_SHADE: Color = Color(0.36, 0.4, 0.49)
## From the least to the most that a blow does.
const SPREAD: Color = Color(0.4, 0.27, 0.33)
const CHANGE_TIME: float = 0.18


## One line with a blade.
class Row:
	extends RefCounted
	var title: String
	var value: String
	## How long the blade is, and up to where it is bright, as shares of the longest.
	var most: float
	var least: float

	func _init(title_now: String, value_now: String, most_now: float, least_now: float = -1.0) -> void:
		title = title_now
		value = value_now
		most = most_now
		least = least_now if least_now >= 0.0 else most_now


static var _all: Array[WeaponFacts] = []

var _facts: WeaponFacts
var _rows: Array[Row] = []
## The blades of the weapon before, which grow or shrink to the new ones.
var _from: PackedVector2Array = []
var _changed: float = 1.0
var _change: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the weapon of [param definition]. See [method has_facts].
func show_weapon(definition: CharacterDefinition) -> void:
	if _all.is_empty():
		_all = WeaponFacts.read_all(RULES)
	var facts: WeaponFacts = WeaponFacts.read(RULES, definition) if definition != null else null
	if facts == null:
		_facts = null
		return
	var now: PackedVector2Array = []
	for index: int in _rows.size():
		now.append(_blade_of(index))
	_from = now
	_facts = facts
	_rows = _make_rows(facts)
	if _change != null:
		_change.kill()
	_change = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_change.tween_method(_set_changed, 0.0, 1.0, CHANGE_TIME)
	_set_changed(0.0)


## Whether there is anything to say about the weapon that was shown last.
func has_facts() -> bool:
	return _facts != null


func _set_changed(value: float) -> void:
	_changed = value
	queue_redraw()


func _make_rows(facts: WeaponFacts) -> Array[Row]:
	var reach: float = 0.0
	var damage: float = 0.0
	var time: float = INF
	var knockback: float = 0.0
	for other: WeaponFacts in _all:
		reach = maxf(reach, other.reach)
		damage = maxf(damage, other.heavy_damage.y)
		time = minf(time, other.light_time)
		knockback = maxf(knockback, other.knockback)
	return [
		Row.new("Reach", "%d" % roundi(facts.reach), facts.reach / reach),
		Row.new(
			"Light hit", _describe_span(facts.light_damage), facts.light_damage.y / damage,
			facts.light_damage.x / damage
		),
		Row.new(
			"Heavy hit", _describe_span(facts.heavy_damage), facts.heavy_damage.y / damage,
			facts.heavy_damage.x / damage
		),
		Row.new("Speed", "%.2f s" % facts.light_time, time / facts.light_time),
		Row.new("Knockback", "%.2f" % facts.knockback, facts.knockback / knockback),
	]


func _describe_span(span: Vector2) -> String:
	return "%d to %d" % [roundi(span.x), roundi(span.y)]


## Returns up to where the blade of a row is bright and how long it is now.
func _blade_of(index: int) -> Vector2:
	var goal: Vector2 = Vector2(_rows[index].least, _rows[index].most)
	return _from[index].lerp(goal, _changed) if index < _from.size() else goal * _changed


func _draw() -> void:
	if _facts == null:
		return
	draw_style_box(get_theme_stylebox(&"panel", &"PanelContainer"), Rect2(Vector2.ZERO, size))
	var right: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT
	var end: float = size.x - SIDE
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(SIDE, NAME_AT), _facts.name, NAME_SIZE)
	Ink.draw_text(
		self, Ink.TITLE_FONT, Vector2(end, NAME_AT), _facts.describe_types(), NAME_SIZE, Ink.FROST, right
	)
	_write(Vector2(SIDE, TRAIT_AT), _facts.describe_trait(), Ink.FADED)
	for index: int in _rows.size():
		var base: float = FIRST_ROW_AT + index * ROW_HIGH
		_write(Vector2(SIDE, base), _rows[index].title, Ink.FADED)
		Ink.draw_text(
			self, Ink.TEXT_FONT, Vector2(end, base), _rows[index].value, TEXT_SIZE, Ink.CREAM, right
		)
		_draw_blade(Vector2(BLADE_FROM, base - TEXT_SIZE * 0.3 - BLADE_HIGH * 0.5), _blade_of(index))
	_write(Vector2(SIDE, COMBO_AT), "Combo", Ink.FADED)
	_write(Vector2(end, COMBO_AT), _facts.describe_combo(), Ink.CREAM, right)


func _write(
	place: Vector2, text: String, color: Color,
	alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	Ink.draw_text(self, Ink.TEXT_FONT, place, text, SMALL_SIZE, color, alignment)


## Draws a blade in a groove, bright up to the first share of [param shares] and dull up to the second.
func _draw_blade(place: Vector2, shares: Vector2) -> void:
	draw_colored_polygon(_shape(place, BLADE_LONG, INK), Ink.BLACK)
	draw_colored_polygon(_shape(place, BLADE_LONG), GROOVE)
	draw_colored_polygon(_shape(place, BLADE_LONG * shares.y, INK * 0.5), Ink.BLACK)
	if shares.y > shares.x + 0.01:
		draw_colored_polygon(_shape(place, BLADE_LONG * shares.y), SPREAD)
	var long: float = BLADE_LONG * shares.x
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
