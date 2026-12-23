class_name SeatPanel
extends Control
## One place on the join screen: a banner in the color of its player, the character they are looking
## at, and a fire that burns once they are ready.

const PREVIEW_SCALE: float = 2.25
const POLE: Texture2D = preload("res://ui/pictures/pole.png")
const CLOTH: Texture2D = preload("res://ui/pictures/cloth.png")
const LEDGE: Texture2D = preload("res://ui/pictures/ledge.png")
const POLE_WIDTH: float = 280.0
const CLOTH_WIDTH: float = 240.0
const CLOTH_TOP: float = 14.0
const LEDGE_WIDTH: float = 288.0
## Where the feet are, and how far above that the picture of the ledge starts.
const GROUND: float = 392.0
const SNOW_DEPTH: float = 12.0
const BRAZIER_LEFT: float = 98.0
const FIGHTER_RIGHT: float = 26.0
const NOBODY: Color = Color(0.27, 0.29, 0.35)
const COLORS_DEEP: float = 0.52
const READY_DEEP: float = 0.3

var _shown: CharacterDefinition
var _title: String = ""
var _device: String = ""
var _color: Color = Color.WHITE
var _is_taken: bool = false
var _is_ready: bool = false

@onready var _brazier: Brazier = $Brazier
@onready var _preview: FighterCharacter = $Preview
@onready var _name: Label = $Name
@onready var _hint: PromptLine = $Hint
@onready var _empty_hint: PromptLine = $EmptyHint


func _ready() -> void:
	_preview.scale = Vector2.ONE * PREVIEW_SCALE
	resized.connect(_place)
	_place()


func set_title(text: String, color: Color) -> void:
	_title = text
	_color = color
	queue_redraw()


func show_empty(hint: String) -> void:
	_is_taken = false
	_is_ready = false
	_empty_hint.text = hint
	_show_parts()


## Shows [param seat] with a line that says what its player can do now.
func show_seat(seat: VersusSetup.Seat, name_line: String, hint: String, is_ready_now: bool) -> void:
	_is_taken = true
	_is_ready = is_ready_now
	_device = seat.get_device_name()
	_name.text = name_line
	_hint.text = hint
	_show_parts()
	_preview.visible = seat.character != null
	if seat.character != null and seat.character != _shown:
		_shown = seat.character
		_preview.definition = seat.character
		_preview.reset_physics_interpolation()


func _show_parts() -> void:
	_empty_hint.visible = not _is_taken
	_brazier.visible = _is_taken
	_brazier.is_lit = _is_ready
	_name.visible = _is_taken
	_hint.visible = _is_taken
	if not _is_taken:
		_preview.hide()
	queue_redraw()


func _place() -> void:
	var middle: float = size.x * 0.5
	_brazier.position = Vector2(middle - BRAZIER_LEFT, GROUND)
	_preview.position = Vector2(middle + FIGHTER_RIGHT, GROUND)
	_preview.reset_physics_interpolation()
	queue_redraw()


func _draw() -> void:
	var middle: float = size.x * 0.5
	var dye: Color = NOBODY
	if _is_taken:
		dye = _color.darkened(READY_DEEP if _is_ready else COLORS_DEEP)
	Ink.draw_picture(self, CLOTH, Vector2(middle - CLOTH_WIDTH * 0.5, CLOTH_TOP), dye)
	Ink.draw_picture(self, POLE, Vector2(middle - POLE_WIDTH * 0.5, 0.0))
	Ink.draw_picture(self, LEDGE, Vector2(middle - LEDGE_WIDTH * 0.5, GROUND - SNOW_DEPTH))
	var ink: Color = Color.WHITE if _is_taken else Ink.FADED
	var center: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(middle, 70.0), _title, 34, ink, center, 9)
	if not _is_taken:
		return
	Ink.draw_text(self, Ink.TEXT_FONT, Vector2(middle, 93.0), _device, 17, Ink.CREAM, center)
	if _is_ready:
		Ink.draw_text(self, Ink.TITLE_FONT, Vector2(middle, 128.0), "Ready", 30, Ink.EMBER, center, 9)
