class_name AttacksView
extends HBoxContainer
## Names the three attacks and their buttons, and lights up the one that is going on.

const BUTTONS: Array[String] = ["Left click", "Scroll up or R", "Scroll down or V"]
const NAMES: Array[String] = ["slash", "overhead", "thrust"]
const RESTING: Color = Color(0.82, 0.85, 0.9, 0.85)
const GOING_ON: Color = Color(1.0, 0.82, 0.35)
const GAP: int = 28

@export var character: ProceduralCharacter2D
@export var rules: CombatRules
@export var label_settings: LabelSettings

var _labels: Array[Label] = []


func _ready() -> void:
	add_theme_constant_override(&"separation", GAP)
	for index: int in NAMES.size():
		var label: Label = Label.new()
		label.label_settings = label_settings
		add_child(label)
		_labels.append(label)


func _process(_delta: float) -> void:
	if character == null or character.definition == null:
		return
	var known: AttackSet = rules.attacks.find_set(character.definition)
	var clip: ActionClip = character.get_action()
	for index: int in NAMES.size():
		var title: String = NAMES[index]
		if index == AttackBook.Kind.THRUST and known != null:
			title = known.thrust_name
		_labels[index].text = "%s: %s" % [BUTTONS[index], title]
		var is_on: bool = (
			clip != null
			and clip.kind == ActionClip.Kind.ATTACK
			and rules.attacks.kind_of(clip) == index
		)
		_labels[index].modulate = GOING_ON if is_on else RESTING
