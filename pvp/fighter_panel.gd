class_name FighterPanel
extends VBoxContainer
## The name, rounds, health and stamina of one fighter, plain for now.

const LOW_HEALTH: float = 30.0
const HEALTH_TINT: Color = Color(1.0, 0.85, 0.45)
const LOW_TINT: Color = Color(1.0, 0.4, 0.35)

## Without the list of the armor and limbs, so that four fit next to each other.
@export var is_small: bool = false:
	set(value):
		is_small = value
		if is_node_ready():
			_vitals.visible = not is_small

var _body: FighterBody

@onready var _title: Label = $Title
@onready var _rounds: Label = $Rounds
@onready var _health: ProgressBar = $Health
@onready var _health_label: Label = $Health/Label
@onready var _stamina: StaminaBar = $Stamina
@onready var _vitals: VitalsView = $Vitals


## Shows [param fighter], whose body is [param body].
func watch(fighter: FighterController, body: FighterBody, title: String, color: Color) -> void:
	_body = body
	_title.text = title
	_title.modulate = color
	_health.max_value = body.rules.health
	_stamina.fighter = fighter
	_vitals.body = body
	_vitals.title = "Body"
	_vitals.visible = not is_small


## Shows one dot for each round won, and a ring for each that is [param needed] on top.
func show_rounds(won: int, needed: int) -> void:
	if needed == 0:
		_rounds.text = "Rounds won: %d" % won
		return
	_rounds.text = "Rounds won: %s%s  (%d of %d)" % [
		"● ".repeat(won), "○ ".repeat(maxi(needed - won, 0)), won, needed
	]


func _process(_delta: float) -> void:
	if _body == null or _body.vitals == null:
		return
	var health: float = _body.vitals.health
	_health.value = health
	_health.self_modulate = LOW_TINT if health <= LOW_HEALTH else HEALTH_TINT
	_health_label.text = "Health %d / %d" % [ceili(health), roundi(_health.max_value)]
