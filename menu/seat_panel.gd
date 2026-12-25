class_name SeatPanel
extends Control
## One place on the join screen: a banner in the color of its player, the character they are looking
## at, ice that grows around them once they are ready, and a [StatsSlab] that they can open.
##
## Open, it covers the lower half of the character.

const PREVIEW_SCALE: Vector2 = Vector2(2.25, 1.7)
const POLE: Texture2D = preload("res://ui/pictures/pole.png")
const CLOTH: Texture2D = preload("res://ui/pictures/cloth.png")
const LEDGE: Texture2D = preload("res://ui/pictures/ledge.png")
const POLE_WIDTH: float = 280.0
const CLOTH_WIDTH: float = 240.0
const CLOTH_TOP: float = 14.0
const LEDGE_WIDTH: float = 288.0
## Where the feet are, first with the stats hidden and then with them open, as all of these pairs.
const GROUND: Vector2 = Vector2(392.0, 262.0)
const NAME_TOP: Vector2 = Vector2(434.0, 162.0)
const HINT_TOP: Vector2 = Vector2(480.0, 515.0)
## Where the buttons for fingers are while nobody sits here.
const EMPTY_BUTTONS_TOP: float = 214.0
const ICE_AT: Vector2 = Vector2(392.0, 164.0)
const OPEN_TIME: float = 0.22
## How high the stats are when they are open.
const STATS_HIGH: float = 314.0
## How far their upper edge goes behind the plank with the name.
const STATS_BEHIND: float = 6.0
## How far above the feet the picture of the ledge starts.
const SNOW_DEPTH: float = 12.0
const NOBODY: Color = Color(0.27, 0.29, 0.35)
const COLORS_DEEP: float = 0.52
const READY_DEEP: float = 0.3

var _shown: CharacterDefinition
var _title: String = ""
var _device: String = ""
var _color: Color = Color.WHITE
var _is_taken: bool = false
var _is_ready: bool = false
var _has_stats: bool = false
## How far the stats are open, from 0 to 1.
var _open: float = 0.0
var _opening: Tween
## Only there for fingers.
var _buttons: SeatButtons

@onready var _crystals: IceCrystals = $Crystals
@onready var _preview: FighterCharacter = $Preview
@onready var _name: Label = $Name
@onready var _stats: StatsSlab = $Stats
@onready var _hint: PromptLine = $Hint
@onready var _empty_hint: PromptLine = $EmptyHint


func _ready() -> void:
	resized.connect(_place)
	_place()


func set_title(text: String, color: Color) -> void:
	_title = text
	_color = color
	queue_redraw()


func show_empty(hint: String) -> void:
	_is_taken = false
	_is_ready = false
	_open_stats(false)
	_empty_hint.text = hint
	_show_parts()


## Adds buttons for fingers and returns them. The one who asked says what they offer.
func add_buttons() -> SeatButtons:
	_buttons = SeatButtons.new()
	add_child(_buttons)
	_place()
	return _buttons


## Shows [param seat] with a line that says what its player can do now, and its stats if
## [param has_stats] says so.
func show_seat(
	seat: VersusSetup.Seat, name_line: String, hint: String, is_ready_now: bool, has_stats: bool
) -> void:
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
	if has_stats and seat.character != null:
		_stats.show_character(
			seat.character, seat.kind == PlayerDevice.Kind.GAMEPAD and not seat.is_computer
		)
	_open_stats(has_stats and seat.character != null)


func _open_stats(is_open: bool) -> void:
	if is_open == _has_stats:
		return
	_has_stats = is_open
	if _opening != null:
		_opening.kill()
	_opening = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_opening.tween_method(_set_open, _open, 1.0 if is_open else 0.0, OPEN_TIME)


func _set_open(value: float) -> void:
	_open = value
	_place()


func _show_parts() -> void:
	_empty_hint.visible = not _is_taken
	_crystals.is_grown = _is_ready
	_name.visible = _is_taken
	_hint.visible = _is_taken
	if not _is_taken:
		_preview.hide()
	_place()


func _place() -> void:
	var middle: float = size.x * 0.5
	_crystals.position = Vector2(middle, _between(ICE_AT))
	_preview.position = Vector2(middle, _between(GROUND))
	_preview.scale = Vector2.ONE * _between(PREVIEW_SCALE)
	_name.position.y = _between(NAME_TOP)
	_hint.position.y = _between(HINT_TOP)
	if _buttons != null:
		_buttons.set_row_top(_between(HINT_TOP) if _is_taken else EMPTY_BUTTONS_TOP)
	_stats.visible = _open > 0.0
	_stats.offset_top = _name.position.y + _name.size.y - STATS_BEHIND
	_stats.offset_bottom = _stats.offset_top + STATS_HIGH * _open
	_preview.reset_physics_interpolation()
	queue_redraw()


## Returns a place between the two of [param pair], as far as the stats are open.
func _between(pair: Vector2) -> float:
	return lerpf(pair.x, pair.y, _open)


func _draw() -> void:
	var middle: float = size.x * 0.5
	var dye: Color = NOBODY
	if _is_taken:
		dye = _color.darkened(READY_DEEP if _is_ready else COLORS_DEEP)
	Ink.draw_picture(self, CLOTH, Vector2(middle - CLOTH_WIDTH * 0.5, CLOTH_TOP), dye)
	Ink.draw_picture(self, POLE, Vector2(middle - POLE_WIDTH * 0.5, 0.0))
	Ink.draw_picture(self, LEDGE, Vector2(middle - LEDGE_WIDTH * 0.5, _between(GROUND) - SNOW_DEPTH))
	var ink: Color = Color.WHITE if _is_taken else Ink.FADED
	var center: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
	Ink.draw_text(self, Ink.TITLE_FONT, Vector2(middle, 54.0), _title, 34, ink, center, 9)
	if not _is_taken:
		return
	if _is_ready:
		Ink.draw_text(self, Ink.TITLE_FONT, Vector2(middle, 82.0), "Ready", 28, Ink.FROST, center, 9)
	else:
		Ink.draw_text(self, Ink.TEXT_FONT, Vector2(middle, 75.0), _device, 17, Ink.CREAM, center)
