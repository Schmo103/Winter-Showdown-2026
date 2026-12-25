extends SceneTree
## Measures how far each drawn blow reaches and how high it lands, for [member DrawnBlow.reach] and
## [member DrawnBlow.hits_at]. Run it from the project folder with the name of a character:
## [codeblock]WHO=wanderer godot --headless --fixed-fps 60 -s combat/tools/measure_blows.gd[/codeblock]
## It prints one line for each blow: low, middle and high light ones, the heavy one up and the one down.
## A name that ends in -bare leaves the weapon out.

const NAMES: PackedStringArray = ["low", "mid", "high", "up", "down"]
const AIMS: PackedFloat32Array = [20.0, 55.0, 84.0, 60.0, 60.0]
const TARGET: String = "sellsword"
## Ticks to come to rest before each try.
const RESTS: int = 14
## The usual distance, where the height counts.
const USUAL: float = 80.0
const NEAREST: float = 80.0
const FURTHEST: float = 240.0

var _who: String = OS.get_environment("WHO")
var _demo: Node
var _attacker: Node2D
var _target: Dummy
var _body: FighterBody
var _tick: int = -4
var _blow: int = 0
var _hits_from: float = NEAREST
var _misses_from: float = FURTHEST
var _gap: float = USUAL
var _height: float = 0.0
var _has_hit: bool = false


func _initialize() -> void:
	_demo = (load("res://combat/combat_demo.tscn") as PackedScene).instantiate()
	root.add_child(_demo)


func _physics_process(_delta: float) -> bool:
	_tick += 1
	if _tick < 0:
		return false
	if _body == null:
		_set_up()
	_body.character.aim = 1.0
	_target.character.aim = -1.0
	var pad: Object = _attacker.get(&"pad")
	pad.set(&"has_aim", true)
	pad.set(&"aim", _target.position + Vector2(0.0, -AIMS[_blow]))
	if _tick == RESTS / 2:
		_place()
	elif _tick == RESTS:
		_has_hit = false
		_body.character.play_action(_find_blow().clip, 1.0)
	elif _tick > RESTS + 2:
		var clip: ActionClip = _body.character.get_action()
		if _has_hit or clip == null or _body.character.get_action_time() > clip.strike_to + 0.1:
			return _go_on()
	return false


func _set_up() -> void:
	_attacker = _demo.get_node(^"Player")
	_target = _demo.get_node(^"Dummy")
	_body = _attacker.get_node(^"Body")
	_target.opponent = null
	_target.mode = Dummy.Mode.STAND
	_attacker.get_node(^"Device").process_mode = Node.PROCESS_MODE_DISABLED
	var path: String = "res://characters/%s.tres"
	var known: CharacterDefinition = load(path % _who.trim_suffix("-bare")).duplicate()
	if _who.ends_with("-bare"):
		known.weapon = null
		known.shield = null
		known.parts = known.parts.filter(
			func(part: Resource) -> bool: return not part.get(&"group") in [&"weapon", &"shield"]
		)
	_body.character.definition = known
	_target.character.definition = load(path % TARGET)
	_target.body.was_hit.connect(_on_hit)


func _place() -> void:
	_body.restore()
	_target.body.restore()
	_target.position = _target._start
	_target.velocity = Vector2.ZERO
	_attacker.position = _target._start - Vector2(_gap * _body.get_size(), 0.0)
	_attacker.set(&"velocity", Vector2.ZERO)


func _find_blow() -> DrawnBlow:
	var known: AttackSet = _body.rules.attacks.find_set(_body.character.definition)
	match _blow:
		3:
			return known.heavy_up
		4:
			return known.heavy_down
	return known.lights[_blow]


func _on_hit(blow: Blow, _outcome: Vitals.Outcome, _was_blocked: bool) -> void:
	_has_hit = true
	if _gap == USUAL:
		var unit: float = _body.character.get_leg_length() * _body.get_size()
		_height = (_body.character.global_position.y - blow.point.y) / unit


## Looks for the furthest place that is still hit by halving what is left. Returns true at the end.
func _go_on() -> bool:
	if _gap != USUAL:
		if _has_hit:
			_hits_from = _gap
		else:
			_misses_from = _gap
	elif not _has_hit:
		print("Too short to measure: ", NAMES[_blow])
	_tick = 0
	if _misses_from - _hits_from >= 1.5:
		_gap = (_hits_from + _misses_from) * 0.5 + 0.01
		return false
	print("BLOW %s %s %.0f %.2f" % [_who, NAMES[_blow], _hits_from, _height])
	_blow += 1
	_gap = USUAL
	_hits_from = NEAREST
	_misses_from = FURTHEST
	if _blow == NAMES.size():
		quit()
	return _blow == NAMES.size()
