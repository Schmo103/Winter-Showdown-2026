class_name PlayerPanel
extends VBoxContainer
## The [FighterPlate] of one player in a run, with the signs of their buffs under it.

const DEAD_ALPHA: float = 0.55
const SIGN_SIZE: float = 24.0
const SIGNS_IN_A_ROW: int = 11
const COUNT_SIZE: int = 14
const WORDS_SIZE: int = 18

var _body: FighterBody
var _build: PlayerBuild
var _was_dead: bool = false
var _gets_up: bool = false

@onready var _plate: FighterPlate = $Plate
@onready var _buffs: Control = $Buffs


func _ready() -> void:
	_buffs.draw.connect(_draw_buffs)


func watch(
	fighter: FighterController, body: FighterBody, build: PlayerBuild, title: String, color: Color
) -> void:
	_body = body
	_build = build
	_plate.watch(fighter, body, title, color)


## Shows the sign of every buff of the player, each one once.
func show_buffs() -> void:
	_buffs.queue_redraw()


func _process(_delta: float) -> void:
	if _body == null or _body.vitals == null:
		return
	var is_dead: bool = _body.is_dead()
	var gets_up: bool = _build.lives_left > 0
	if is_dead == _was_dead and gets_up == _gets_up:
		return
	_was_dead = is_dead
	_gets_up = gets_up
	_plate.modulate.a = DEAD_ALPHA if is_dead else 1.0
	_buffs.queue_redraw()


func _draw_buffs() -> void:
	if _build == null:
		return
	if _was_dead:
		var words: String = "gets up again" if _gets_up else "back in the next wave"
		Ink.draw_text(_buffs, Ink.TEXT_FONT, Vector2(2.0, 18.0), words, WORDS_SIZE)
		return
	var place: int = 0
	for id: int in _build.taken:
		var corner: Vector2 = Vector2(
			place % SIGNS_IN_A_ROW, floori(float(place) / SIGNS_IN_A_ROW)
		) * SIGN_SIZE
		var middle: Vector2 = corner + Vector2.ONE * SIGN_SIZE * 0.5
		BuffSign.draw_on(_buffs, id, middle, SIGN_SIZE * 0.72, Ink.FROST)
		if _build.taken[id] > 1:
			Ink.draw_text(
				_buffs, Ink.TEXT_FONT, corner + Vector2(SIGN_SIZE, SIGN_SIZE), str(_build.taken[id]),
				COUNT_SIZE, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT
			)
		place += 1
