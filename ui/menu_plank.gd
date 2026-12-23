@tool
class_name MenuPlank
extends Button
## A big plank to choose from, which hangs on chains and freezes over when it is looked at. It says
## [member Button.text] on the left and [member note] smaller on the right.

const ICED: Texture2D = preload("res://ui/pictures/menu_plank_iced.png")
const PLANKS: Array[Texture2D] = [
	preload("res://ui/pictures/menu_plank_1.png"),
	preload("res://ui/pictures/menu_plank_2.png"),
	preload("res://ui/pictures/menu_plank_3.png"),
]
const PLANK_SIZE: Vector2 = Vector2(400.0, 54.0)
## Where the wood starts in its pictures, which have room for snow and icicles around it.
const CORNER: Vector2 = Vector2(4.0, 2.0)
const NAME_SIZE: int = 27
const NOTE_SIZE: int = 17
const SIDE: float = 44.0
## How long a push sets it swinging, how far, and how fast.
const SWING_TIME: float = 0.9
const SWING: float = 0.02
const SWING_SPEED: float = 11.0

@export var note: String = "":
	set(value):
		note = value
		queue_redraw()

var _swung: float = SWING_TIME


func _ready() -> void:
	custom_minimum_size = PLANK_SIZE
	pivot_offset = Vector2(PLANK_SIZE.x * 0.5, -20.0)
	for state: StringName in [
		&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"
	]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: StringName in [
		&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color",
		&"font_focus_color", &"font_disabled_color", &"font_outline_color"
	]:
		# It writes its name itself, over the picture.
		add_theme_color_override(state, Color.TRANSPARENT)
	set_process(false)
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_push)
	focus_exited.connect(queue_redraw)


## There is only one frozen plank, wherever the last look came from.
func _on_mouse_entered() -> void:
	if not disabled:
		grab_focus()


func _push() -> void:
	_swung = 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_swung += delta
	var left: float = maxf(1.0 - _swung / SWING_TIME, 0.0)
	rotation = sin(_swung * SWING_SPEED) * SWING * left * left
	if left <= 0.0:
		set_process(false)


func _draw() -> void:
	var is_lit: bool = has_focus()
	var picture: Texture2D = ICED if is_lit else PLANKS[get_index() % PLANKS.size()]
	var tint: Color = Color(0.6, 0.6, 0.65) if disabled else Color.WHITE
	Ink.draw_picture(self, picture, -CORNER, tint)
	var color: Color = Color.WHITE if is_lit else Ink.CREAM
	if disabled:
		color = Color(Ink.FADED, 0.7)
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(SIDE, 40.0), text, NAME_SIZE, color, HORIZONTAL_ALIGNMENT_LEFT, 8)
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(PLANK_SIZE.x - SIDE, 39.0), note, NOTE_SIZE,
		Ink.FROST if is_lit else Ink.FADED, HORIZONTAL_ALIGNMENT_RIGHT
	)
