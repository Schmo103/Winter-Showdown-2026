class_name SeatPanel
extends PanelContainer
## One place on the join screen: who sits there, the character they are looking at and whether they
## are ready.

const PREVIEW_SCALE: float = 2.2

var _shown: CharacterDefinition

@onready var _title: Label = $Margin/List/Title
@onready var _device: Label = $Margin/List/Device
@onready var _stage: Control = $Margin/List/Stage
@onready var _preview: FighterCharacter = $Margin/List/Stage/Preview
@onready var _name: Label = $Margin/List/Name
@onready var _hint: Label = $Margin/List/Hint


func _ready() -> void:
	_preview.scale = Vector2.ONE * PREVIEW_SCALE
	_stage.resized.connect(_place_preview)
	_place_preview()


func set_title(text: String, color: Color) -> void:
	_title.text = text
	_title.modulate = color


func show_empty(hint: String) -> void:
	_device.text = "Empty"
	_name.text = ""
	_hint.text = hint
	_preview.hide()


## Shows [param seat] with a line that says what its player can do now.
func show_seat(seat: VersusSetup.Seat, name_line: String, hint: String) -> void:
	_device.text = seat.get_device_name()
	_name.text = name_line
	_hint.text = hint
	_preview.visible = seat.character != null
	if seat.character != null and seat.character != _shown:
		_shown = seat.character
		_preview.definition = seat.character
		_preview.reset_physics_interpolation()


## The feet stand at the bottom of the stage.
func _place_preview() -> void:
	_preview.position = Vector2(_stage.size.x * 0.5, _stage.size.y - 12.0)
	_preview.reset_physics_interpolation()
