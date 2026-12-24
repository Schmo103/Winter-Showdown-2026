class_name FightCues
extends Node2D
## Says what became of a blow, where it landed: a red burst for a hit, a golden wall for a block, a big
## blue star for a parry, and a ring with a word for the rest. It also shows which stance each block is
## in, and for how long someone who was parried is open. Put one in the level. Only for show.

enum Shape { RING, BURST, WALL, STAR }

class Cue:
	extends RefCounted
	var place: Vector2
	var color: Color
	var size: float
	var word: String
	var shape: Shape
	## The way the fighter it is shown for looks, 1 for right and -1 for left.
	var side: float
	var age: float = 0.0


const GROUP: StringName = &"fight_cues"
## How long each [enum Shape] shows.
const TIMES: Array[float] = [0.22, 0.22, 0.3, 0.42]
const WORD_TIME: float = 0.7
const MOST: int = 12
const BLOCK: Color = Color(1.0, 0.8, 0.36)
const PARRY: Color = Color(0.45, 0.92, 1.0)
const HIT: Color = Color(1.0, 0.36, 0.26)
const ARMOR: Color = Color(0.78, 0.84, 0.92)
const MISS: Color = Color(0.72, 0.76, 0.8, 0.8)
const BREAK: Color = Color(1.0, 0.42, 0.22)
const INK: Color = Color(0.05, 0.06, 0.1, 0.9)
const BAR_GAP: float = 2.0
const FONT_SIZE: int = 32
## The font is drawn this much smaller, so that it stays sharp up close.
const FONT_SCALE: float = 0.3
## The word of a [constant Shape.STAR] is this much bigger.
const LOUD: float = 1.5
## The ring over someone who is open: how far above the head, and how big, in character pixels.
const OPEN_ABOVE: float = 14.0
const OPEN_SIZE: float = 6.0

var _cues: Array[Cue] = []


static func find(node: Node) -> FightCues:
	return node.get_tree().get_first_node_in_group(GROUP) as FightCues


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 20
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Shows [param shape], [param size] wide, at [param place], with [param word] rising from it.
## [param side] is the way the fighter it is shown for looks.
func show_cue(
	place: Vector2,
	color: Color,
	size: float,
	word: String = "",
	shape: Shape = Shape.RING,
	side: float = 1.0
) -> void:
	# One blow, one answer: a new one near an old one takes its place.
	_cues = _cues.filter(
		func(old: Cue) -> bool: return old.place.distance_to(place) > size * 4.0 or old.shape == Shape.BURST
	)
	if _cues.size() >= MOST:
		_cues.pop_front()
	var cue: Cue = Cue.new()
	cue.place = place
	cue.color = color
	cue.size = size
	cue.word = word
	cue.shape = shape
	cue.side = side
	_cues.append(cue)


func _process(delta: float) -> void:
	for cue: Cue in _cues:
		cue.age += delta
	_cues = _cues.filter(func(cue: Cue) -> bool: return cue.age < WORD_TIME)
	queue_redraw()


func _draw() -> void:
	for node: Node in get_tree().get_nodes_in_group(FighterBody.GROUP):
		var fighter: FighterBody = node as FighterBody
		if not fighter.is_dead() and fighter.is_guarding():
			_draw_cover(fighter)
		elif not fighter.is_dead() and fighter.parried_by != null:
			_draw_opening(fighter)
	for cue: Cue in _cues:
		if cue.age < TIMES[cue.shape]:
			match cue.shape:
				Shape.RING:
					_draw_ring(cue)
				Shape.BURST:
					_draw_burst(cue)
				Shape.WALL:
					_draw_wall(cue)
				Shape.STAR:
					_draw_star(cue)
		if not cue.word.is_empty():
			_draw_word(cue)


## Three bars in front of a fighter who blocks, for high, mid and low. The bright one is covered, the
## others are open.
func _draw_cover(fighter: FighterBody) -> void:
	for stance: GuardStance.Id in GuardStance.ALL:
		var line: PackedVector2Array = fighter.get_cover_line(stance)
		var is_on: bool = stance == fighter.stance
		var gap: Vector2 = (line[1] - line[0]).normalized() * BAR_GAP
		var width: float = 2.4 if is_on else 0.8
		var color: Color = PARRY if is_on and fighter.parry.window > 0.0 else BLOCK
		draw_line(line[0] + gap, line[1] - gap, Color(INK, 0.6 if is_on else 0.25), width + 1.6)
		draw_line(line[0] + gap, line[1] - gap, Color(color, 0.95 if is_on else 0.35), width)


func _draw_burst(cue: Cue) -> void:
	var share: float = cue.age / TIMES[cue.shape]
	var outer: float = cue.size * (0.5 + 0.7 * sqrt(share))
	var inner: float = outer * lerpf(0.15, 0.8, share)
	for ray: int in 8:
		var way: Vector2 = Vector2.from_angle(TAU * (ray + 0.5) / 8.0)
		var far: float = outer * (1.0 if ray % 2 == 0 else 0.65)
		draw_line(cue.place + way * inner, cue.place + way * far, Color(INK, 0.7 * (1.0 - share)), 2.6)
		draw_line(cue.place + way * inner, cue.place + way * far, Color(cue.color, 1.0 - share), 1.3)


func _draw_ring(cue: Cue) -> void:
	var share: float = cue.age / TIMES[cue.shape]
	var radius: float = cue.size * (1.0 - pow(1.0 - share, 3.0))
	var width: float = maxf(cue.size * 0.22 * (1.0 - share), 0.5)
	draw_circle(cue.place, radius, Color(INK, 0.6 * (1.0 - share)), false, width * 1.8, true)
	draw_circle(cue.place, radius, Color(cue.color, 1.0 - share), false, width, true)


## A thick arc in front of the fighter who blocks, bulging toward the blow.
func _draw_wall(cue: Cue) -> void:
	var share: float = cue.age / TIMES[Shape.WALL]
	var radius: float = cue.size * (0.8 + 0.25 * sqrt(share))
	var middle: Vector2 = cue.place - Vector2(cue.side * radius * 0.75, 0.0)
	var from: float = -1.05 if cue.side > 0.0 else PI - 1.05
	var width: float = maxf(cue.size * 0.24 * (1.0 - share * share), 0.6)
	var fade: float = 1.0 - share * share
	draw_arc(middle, radius, from, from + 2.1, 20, Color(INK, 0.7 * fade), width + 2.4, true)
	draw_arc(middle, radius, from, from + 2.1, 20, Color(cue.color, fade), width, true)
	draw_arc(
		middle, radius, from + 0.3, from + 1.8, 14, Color(1.0, 1.0, 1.0, fade), width * 0.35, true
	)


## A white core with long rays and a ring that runs outward.
func _draw_star(cue: Cue) -> void:
	var share: float = cue.age / TIMES[Shape.STAR]
	var fade: float = 1.0 - share * share
	var long: float = cue.size * (0.75 + 0.55 * sqrt(share))
	for ray: int in 8:
		var way: Vector2 = Vector2.from_angle(TAU * ray / 8.0 + 0.2)
		var far: float = long * (1.0 if ray % 2 == 0 else 0.55)
		var half: Vector2 = way.orthogonal() * cue.size * 0.11 * (1.0 - share)
		var tip: Vector2 = cue.place + way * far
		if half.length() > 0.05:
			var ink: Vector2 = half * 1.7
			draw_colored_polygon([cue.place + ink, tip + way * 2.0, cue.place - ink], Color(INK, 0.6 * fade))
			draw_colored_polygon([cue.place + half, tip, cue.place - half], Color(cue.color, fade))
	draw_circle(cue.place, cue.size * 0.3 * (1.0 - share), Color(1.0, 1.0, 1.0, fade))
	draw_circle(cue.place, long * 1.1, Color(cue.color, 0.8 * (1.0 - share)), false, 1.8, true)


## A ring over the head of someone who was parried. It runs down with the time they are open.
func _draw_opening(fighter: FighterBody) -> void:
	var character: DamageableCharacter = fighter.character
	var size: float = fighter.get_size()
	var tall: float = fighter.rules.top_at * character.get_leg_length()
	var place: Vector2 = character.global_position - Vector2(0.0, (tall + OPEN_ABOVE) * size)
	var left: float = character.recoil.out_of_control / fighter.rules.parried_time
	draw_circle(place, OPEN_SIZE * size, Color(INK, 0.6), false, 4.2, true)
	draw_arc(
		place, OPEN_SIZE * size, -PI * 0.5, -PI * 0.5 + TAU * clampf(left, 0.0, 1.0), 24, PARRY, 2.4, true
	)
	draw_circle(place, OPEN_SIZE * size * 0.35, PARRY)


func _draw_word(cue: Cue) -> void:
	var share: float = cue.age / WORD_TIME
	var font: Font = Ink.TITLE_FONT
	var scale_now: float = FONT_SCALE * (LOUD if cue.shape == Shape.STAR else 1.0)
	var width: float = font.get_string_size(
		cue.word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE
	).x
	var fade: float = 1.0 - share * share
	var top: Vector2 = cue.place + Vector2(-width * scale_now * 0.5, -24.0 - share * 12.0)
	draw_set_transform(top, 0.0, Vector2.ONE * scale_now)
	draw_string_outline(
		font,
		Vector2.ZERO,
		cue.word,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		FONT_SIZE,
		12,
		Color(INK, INK.a * fade)
	)
	draw_string(
		font, Vector2.ZERO, cue.word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color(cue.color, fade)
	)
	draw_set_transform(Vector2.ZERO)
