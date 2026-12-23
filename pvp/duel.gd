class_name Duel
extends Node2D
## A fight of two players on one computer, round after round. Who plays, and over how many rounds,
## is in [VersusSetup].
##
## A round ends when a fighter dies or falls off the level. If both do so in the same tick, nobody
## gets it and it is fought again.

enum Phase { COUNTDOWN, FIGHT, ROUND_OVER, MATCH_OVER }

const DUELIST: PackedScene = preload("res://pvp/duelist.tscn")
const COMPUTER: PackedScene = preload("res://combat/dummy/dummy.tscn")
## Who fights if this scene is started by itself.
const STAND_INS: Array[String] = ["res://characters/wanderer.tres", "res://characters/sellsword.tres"]
const COUNTDOWN_TIME: float = 1.6
## How long "Fight!" stays, and how long the end of a round is shown.
const START_SIGN_TIME: float = 0.7
const ROUND_OVER_TIME: float = 3.2
## Most ticks the game catches up at once after a slow frame. With more, the catching up makes the
## next frame slow too, and one hitch turns into a row of them.
const MOST_TICKS_AT_ONCE: int = 4

## Below this height a fighter is lost.
@export var fall_limit: float = 260.0

var phase: Phase = Phase.COUNTDOWN
var score: MatchScore

var _fighters: Array[FighterController] = []
var _bodies: Array[FighterBody] = []
## The device of each player, or null for the computer.
var _devices: Array[PlayerDevice] = []
var _phase_time: float = 0.0
var _usual_ticks_at_once: int = Engine.max_physics_steps_per_frame

@onready var _places: Array[Marker2D] = [$Map/Spawns/Spawn1, $Map/Spawns/Spawn2]
@onready var _camera: SharedCamera = $Camera
@onready var _splatter: Splatter = $Splatter
@onready var _hit_view: HitView = $HitView
@onready var _banner: Label = $Interface/Banner
@onready var _help: Label = $Interface/Help
@onready var _pause_menu: PauseMenu = $Interface/PauseMenu
@onready var _panels: Array[FighterPanel] = [$Interface/Panel1, $Interface/Panel2]


func _ready() -> void:
	# After every blow of the tick has landed.
	process_physics_priority = 30
	Engine.max_physics_steps_per_frame = MOST_TICKS_AT_ONCE
	if VersusSetup.seats.size() < VersusSetup.PLAYERS:
		VersusSetup.seats = _create_stand_ins()
	score = MatchScore.new(VersusSetup.best_of)
	for index: int in VersusSetup.PLAYERS:
		_add_fighter(index, VersusSetup.seats[index])
	_introduce()
	_camera.targets.assign(_fighters)
	_pause_menu.opened.connect(_hit_view.let_go)
	_pause_menu.resumed.connect(_ignore_held)
	Input.joy_connection_changed.connect(_on_gamepad_changed)
	_help.text = _describe_controls()
	var has_mouse: bool = _devices.any(
		func(device: PlayerDevice) -> bool:
			return device != null and device.kind != PlayerDevice.Kind.GAMEPAD
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if has_mouse else Input.MOUSE_MODE_HIDDEN
	_start_round()


func _exit_tree() -> void:
	Engine.max_physics_steps_per_frame = _usual_ticks_at_once
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	_phase_time += delta
	for index: int in _fighters.size():
		if _fighters[index].position.y > fall_limit:
			_bodies[index].kill()
		if _bodies[index].is_dead():
			_hold(_fighters[index])
	match phase:
		Phase.COUNTDOWN:
			if _phase_time >= COUNTDOWN_TIME:
				_begin_fight()
		Phase.FIGHT:
			if _phase_time >= START_SIGN_TIME:
				_banner.text = ""
			if _bodies.any(func(body: FighterBody) -> bool: return body.is_dead()):
				_end_round()
		Phase.ROUND_OVER:
			if _phase_time >= ROUND_OVER_TIME:
				_start_round()


## Returns the fighter of [param player], counted from 0.
func get_fighter(player: int) -> FighterController:
	return _fighters[player]


func _add_fighter(index: int, seat: VersusSetup.Seat) -> void:
	var fighter: FighterController = (COMPUTER if seat.is_computer else DUELIST).instantiate()
	fighter.name = "Player%d" % (index + 1)
	fighter.position = _places[index].position
	var character: DamageableCharacter = fighter.get_node(^"Character")
	character.definition = seat.character
	var device: PlayerDevice = fighter.get_node_or_null(^"Device")
	if device != null:
		device.kind = seat.kind
		device.gamepad = seat.gamepad
		(fighter.get_node(^"Reach") as ReachCursor).tint = VersusSetup.COLORS[index]
	else:
		_prepare_computer(fighter as Dummy)
	var tag: NameTag = NameTag.new()
	tag.text = "P%d" % (index + 1) if device != null else "CPU"
	tag.color = VersusSetup.COLORS[index]
	fighter.add_child(tag)
	add_child(fighter)
	_fighters.append(fighter)
	_devices.append(device)
	var body: FighterBody = fighter.get_node(^"Body")
	_bodies.append(body)
	_hit_view.watch(body)
	var title: String = "Player %d: %s" % [index + 1, seat.character_name]
	_panels[index].watch(fighter, body, title, VersusSetup.COLORS[index])


## The rounds put it back, not the dummy itself.
func _prepare_computer(dummy: Dummy) -> void:
	dummy.get_up_time = 0.0
	dummy.fall_limit = INF
	dummy.mode = Dummy.Mode.STAND


## Tells a fighter of the computer who the other one is.
func _introduce() -> void:
	for index: int in _fighters.size():
		var dummy: Dummy = _fighters[index] as Dummy
		if dummy != null:
			var other: int = 1 - index
			dummy.opponent = _fighters[other]
			dummy.brain.meet(_bodies[index], _bodies[other])


func _start_round() -> void:
	_set_phase(Phase.COUNTDOWN)
	_splatter.clear()
	for piece: Node in get_tree().get_nodes_in_group(LoosePiece.GROUP):
		piece.queue_free()
	for index: int in _fighters.size():
		_put_back(index)
		_panels[index].show_rounds(score.wins[index], score.needed)
	_camera.snap.call_deferred()
	_banner.text = "Round %d" % score.round_number


## Makes a fighter whole again and puts it where it starts.
func _put_back(index: int) -> void:
	var fighter: FighterController = _fighters[index]
	fighter.climbing.let_go()
	fighter.character.stop_action()
	fighter.velocity = Vector2.ZERO
	fighter.position = _places[index].position
	fighter.stamina.fill(fighter.stamina_rules)
	fighter.reset_physics_interpolation()
	fighter.set_physics_process(true)
	_bodies[index].restore()
	if fighter is Dummy:
		(fighter as Dummy).mode = Dummy.Mode.STAND
	else:
		_devices[index].buttons_enabled = false
		_devices[index].face(signf(_places[1 - index].position.x - _places[index].position.x))
		(fighter.get_node(^"CombatControls") as AttackControls).reset()


func _begin_fight() -> void:
	_set_phase(Phase.FIGHT)
	_banner.text = "Fight!"
	for index: int in _fighters.size():
		if _devices[index] != null:
			_devices[index].buttons_enabled = true
		else:
			(_fighters[index] as Dummy).mode = Dummy.Mode.ATTACK


func _end_round() -> void:
	var winner: int = MatchScore.NOBODY
	for index: int in _bodies.size():
		if not _bodies[index].is_dead():
			winner = index
	score.finish_round(winner)
	for index: int in _fighters.size():
		_panels[index].show_rounds(score.wins[index], score.needed)
		if _fighters[index] is Dummy:
			(_fighters[index] as Dummy).mode = Dummy.Mode.STAND
	var champion: int = score.get_winner()
	if champion == MatchScore.NOBODY:
		_set_phase(Phase.ROUND_OVER)
		_banner.text = "Player %d wins the round" % (winner + 1)
		if winner == MatchScore.NOBODY:
			_banner.text = "Both fell. Nobody gets this round"
		return
	_set_phase(Phase.MATCH_OVER)
	_banner.text = "Player %d wins the match" % (champion + 1)
	for device: PlayerDevice in _devices:
		if device != null:
			device.buttons_enabled = false
	# Time to see the last blow, and to let go of the buttons.
	await get_tree().create_timer(ROUND_OVER_TIME * 0.5, false).timeout
	_banner.text = ""
	var result: String = "%d to %d" % [score.wins[champion], score.wins[1 - champion]]
	_pause_menu.open("Player %d wins, %s" % [champion + 1, result], true)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0


## Keeps the body of a dead fighter where it is. What falls over is the [Ragdoll].
func _hold(fighter: FighterController) -> void:
	if not fighter.is_physics_processing():
		return
	fighter.climbing.let_go()
	fighter.velocity = Vector2.ZERO
	fighter.set_physics_process(false)


func _ignore_held() -> void:
	for device: PlayerDevice in _devices:
		if device != null:
			device.ignore_held()


func _on_gamepad_changed(gamepad: int, is_connected_now: bool) -> void:
	if is_connected_now:
		return
	for index: int in _devices.size():
		var device: PlayerDevice = _devices[index]
		if device == null or device.kind != PlayerDevice.Kind.GAMEPAD or device.gamepad != gamepad:
			continue
		_pause_menu.open("The controller of player %d is gone. Plug it in again" % (index + 1))


func _describe_controls() -> String:
	var lines: PackedStringArray = []
	for index: int in _devices.size():
		var device: PlayerDevice = _devices[index]
		if device == null:
			continue
		var is_pad: bool = device.kind == PlayerDevice.Kind.GAMEPAD
		var help: String = ControlLayout.GAMEPAD_HELP if is_pad else ControlLayout.KEYBOARD_HELP
		if not help in lines:
			lines.append(help)
	return "\n".join(lines)


## One player with whatever device there is, against the computer.
func _create_stand_ins() -> Array[VersusSetup.Seat]:
	var seats: Array[VersusSetup.Seat] = []
	for index: int in VersusSetup.PLAYERS:
		var seat: VersusSetup.Seat = VersusSetup.Seat.new()
		seat.kind = PlayerDevice.Kind.ANY
		seat.is_computer = index > 0
		seat.character = load(STAND_INS[index])
		seat.character_name = seat.character.display_name
		seats.append(seat)
	return seats
