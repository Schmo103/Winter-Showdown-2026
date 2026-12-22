class_name FightCues
extends Node2D
## Rings and words that say what became of a blow: blocked, parried or a broken guard. Put one
## in the level. Only for show.

class Cue:
	extends RefCounted
	var place: Vector2
	var color: Color
	var size: float
	var word: String
	var age: float = 0.0


const GROUP: StringName = &"fight_cues"
const RING_TIME: float = 0.22
const WORD_TIME: float = 0.7
const MOST: int = 12
const BLOCK: Color = Color(1.0, 0.86, 0.55)
const PARRY: Color = Color(0.62, 0.93, 1.0)
const BREAK: Color = Color(1.0, 0.42, 0.22)
const INK: Color = Color(0.05, 0.06, 0.1, 0.9)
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


## Shows a ring [param size] wide at [param place], with [param word] rising from it.
func show_cue(place: Vector2, color: Color, size: float, word: String = "") -> void:
	if _cues.size() >= MOST:
		_cues.pop_front()
	var cue: Cue = Cue.new()
	cue.place = place
	cue.color = color
	cue.size = size
	cue.word = word
	_cues.append(cue)


func _process(delta: float) -> void:
	if _cues.is_empty():
		return
	for cue: Cue in _cues:
		cue.age += delta
	_cues = _cues.filter(func(cue: Cue) -> bool: return cue.age < WORD_TIME)
	queue_redraw()


func _draw() -> void:
	for cue: Cue in _cues:
		if cue.age < RING_TIME:
			_draw_ring(cue)
		if not cue.word.is_empty():
			_draw_word(cue)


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
