class_name FighterPlate
extends Control
## The name, body, health and stamina of one fighter. [FighterPanel] and [PlayerPanel] add what a
## match or a run needs on top.

const NAME_SIZE: int = 20
const SMALLEST_NAME: int = 14
const LEFT: float = 50.0
const STATE_SIZE: int = 16
## Nobody needs more than a few looks per second at the words.
const LOOKS_EVERY: int = 6

var body: FighterBody

var _title: String = ""
var _title_size: int = NAME_SIZE
var _color: Color = Color.WHITE
var _state: String = ""
var _state_color: Color = Ink.CREAM
var _seen: int = 0

@onready var _figure: BodyFigure = $Figure
@onready var _blade: HealthBlade = $Blade
@onready var _stamina: StaminaBar = $Stamina


func _ready() -> void:
	resized.connect(_fit_title)
	StillPicture.keep(_figure)


## Shows [param fighter], whose body is [param new_body].
func watch(fighter: FighterController, new_body: FighterBody, title: String, color: Color) -> void:
	body = new_body
	_title = title
	_color = color
	_figure.body = body
	_blade.color = color
	_stamina.fighter = fighter
	_fit_title()


func _process(_delta: float) -> void:
	if body == null or body.vitals == null:
		return
	_blade.show_health(body.vitals.health, body.get_most_health())
	_seen += 1
	if _seen % LOOKS_EVERY != 0:
		return
	var state: String = _describe()
	if state != _state:
		_state = state
		queue_redraw()


## Returns the one thing that matters most about the fighter now, or "".
func _describe() -> String:
	_state_color = Color(1.0, 0.62, 0.68)
	if body.is_dead():
		return "dead"
	if body.is_down():
		return "knocked down"
	if body.is_staggered():
		return "staggered"
	if _stamina.fighter.stamina != null and _stamina.fighter.stamina.is_out_of_breath:
		_state_color = Color(0.9, 0.72, 1.0)
		return "out of breath"
	return "bleeding" if body.vitals.bleeding > 0.0 else ""


func _fit_title() -> void:
	_title_size = NAME_SIZE
	var room: float = size.x - LEFT
	while _title_size > SMALLEST_NAME and Ink.TITLE_FONT.get_string_size(
		_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _title_size
	).x > room:
		_title_size -= 1
	queue_redraw()


func _draw() -> void:
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(LEFT + 2.0, 16.0), _title, _title_size, _color)
	if _state != "":
		Ink.draw_text(
			self, Ink.TEXT_FONT, Vector2(size.x - 4.0, 87.0), _state, STATE_SIZE, _state_color,
			HORIZONTAL_ALIGNMENT_RIGHT
		)
