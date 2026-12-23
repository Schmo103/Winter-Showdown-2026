class_name PlayerPanel
extends VBoxContainer
## Name, health, stamina and buffs of one player, small enough for four in a row.

const LOW_SHARE: float = 0.34
const HEALTH_TINT: Color = Color(1.0, 0.85, 0.45)
const LOW_TINT: Color = Color(1.0, 0.4, 0.35)
const DEAD_ALPHA: float = 0.5

var _body: FighterBody
var _build: PlayerBuild

@onready var _title: Label = $Title
@onready var _health: ProgressBar = $Health
@onready var _health_label: Label = $Health/Label
@onready var _stamina: StaminaBar = $Stamina
@onready var _buffs: Label = $Buffs


func watch(
	fighter: FighterController, body: FighterBody, build: PlayerBuild, title: String, color: Color
) -> void:
	_body = body
	_build = build
	_title.text = title
	_title.modulate = color
	_stamina.fighter = fighter


## Lists the buffs of the player, each one once.
func show_buffs() -> void:
	var words: PackedStringArray = []
	for buff_title: String in _build.names:
		var word: String = buff_title
		if _build.names.count(buff_title) > 1:
			word += " x%d" % _build.names.count(buff_title)
		if not word in words:
			words.append(word)
	_buffs.text = ", ".join(words)


func _process(_delta: float) -> void:
	if _body == null or _body.vitals == null:
		return
	var health: float = _body.vitals.health
	_health.max_value = _body.rules.health
	_health.value = health
	_health.self_modulate = LOW_TINT if health <= _health.max_value * LOW_SHARE else HEALTH_TINT
	_health_label.text = "Health %d / %d" % [ceili(health), roundi(_health.max_value)]
	modulate.a = 1.0
	if _body.is_dead():
		var gets_up: bool = _build.lives_left > 0
		_health_label.text = "Gets up again" if gets_up else "Down until the next wave"
		modulate.a = DEAD_ALPHA
