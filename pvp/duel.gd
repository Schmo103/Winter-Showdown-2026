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
const PANEL: PackedScene = preload("res://pvp/fighter_panel.tscn")
## How far from the middle of the map the outer ones of more than two fighters start.
const SPREAD: float = 420.0
## Who fights if this scene is started by itself.
const STAND_INS: Array[String] = ["res://characters/wanderer.tres", "res://characters/sellsword.tres"]
const COUNTDOWN_TIME: float = 1.6
## Two fighters have room for longer blades than four.
const WIDE_PANEL: float = 340.0
## How long "Fight!" stays, and how long the end of a round is shown.
const START_SIGN_TIME: float = 0.7
## How long the controls stay on the screen in the first fight. After that, pausing shows them.
const HELP_TIME: float = 6.0
const ROUND_OVER_TIME: float = 3.2
## How long the words stay that sudden death begins with.
const SUDDEN_DEATH_SIGN_TIME: float = 2.2
const SUDDEN_DEATH_CLOTH: Color = Color(0.5, 0.06, 0.09)
## Most ticks the game catches up at once after a slow frame. With more, the catching up makes the
## next frame slow too, and one hitch turns into a row of them.
const MOST_TICKS_AT_ONCE: int = 4

## Below this height a fighter is lost.
@export var fall_limit: float = 260.0
## A fight that goes on for longer than this turns into [SuddenDeath].
@export_range(5.0, 600.0, 1.0, "suffix:s") var sudden_death_after: float = 45.0

var phase: Phase = Phase.COUNTDOWN
var score: MatchScore

var _fighters: Array[FighterController] = []
var _bodies: Array[FighterBody] = []
## The device of each player, or null for the computer.
var _devices: Array[PlayerDevice] = []
var _phase_time: float = 0.0
## Where the fighters start, from left to right.
var _places: PackedVector2Array = []
var _panels: Array[FighterPanel] = []
var _sudden_death: SuddenDeath = SuddenDeath.new()
var _usual_ticks_at_once: int = Engine.max_physics_steps_per_frame

@onready var _camera: SharedCamera = $Camera
@onready var _splatter: Splatter = $Splatter
@onready var _hit_view: HitView = $HitView
@onready var _banner: Announcement = $Interface/Banner
@onready var _help: PromptLine = $Interface/Help
@onready var _pause_menu: PauseMenu = $Interface/PauseMenu
@onready var _panel_row: HBoxContainer = $Interface/Panels


func _ready() -> void:
	# After every blow of the tick has landed.
	process_physics_priority = 30
	Engine.max_physics_steps_per_frame = MOST_TICKS_AT_ONCE
	if VersusSetup.seats.size() < 2:
		VersusSetup.seats = _create_stand_ins()
	score = MatchScore.new(VersusSetup.best_of, VersusSetup.seats.size())
	_places = _find_places(VersusSetup.seats.size())
	for seat: VersusSetup.Seat in VersusSetup.seats:
		_add_panel()
		_add_fighter(seat)
	add_child(_sudden_death)
	_sudden_death.build(_fighters, _bodies, fall_limit)
	_pause_menu.opened.connect(_hit_view.let_go)
	_pause_menu.opened.connect(_help.show)
	_pause_menu.resumed.connect(_help.hide)
	_pause_menu.resumed.connect(_ignore_held)
	Input.joy_connection_changed.connect(_on_gamepad_changed)
	_help.text = _describe_controls()
	if _devices.any(func(device: PlayerDevice) -> bool: return device != null and device.is_touch()):
		TouchControls.fit_between(_help)
		TouchControls.make_room_for_pause(_panel_row)
	StillPicture.keep(_help)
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
			_stop_watching(_fighters[index])
	match phase:
		Phase.COUNTDOWN:
			if _phase_time >= COUNTDOWN_TIME:
				_begin_fight()
		Phase.FIGHT:
			_step_signs()
			if _phase_time >= HELP_TIME:
				_help.hide()
			if _phase_time >= sudden_death_after and not _sudden_death.is_on:
				_begin_sudden_death()
			_camera.guest = _sudden_death.get_dragon()
			_point_out_opponents()
			if _find_standing().size() <= 1:
				_end_round()
		Phase.ROUND_OVER:
			if _phase_time >= ROUND_OVER_TIME:
				_start_round()


## Returns the fighter of [param player], counted from 0.
func get_fighter(player: int) -> FighterController:
	return _fighters[player]


## Returns where [param count] fighters start. Two use the places of the map, more spread out over
## its ground.
func _find_places(count: int) -> PackedVector2Array:
	var left: Marker2D = $Map/Spawns/Spawn1
	var right: Marker2D = $Map/Spawns/Spawn2
	if count == 2:
		return [left.position, right.position]
	var places: PackedVector2Array = []
	for index: int in count:
		var x: float = lerpf(-SPREAD, SPREAD, float(index) / (count - 1))
		places.append(Vector2(x, left.position.y))
	return places


## The first stands at the left edge of the window, the last at the right one.
func _add_panel() -> void:
	var panel: FighterPanel = PANEL.instantiate()
	if VersusSetup.seats.size() <= 2:
		panel.custom_minimum_size.x = WIDE_PANEL
	panel.size_flags_horizontal = Control.SIZE_EXPAND
	if _panels.size() == VersusSetup.seats.size() - 1:
		panel.size_flags_horizontal |= Control.SIZE_SHRINK_END
	elif not _panels.is_empty():
		panel.size_flags_horizontal |= Control.SIZE_SHRINK_CENTER
	_panel_row.add_child(panel)
	_panels.append(panel)


func _add_fighter(seat: VersusSetup.Seat) -> void:
	var index: int = _fighters.size()
	var fighter: FighterController = (COMPUTER if seat.is_computer else DUELIST).instantiate()
	fighter.name = "Player%d" % (seat.number + 1)
	fighter.position = _places[index]
	var character: DamageableCharacter = fighter.get_node(^"Character")
	character.definition = seat.character
	var device: PlayerDevice = fighter.get_node_or_null(^"Device")
	if device != null:
		device.kind = seat.kind
		device.gamepad = seat.gamepad
	else:
		_prepare_computer(fighter as Dummy)
	(fighter.get_node(^"Reach") as ReachCursor).tint = seat.get_color()
	var tag: NameTag = NameTag.new()
	tag.text = ("P%d" if device != null else "CPU %d") % (seat.number + 1)
	tag.color = seat.get_color()
	fighter.add_child(tag)
	add_child(fighter)
	_fighters.append(fighter)
	_devices.append(device)
	var body: FighterBody = fighter.get_node(^"Body")
	_bodies.append(body)
	_hit_view.watch(body)
	var title: String = "%s: %s" % [seat.get_player_name(), seat.character_name]
	_panels[index].watch(fighter, body, title, seat.get_color())


## The rounds put it back, not the dummy itself.
func _prepare_computer(dummy: Dummy) -> void:
	dummy.get_up_time = 0.0
	dummy.fall_limit = INF
	dummy.mode = Dummy.Mode.STAND


## Tells the fighters of the computer who there is to fight.
func _point_out_opponents() -> void:
	for fighter: FighterController in _fighters:
		if fighter is Dummy:
			(fighter as Dummy).choose_opponent(_bodies + _sudden_death.get_foes())


## Returns the players whose fighters are alive.
func _find_standing() -> Array[int]:
	var standing: Array[int] = []
	for index: int in _bodies.size():
		if not _bodies[index].is_dead():
			standing.append(index)
	return standing


func _start_round() -> void:
	_set_phase(Phase.COUNTDOWN)
	_sudden_death.clear()
	_splatter.clear()
	for piece: Node in get_tree().get_nodes_in_group(LoosePiece.GROUP):
		piece.queue_free()
	for index: int in _fighters.size():
		_put_back(index)
		_panels[index].show_rounds(score.wins[index], score.needed)
	_point_out_opponents()
	_camera.targets.assign(_fighters)
	_camera.snap.call_deferred()
	_banner.tint = Ink.BANNER
	_banner.text = "Round %d" % score.round_number


## Makes a fighter whole again and puts it where it starts.
func _put_back(index: int) -> void:
	var fighter: FighterController = _fighters[index]
	fighter.climbing.let_go()
	fighter.character.stop_action()
	fighter.velocity = Vector2.ZERO
	var place: Vector2 = _places[_find_place(index)]
	fighter.position = place
	fighter.stamina.fill(fighter.stamina_rules)
	fighter.reset_physics_interpolation()
	fighter.set_physics_process(true)
	_bodies[index].restore()
	if fighter is Dummy:
		(fighter as Dummy).mode = Dummy.Mode.STAND
	else:
		_devices[index].buttons_enabled = false
		# Toward the others. In the middle, that is either side.
		_devices[index].face(-1.0 if place.x > 0.0 else 1.0)
		(fighter.get_node(^"CombatControls") as AttackControls).reset()


## Returns which place [param player] starts from. Those in the middle have someone on both sides,
## so more than two take turns there.
func _find_place(player: int) -> int:
	if _places.size() == 2:
		return player
	return (player + score.round_number - 1) % _places.size()


func _begin_fight() -> void:
	_set_phase(Phase.FIGHT)
	_banner.text = "Fight!"
	for index: int in _fighters.size():
		if _devices[index] != null:
			_devices[index].buttons_enabled = true
		else:
			(_fighters[index] as Dummy).mode = Dummy.Mode.ATTACK


## The fight has gone on for too long. From now on nobody is safe.
func _begin_sudden_death() -> void:
	_sudden_death.begin()
	_banner.tint = SUDDEN_DEATH_CLOTH
	_banner.text = "Sudden death"


## Takes the words away that a fight and sudden death begin with.
func _step_signs() -> void:
	var since: float = _phase_time - sudden_death_after
	if _phase_time >= START_SIGN_TIME and (since < 0.0 or since >= SUDDEN_DEATH_SIGN_TIME):
		_banner.text = ""


func _end_round() -> void:
	_help.hide()
	_sudden_death.stand_down()
	_camera.guest = null
	var standing: Array[int] = _find_standing()
	var winner: int = MatchScore.NOBODY if standing.is_empty() else standing[0]
	score.finish_round(winner)
	for index: int in _fighters.size():
		_panels[index].show_rounds(score.wins[index], score.needed)
		if _fighters[index] is Dummy:
			(_fighters[index] as Dummy).mode = Dummy.Mode.STAND
	var champion: int = score.get_winner()
	if champion == MatchScore.NOBODY:
		_set_phase(Phase.ROUND_OVER)
		if winner == MatchScore.NOBODY:
			_banner.text = "The last ones fell together. Nobody gets this round"
			if _fighters.size() == 2:
				_banner.text = "Both fell. Nobody gets this round"
		else:
			_banner.dye(VersusSetup.seats[winner].get_color())
			_banner.text = "%s wins the round" % _name_of(winner)
		return
	_set_phase(Phase.MATCH_OVER)
	_banner.dye(VersusSetup.seats[champion].get_color())
	_banner.text = "%s wins the match" % _name_of(champion)
	for device: PlayerDevice in _devices:
		if device != null:
			device.buttons_enabled = false
	# Time to see the last blow, and to let go of the buttons.
	await get_tree().create_timer(ROUND_OVER_TIME * 0.5, false).timeout
	_banner.text = ""
	_pause_menu.open("%s wins, %s" % [_name_of(champion), _describe_result(champion)], true)


## Returns the rounds of [param champion], then those of the others from most to least.
func _describe_result(champion: int) -> String:
	var others: Array[int] = score.wins.duplicate()
	others.remove_at(champion)
	others.sort()
	others.reverse()
	return "%d to %s" % [score.wins[champion], ", ".join(others.map(str))]


func _name_of(player: int) -> String:
	return VersusSetup.seats[player].get_player_name()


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


## The camera stays with whoever still fights. Once the round is over, it does not move away.
func _stop_watching(fighter: FighterController) -> void:
	if phase == Phase.FIGHT and _find_standing().size() > 1:
		_camera.targets.erase(fighter)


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
		_pause_menu.open(
			"The controller of player %d is gone. Plug it in again" % (
				VersusSetup.seats[index].number + 1
			)
		)


func _describe_controls() -> String:
	var lines: PackedStringArray = []
	for index: int in _devices.size():
		var device: PlayerDevice = _devices[index]
		if device == null:
			continue
		var help: String = device.get_help()
		if not help in lines:
			lines.append(help)
	return "\n".join(lines)


## One player with whatever device there is, against the computer.
func _create_stand_ins() -> Array[VersusSetup.Seat]:
	var seats: Array[VersusSetup.Seat] = []
	for index: int in STAND_INS.size():
		var seat: VersusSetup.Seat = VersusSetup.Seat.new()
		seat.number = index
		seat.kind = PlayerDevice.Kind.ANY
		seat.is_computer = index > 0
		seat.character = load(STAND_INS[index])
		seat.character_name = seat.character.display_name
		seats.append(seat)
	return seats
