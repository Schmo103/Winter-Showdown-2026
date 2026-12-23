class_name FighterPanel
extends VBoxContainer
## The [FighterPlate] of one fighter in a match, with a bell under it for each round to win. A round
## that is won makes its bell golden.

const BELL: Texture2D = preload("res://ui/pictures/bell.png")
## The bells hang under the chain.
const BELLS_LEFT: float = 52.0
const BELL_GAP: float = 27.0
const COLD_BELL: Color = Color(0.2, 0.21, 0.26, 0.9)
const COUNT_SIZE: int = 20

var _won: int = 0
var _needed: int = 0

@onready var _plate: FighterPlate = $Plate
@onready var _rounds: Control = $Rounds


func _ready() -> void:
	_rounds.draw.connect(_draw_rounds)


## Shows [param fighter], whose body is [param body].
func watch(fighter: FighterController, body: FighterBody, title: String, color: Color) -> void:
	_plate.watch(fighter, body, title, color)


## Shows one bell for each round that is [param needed] to win, or just how many are [param won] if
## the match has no end.
func show_rounds(won: int, needed: int) -> void:
	_won = won
	_needed = needed
	_rounds.queue_redraw()


func _draw_rounds() -> void:
	if _needed == 0:
		var lone: Color = Color.WHITE if _won > 0 else COLD_BELL
		Ink.draw_picture(_rounds, BELL, Vector2(BELLS_LEFT, 0.0), lone)
		Ink.draw_text(_rounds, Ink.TITLE_FONT, Vector2(BELLS_LEFT + 30.0, 21.0), str(_won), COUNT_SIZE)
		return
	for index: int in _needed:
		var tint: Color = Color.WHITE if index < _won else COLD_BELL
		Ink.draw_picture(_rounds, BELL, Vector2(BELLS_LEFT + index * BELL_GAP, 0.0), tint)
