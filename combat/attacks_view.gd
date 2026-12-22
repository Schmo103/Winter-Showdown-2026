class_name AttacksView
extends HBoxContainer
## Names the ways to strike and block with their buttons, and lights up what is going on.

const MOVES: Array[String] = [
	"Left click: thrust",
	"Scroll up or R: overhead",
	"Scroll down or V: underhand",
	"F: kick",
	"Right click: block at the mouse",
]
const BLOCK: int = 4
const RESTING: Color = Color(0.82, 0.85, 0.9, 0.85)
const GOING_ON: Color = Color(1.0, 0.82, 0.35)
const GAP: int = 22

@export var body: FighterBody
@export var label_settings: LabelSettings

var _labels: Array[Label] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", GAP)
	for move: String in MOVES:
		var label: Label = Label.new()
		label.text = move
		label.label_settings = label_settings
		add_child(label)
		_labels.append(label)


func _process(_delta: float) -> void:
	var going_on: int = _find_move()
	for index: int in _labels.size():
		_labels[index].modulate = GOING_ON if index == going_on else RESTING


## Returns the place in [constant MOVES] of what the fighter does now, or -1.
func _find_move() -> int:
	var clip: ActionClip = body.character.get_action()
	if clip == null:
		return -1
	if body.is_guarding():
		return BLOCK
	return body.rules.attacks.kind_of(clip) if clip.kind == ActionClip.Kind.ATTACK else -1
