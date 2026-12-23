@tool
class_name MenuPlank
extends Button
## A big plank to choose from, which hangs on chains. Each has its own picture, and frost grows over
## it while it is chosen. It says [member Button.text] on the left and [member note] smaller on the
## right.

const PLANK: String = "res://ui/pictures/menu_plank_%s.png"
const FROST: String = "res://ui/pictures/menu_frost_%s.png"
const GROWTH: String = "res://ui/pictures/menu_frost_%s_growth.png"
const SHADER: Shader = preload("res://ui/ice.gdshader")
const PLANK_SIZE: Vector2 = Vector2(460.0, 54.0)
## Where the wood starts in its pictures, which have room around it for what sticks out.
const CORNER: Vector2 = Vector2(56.0, 38.0)
const NAME_SIZE: int = 27
const NOTE_SIZE: int = 17
const SIDE: float = 46.0
## The right end of the note, before whatever is on the right end of the wood.
const NOTE_END: float = 342.0
## How much bigger the chosen one is.
const NEAR: float = 1.03
const FREEZE_TIME: float = 0.65
const THAW_TIME: float = 0.25
## The last frost has to lose its white too.
const FROZEN: float = 1.2
## How long a push sets it swinging, how far, and how fast.
const SWING_TIME: float = 0.9
const SWING: float = 0.02
const SWING_SPEED: float = 11.0

## Which of the pictures it is.
@export var piece: String = "versus":
	set(value):
		piece = value
		if is_node_ready():
			_load_piece()
@export var note: String = "":
	set(value):
		note = value
		queue_redraw()

var _swung: float = SWING_TIME
var _frozen: float = 0.0
var _change: Tween
var _wood: Sprite2D
var _frost: Sprite2D


func _ready() -> void:
	custom_minimum_size = PLANK_SIZE
	pivot_offset = Vector2(PLANK_SIZE.x * 0.5, 0.0)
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
	_wood = _add_picture()
	_frost = _add_picture()
	var ice: ShaderMaterial = ShaderMaterial.new()
	ice.shader = SHADER
	_frost.material = ice
	_load_piece()
	_freeze(0.0)
	set_process(false)
	mouse_entered.connect(_on_mouse_entered)
	focus_entered.connect(_push)
	focus_exited.connect(_thaw)


## There is only one frozen plank, wherever the last look came from.
func _on_mouse_entered() -> void:
	if not disabled:
		grab_focus()


func _push() -> void:
	_swung = 0.0
	set_process(true)
	queue_redraw()
	_change_frost(FROZEN, FREEZE_TIME)


func _thaw() -> void:
	queue_redraw()
	_change_frost(0.0, THAW_TIME)


func _change_frost(goal: float, time: float) -> void:
	if _change != null:
		_change.kill()
	_change = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_change.tween_method(_freeze, clampf(_frozen, 0.0, 1.0), goal, time)


func _freeze(value: float) -> void:
	_frozen = value
	_frost.visible = value > 0.0
	# It comes a little closer, in front of what hangs over from the others.
	var near: float = clampf(value, 0.0, 1.0)
	scale = Vector2.ONE * lerpf(1.0, NEAR, near)
	z_index = 1 if has_focus() else 0
	(_frost.material as ShaderMaterial).set_shader_parameter(&"grown", value)


## Under the letters, which the button draws itself.
func _add_picture() -> Sprite2D:
	var picture: Sprite2D = Sprite2D.new()
	picture.centered = false
	picture.position = -CORNER
	picture.scale = Vector2.ONE * Ink.PICTURE_SCALE
	picture.show_behind_parent = true
	add_child(picture, false, Node.INTERNAL_MODE_FRONT)
	return picture


func _load_piece() -> void:
	_wood.texture = load(PLANK % piece)
	_frost.texture = load(FROST % piece)
	(_frost.material as ShaderMaterial).set_shader_parameter(&"growth", load(GROWTH % piece))


func _process(delta: float) -> void:
	_swung += delta
	var left: float = maxf(1.0 - _swung / SWING_TIME, 0.0)
	rotation = sin(_swung * SWING_SPEED) * SWING * left * left
	if left <= 0.0:
		set_process(false)


func _draw() -> void:
	var is_lit: bool = has_focus()
	_wood.modulate = Color(0.6, 0.6, 0.65) if disabled else Color.WHITE
	var color: Color = Color.WHITE if is_lit else Ink.CREAM
	if disabled:
		color = Color(Ink.FADED, 0.7)
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(SIDE, 40.0), text, NAME_SIZE, color, HORIZONTAL_ALIGNMENT_LEFT, 8)
	Ink.draw_text(
		self, Ink.TEXT_FONT, Vector2(NOTE_END, 39.0), note, NOTE_SIZE,
		Ink.FROST if is_lit else Ink.FADED, HORIZONTAL_ALIGNMENT_RIGHT
	)
