class_name FightCues
extends Node2D
## Says what became of a blow, where it landed: a red wound for a hit, a slab of brass for a block, a big star
## of ice for a parry, and a ring with a word for the rest. It
## also shows which stance each block is in, and for how long someone who was parried is open. Put one in the
## level. Only for show.
##
## The pictures are painted by combat/tools/paint_effects.py.

## FINISH is the wound of any hit, with a louder word.
enum Shape { RING, BURST, WALL, STAR, FINISH }

class Cue:
	extends RefCounted
	var place: Vector2
	var color: Color
	var size: float
	var word: String
	var shape: Shape
	## Where it points: the way of the blow for a hit, and the way the fighter looks for a block.
	var way: Vector2
	## How far above the place the word starts.
	var lift: float = WORD_LIFT
	var age: float = 0.0


const GROUP: StringName = &"fight_cues"
## The frames of each [enum Shape], side by side.
const PICTURES: Array[Texture2D] = [
	preload("res://combat/effects/ring.png"),
	preload("res://combat/effects/hit.png"),
	preload("res://combat/effects/block.png"),
	preload("res://combat/effects/parry.png"),
	preload("res://combat/effects/hit.png"),
]
const SPLINTER: Texture2D = preload("res://combat/effects/splinter.png")
const BAR: Texture2D = preload("res://combat/effects/bar.png")
## How wide a frame is, and how much of half of it a shape fills.
const FRAME: float = 192.0
const FILLS: float = 0.85
## How long each [enum Shape] shows.
const TIMES: Array[float] = [0.24, 0.24, 0.34, 0.45, 0.24]
## How long the first frame stays, as a share of that. It is the one that says what happened.
const FIRST: float = 0.3
const WORD_TIME: float = 0.7
const WORD_LIFT: float = 24.0
const MOST: int = 12
const BLOCK: Color = Color(0.88, 0.73, 0.44)
const PARRY: Color = Ink.FROST
const HIT: Color = Ink.BLOOD
const ARMOR: Color = Color(0.72, 0.76, 0.82)
const MISS: Color = Ink.FADED
const BREAK: Color = Ink.BLOOD
const BAR_GAP: float = 1.0
const FONT_SIZE: int = 32
## The font is drawn this much smaller, so that it stays sharp up close.
const FONT_SCALE: float = 0.3
## The words of a parry and of a full combo are this much bigger.
const LOUD: float = 1.5
## The splinters over someone who is open: how far above the head they hang, how far from their middle and how
## long they are, in character pixels, and how many there are.
const OPEN_ABOVE: float = 18.0
const OPEN_SIZE: float = 7.0
const SPLINTER_LENGTH: float = 11.0
const SPLINTERS: int = 8

var _cues: Array[Cue] = []


static func find(node: Node) -> FightCues:
	return node.get_tree().get_first_node_in_group(GROUP) as FightCues


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 20
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Shows [param shape], [param size] wide, at [param place], with [param word] rising from it.
## [param way] is where it points, and [param lift] how far above the place the word starts.
func show_cue(
	place: Vector2,
	color: Color,
	size: float,
	word: String = "",
	shape: Shape = Shape.RING,
	way: Vector2 = Vector2.RIGHT,
	lift: float = WORD_LIFT
) -> void:
	# One blow, one answer: a new one near an old one takes its place.
	_cues = _cues.filter(
		func(old: Cue) -> bool: return old.place.distance_to(place) > size * 4.0
	)
	if _cues.size() >= MOST:
		_cues.pop_front()
	var cue: Cue = Cue.new()
	cue.place = place
	cue.color = color
	cue.size = size
	cue.word = word
	cue.shape = shape
	cue.way = way
	cue.lift = lift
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
			_draw_shape(cue)
		if not cue.word.is_empty():
			_draw_word(cue)


## Three strokes in front of a fighter who blocks, for high, mid and low. The bright one is covered, the
## others are open.
func _draw_cover(fighter: FighterBody) -> void:
	for stance: GuardStance.Id in GuardStance.ALL:
		var line: PackedVector2Array = fighter.get_cover_line(stance)
		var is_on: bool = stance == fighter.stance
		var color: Color = PARRY if is_on and fighter.parry.window > 0.0 else BLOCK
		var along: Vector2 = line[1] - line[0]
		var half: Vector2 = Vector2(along.length() * 0.5 / FILLS - BAR_GAP, 13.0 if is_on else 6.0)
		draw_set_transform((line[0] + line[1]) * 0.5, along.angle())
		draw_texture_rect(BAR, Rect2(-half, half * 2.0), false, Color(color, 1.0 if is_on else 0.4))
	draw_set_transform(Vector2.ZERO)


## Draws the frame that is due. It changes in steps, like something drawn by hand, and does not fade.
func _draw_shape(cue: Cue) -> void:
	var picture: Texture2D = PICTURES[cue.shape]
	var frames: int = roundi(picture.get_width() / FRAME)
	var share: float = cue.age / TIMES[cue.shape]
	var frame: int = 0
	if share > FIRST:
		frame = 1 + floori((share - FIRST) / (1.0 - FIRST) * (frames - 1))
	var half: float = cue.size / FILLS
	var flips: bool = cue.way.x < 0.0
	var angle: float = (cue.way * Vector2(-1.0 if flips else 1.0, 1.0)).angle()
	draw_set_transform(cue.place, -angle if flips else angle, Vector2(-1.0 if flips else 1.0, 1.0))
	draw_texture_rect_region(
		picture,
		Rect2(-half, -half, half * 2.0, half * 2.0),
		Rect2(mini(frame, frames - 1) * FRAME, 0.0, FRAME, FRAME),
		cue.color if cue.shape == Shape.RING else Color.WHITE
	)
	draw_set_transform(Vector2.ZERO)


## A ring of splinters over the head of someone who was parried. They go out one by one with the time that is
## left.
func _draw_opening(fighter: FighterBody) -> void:
	var character: DamageableCharacter = fighter.character
	var size: float = fighter.get_size()
	var tall: float = fighter.rules.top_at * character.get_leg_length()
	var place: Vector2 = character.global_position - Vector2(0.0, (tall + OPEN_ABOVE) * size)
	var left: float = character.recoil.out_of_control / fighter.rules.parried_time
	var half: float = SPLINTER_LENGTH * 0.5 / FILLS * size
	for index: int in ceili(clampf(left, 0.0, 1.0) * SPLINTERS):
		# The last one that is left is the one at the top.
		var angle: float = -TAU * index / SPLINTERS
		draw_set_transform(place + Vector2.UP.rotated(angle) * OPEN_SIZE * size, angle)
		draw_texture_rect(SPLINTER, Rect2(-half, -half, half * 2.0, half * 2.0), false)
	draw_set_transform(Vector2.ZERO)


func _draw_word(cue: Cue) -> void:
	var share: float = cue.age / WORD_TIME
	var font: Font = Ink.TITLE_FONT
	var scale_now: float = FONT_SCALE * (LOUD if cue.shape >= Shape.STAR else 1.0)
	var width: float = font.get_string_size(
		cue.word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE
	).x
	var fade: float = 1.0 - share * share
	var top: Vector2 = cue.place + Vector2(-width * scale_now * 0.5, -cue.lift - share * 12.0)
	draw_set_transform(top, 0.0, Vector2.ONE * scale_now)
	draw_string_outline(
		font,
		Vector2.ZERO,
		cue.word,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		FONT_SIZE,
		12,
		Color(Ink.BLACK, fade)
	)
	draw_string(
		font, Vector2.ZERO, cue.word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color(cue.color.lightened(0.15), fade)
	)
	draw_set_transform(Vector2.ZERO)
