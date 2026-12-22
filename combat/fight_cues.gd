class_name FightCues
extends Node2D
## Says what became of a blow, where it landed: a burst for a hit, and a ring with a word for the
## rest. It also shows which stance each block is in. Put one in the level. Only for show.

class Cue:
	extends RefCounted
	var place: Vector2
	var color: Color
	var size: float
	var word: String
	var is_burst: bool
	var age: float = 0.0


const GROUP: StringName = &"fight_cues"
const RING_TIME: float = 0.22
const WORD_TIME: float = 0.7
const MOST: int = 12
const BLOCK: Color = Color(1.0, 0.86, 0.55)
const PARRY: Color = Color(0.62, 0.93, 1.0)
const HIT: Color = Color(1.0, 0.95, 0.85)
const ARMOR: Color = Color(0.78, 0.84, 0.92)
const MISS: Color = Color(0.72, 0.76, 0.8, 0.8)
const BREAK: Color = Color(1.0, 0.42, 0.22)
const INK: Color = Color(0.05, 0.06, 0.1, 0.9)
const BAR_GAP: float = 2.0
const FONT_SIZE: int = 32
## The font is drawn this much smaller, so that it stays sharp up close.
const FONT_SCALE: float = 0.3

var _cues: Array[Cue] = []


static func find(node: Node) -> FightCues:
	return node.get_tree().get_first_node_in_group(GROUP) as FightCues


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 20
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Shows a ring or a burst [param size] wide at [param place], with [param word] rising from it.
func show_cue(
	place: Vector2, color: Color, size: float, word: String = "", is_burst: bool = false
) -> void:
	# One blow, one answer: a new one near an old one takes its place.
	_cues = _cues.filter(
		func(old: Cue) -> bool: return old.place.distance_to(place) > size * 4.0 or old.is_burst
	)
	if _cues.size() >= MOST:
		_cues.pop_front()
	var cue: Cue = Cue.new()
	cue.place = place
	cue.color = color
	cue.size = size
	cue.word = word
	cue.is_burst = is_burst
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
	for cue: Cue in _cues:
		if cue.age < RING_TIME and cue.is_burst:
			_draw_burst(cue)
		elif cue.age < RING_TIME:
			_draw_ring(cue)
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
	var share: float = cue.age / RING_TIME
	var outer: float = cue.size * (0.5 + 0.7 * sqrt(share))
	var inner: float = outer * lerpf(0.15, 0.8, share)
	for ray: int in 8:
		var way: Vector2 = Vector2.from_angle(TAU * (ray + 0.5) / 8.0)
		var far: float = outer * (1.0 if ray % 2 == 0 else 0.65)
		draw_line(cue.place + way * inner, cue.place + way * far, Color(INK, 0.7 * (1.0 - share)), 2.6)
		draw_line(cue.place + way * inner, cue.place + way * far, Color(cue.color, 1.0 - share), 1.3)


func _draw_ring(cue: Cue) -> void:
	var share: float = cue.age / RING_TIME
	var radius: float = cue.size * (1.0 - pow(1.0 - share, 3.0))
	var width: float = maxf(cue.size * 0.22 * (1.0 - share), 0.5)
	draw_circle(cue.place, radius, Color(INK, 0.6 * (1.0 - share)), false, width * 1.8, true)
	draw_circle(cue.place, radius, Color(cue.color, 1.0 - share), false, width, true)


func _draw_word(cue: Cue) -> void:
	var share: float = cue.age / WORD_TIME
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(
		cue.word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE
	).x
	var fade: float = 1.0 - share * share
	var top: Vector2 = cue.place + Vector2(-width * FONT_SCALE * 0.5, -24.0 - share * 12.0)
	draw_set_transform(top, 0.0, Vector2.ONE * FONT_SCALE)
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
