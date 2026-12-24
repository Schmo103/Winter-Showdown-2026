class_name CombatDemo
extends Node
## Lets the player of the single player demo fight a [Dummy]. Its scene is the demo's with
## this added.
##
## H puts the dummy back whole, J changes what it does, K gives it the next character's look, and L
## gives it a shield or takes that away.

## How long a dead player lies there, in seconds.
const DOWN_TIME: float = 3.0
const LOG_LINES: int = 6
const SHIELD: PartKit = preload(
	"res://addons/character_designer/presets/kits/shield/hero_round_shield.tres"
)
const NO_SHIELD: PartKit = preload(
	"res://addons/character_designer/presets/kits/shield/hero_none.tres"
)

@export var player: FighterController
@export var dummy: Dummy
@export var splatter: Splatter
@export var log_label: PromptLine
@export var player_plate: FighterPlate
@export var dummy_plate: FighterPlate
## What the dummy can look like. Any saved character works.
@export_dir var looks_folder: String = "res://characters"

var _log: PackedStringArray = []
var _looks: Array[CharacterDefinition] = []
var _look: int = 0

@onready var _demo: Node = get_parent()
@onready var _body: FighterBody = player.get_node("Body")
@onready var _controls: CombatControls = player.get_node("CombatControls")


func _ready() -> void:
	player_plate.watch(player, _body, "You", VersusSetup.COLORS[0])
	dummy_plate.watch(dummy, dummy.body, "Dummy", Ink.CREAM)
	_looks.append(dummy.character.definition)
	for file: String in DirAccess.get_files_at(looks_folder):
		var path: String = looks_folder.path_join(file.trim_suffix(".remap"))
		if path.get_extension() == "tres":
			_looks.append(load(path) as CharacterDefinition)
	_body.was_hit.connect(_on_hit.bind("You"))
	dummy.body.was_hit.connect(_on_hit.bind("Dummy"))
	_body.died.connect(_on_player_died)
	_body.restored.connect(_let_play.bind(true))
	_show_log()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_H:
			dummy.get_up()
			_clean_up()
		KEY_J:
			dummy.mode = (dummy.mode + 1) % Dummy.Mode.size() as Dummy.Mode
			_show_log()
		KEY_K:
			_look = (_look + 1) % _looks.size()
			dummy.character.definition = _looks[_look]
			_show_log()
		KEY_L:
			_change_shield()
			_show_log()


## Gives the dummy a shield, or takes away the one it has.
func _change_shield() -> void:
	var has_one: bool = dummy.character.has_shield()
	# A copy, so the saved character stays as it is.
	var look: CharacterDefinition = _looks[_look].duplicate_deep()
	(NO_SHIELD if has_one else SHIELD).put_on(look)
	dummy.character.definition = look


func _clean_up() -> void:
	splatter.clear()
	for piece: Node in get_tree().get_nodes_in_group(LoosePiece.GROUP):
		piece.queue_free()


func _on_player_died() -> void:
	_let_play(false)
	await get_tree().create_timer(DOWN_TIME, true, true).timeout
	if _body.is_dead():
		_demo.call(&"_return_to_start")
		_body.restore()


## Hands the fighter to the player, or takes it away.
func _let_play(on: bool) -> void:
	if not on and player.climbing != null and player.climbing.is_climbing():
		player.climbing.let_go()
	player.velocity = Vector2.ZERO
	player.set_physics_process(on)
	_controls.input_enabled = on
	_controls.reset()


func _on_hit(blow: Blow, outcome: Vitals.Outcome, was_blocked: bool, who: String) -> void:
	var place: String = BodyZone.all()[blow.zone].label
	if blow.on != Blow.On.BODY:
		place = "shield" if blow.on == Blow.On.SHIELD else "weapon"
	var line: String = "%s: %s at %d px/s" % [who, place, roundi(blow.speed)]
	if was_blocked:
		match blow.result:
			Blow.Result.PARRIED:
				line += ", parried"
			Blow.Result.BROKE_GUARD:
				line += ", kicked the guard open"
			_:
				line += ", blocked %d" % roundi(outcome.stopped)
		if outcome.armor_broke:
			line += ", the shield broke"
		elif blow.directness() < _body.rules.glance_below:
			line += ", glanced off"
	else:
		line += ", %.1f damage" % outcome.health_lost
		if outcome.stopped > 0.0:
			line += ", armor stopped %.1f" % outcome.stopped
		if outcome.armor_broke:
			line += ", armor broke"
		if outcome.severed:
			line += ", came off" if Gore.cuts_off_limbs() else ", limb lost"
		if outcome.died:
			line += ", killed"
	_log.append(line)
	if _log.size() > LOG_LINES:
		_log.remove_at(0)
	_show_log()


func _show_log() -> void:
	log_label.text = (
		"\n".join(_log)
		+ "\nThe dummy (now %s) %s.   [H] put it back whole   [J] stand, attack or defend   [K] next look   [L] shield"
		% [_looks[_look].display_name, Dummy.MODE_NAMES[dummy.mode]]
	)
