class_name Survival
extends Node2D
## One to four players against waves of enemies, until all players are down.
##
## Once a wave is beaten every player picks a [Buff], whoever died comes back, and everyone starts
## the next wave whole. Who plays is in [VersusSetup], the enemies are the work of [Crowd], and
## what comes in which wave is in [WavePlan].

enum Phase { GET_READY, WAVE, WAVE_WON, PICK, LOST }

const PLAYER: PackedScene = preload("res://pvp/duelist.tscn")
const PLAYER_PANEL: PackedScene = preload("res://survival/player_panel.tscn")
const PLAYER_TEAM: int = 1
## Players and enemies are on layers of their own, so that nobody gets stuck behind a friend.
const PLAYER_LAYER: int = 4
const ENEMY_LAYER: int = 8
const GROUND_LAYER: int = 1
## Who plays if this scene is started by itself.
const STAND_IN: String = "res://characters/wanderer.tres"
const GET_READY_TIME: float = 2.0
const SIGN_TIME: float = 1.4
const WON_TIME: float = 2.6
const LOST_TIME: float = 2.5
## How long someone with a life left lies there, and the share of health they get up with.
const RISES_AFTER: float = 2.5
const RISES_WITH: float = 0.5
const STOPS_MOVING_AFTER: float = 2.5
## See [constant Duel.MOST_TICKS_AT_ONCE].
const MOST_TICKS_AT_ONCE: int = 4
## How much further down the jaw hangs when the panels fill the whole width.
const JAW_DROP: float = 112.0
const FALL_ROOM: float = 60.0

## Zoom of the camera when everyone is close together, and the furthest it goes out.
@export var nearest_zoom: float = 1.6
@export var farthest_zoom: float = 0.6

var phase: Phase = Phase.GET_READY
var wave: int = 0
var kills: int = 0

var _seats: Array[VersusSetup.Seat] = []
var _fighters: Array[FighterController] = []
var _bodies: Array[FighterBody] = []
var _devices: Array[PlayerDevice] = []
var _builds: Array[PlayerBuild] = []
var _panels: Array[PlayerPanel] = []
## How long each player has been dead.
var _dead_times: PackedFloat32Array = []
var _plan: WavePlan
## How many enemies this wave has. The plan may already be that of the next one.
var _plan_size: int = 0
var _spawns: Array[Vector2] = []
var _phase_time: float = 0.0
var _fall_limit: float = 0.0
var _usual_ticks_at_once: int = Engine.max_physics_steps_per_frame

@onready var _map: Node2D = $Map
@onready var _camera: SharedCamera = $Camera
@onready var _splatter: Splatter = $Splatter
@onready var _crowd: Crowd = $Crowd
@onready var _hit_view: HitView = $HitView
@onready var _banner: Announcement = $Interface/Banner
@onready var _jaw: WaveJaw = $Interface/Jaw
@onready var _help: PromptLine = $Interface/Help
@onready var _row: HBoxContainer = $Interface/Players
@onready var _picker: BuffPicker = $Interface/Center/BuffPicker
@onready var _pause_menu: PauseMenu = $Interface/PauseMenu


func _ready() -> void:
	# After every blow of the tick has landed.
	process_physics_priority = 30
	Engine.max_physics_steps_per_frame = MOST_TICKS_AT_ONCE
	_seats = VersusSetup.seats.filter(
		func(seat: VersusSetup.Seat) -> bool: return not seat.is_computer
	)
	if _seats.is_empty():
		_seats = [_create_stand_in()]
	_read_map()
	for index: int in _seats.size():
		_add_player(index, _seats[index])
	if _seats.size() > 2:
		_jaw.position.y += JAW_DROP
	_crowd.players = _fighters
	_crowd.player_bodies = _bodies
	_crowd.fill(WavePlan.MOST_AT_ONCE)
	_crowd.enemy_fell.connect(_on_enemy_fell)
	_crowd.enemy_was_hit.connect(_on_enemy_was_hit)
	_picker.finished.connect(_start_wave)
	_pause_menu.opened.connect(_hit_view.let_go)
	_pause_menu.resumed.connect(_ignore_held)
	Input.joy_connection_changed.connect(_on_gamepad_changed)
	_help.text = _describe_controls()
	if _devices.any(func(device: PlayerDevice) -> bool: return device != null and device.is_touch()):
		TouchControls.fit_between(_help)
		TouchControls.make_room_for_pause(_row)
	StillPicture.keep(_help)
	var has_mouse: bool = _devices.any(
		func(device: PlayerDevice) -> bool: return device.kind != PlayerDevice.Kind.GAMEPAD
	)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if has_mouse else Input.MOUSE_MODE_HIDDEN
	_plan_next_wave()
	_start_wave()
	_camera.targets.assign(_fighters)
	_camera.snap.call_deferred()


func _exit_tree() -> void:
	Engine.max_physics_steps_per_frame = _usual_ticks_at_once
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	_phase_time += delta
	_watch_players(delta)
	for enemy: WaveEnemy in _crowd.get_enemies():
		if enemy.is_alive() and enemy.position.y > _fall_limit:
			enemy.body.kill()
	match phase:
		Phase.GET_READY:
			if _phase_time >= GET_READY_TIME:
				_begin_wave()
		Phase.WAVE:
			if _phase_time >= SIGN_TIME:
				_banner.text = ""
			_jaw.show_wave(wave, _crowd.count_left(), _plan_size, kills)
			if _is_everyone_down():
				_lose()
			elif _crowd.count_left() == 0:
				_win_wave()
		Phase.WAVE_WON:
			if _phase_time >= WON_TIME:
				_let_pick()


## Returns the fighter of [param player], counted from 0.
func get_fighter(player: int) -> FighterController:
	return _fighters[player]


func _read_map() -> void:
	for spawn: Node in _map.get_node(^"Spawns").get_children():
		_spawns.append((spawn as Node2D).global_position)
	for entrance: Node in _map.get_node(^"EnemySpawns").get_children():
		_crowd.entrances.append((entrance as Node2D).global_position)
	var area: ReferenceRect = _map.get_node(^"Area")
	_camera.area = area.get_global_rect()
	_camera.nearest_zoom = nearest_zoom
	_camera.farthest_zoom = farthest_zoom
	_fall_limit = _camera.area.end.y + FALL_ROOM


func _add_player(index: int, seat: VersusSetup.Seat) -> void:
	var fighter: FighterController = PLAYER.instantiate()
	fighter.name = "Player%d" % (index + 1)
	fighter.position = _spawns[index % _spawns.size()]
	fighter.collision_layer = PLAYER_LAYER
	fighter.collision_mask = GROUND_LAYER | ENEMY_LAYER
	(fighter.get_node(^"Character") as DamageableCharacter).definition = seat.character
	var build: PlayerBuild = PlayerBuild.new(fighter)
	var color: Color = seat.get_color()
	var title: String = seat.get_player_name()
	var device: PlayerDevice = fighter.get_node(^"Device")
	device.kind = seat.kind
	device.gamepad = seat.gamepad
	(fighter.get_node(^"Reach") as ReachCursor).tint = color
	var tag: NameTag = NameTag.new()
	tag.text = "P%d" % (seat.number + 1)
	tag.color = color
	fighter.add_child(tag)
	var body: FighterBody = fighter.get_node(^"Body")
	body.team = PLAYER_TEAM
	add_child(fighter)
	body.was_hit.connect(build.on_was_hit)
	_hit_view.watch(body)
	var panel: PlayerPanel = PLAYER_PANEL.instantiate()
	if index == 1 and _seats.size() == 2:
		# The jaw hangs between two players, and under a row of more.
		panel.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_row.add_child(panel)
	panel.watch(fighter, body, build, "%s: %s" % [title, seat.character_name], color)
	_fighters.append(fighter)
	_bodies.append(body)
	_devices.append(device)
	_builds.append(build)
	_panels.append(panel)
	_dead_times.append(0.0)


## Gets everyone on their feet and announces the next wave.
func _start_wave() -> void:
	wave += 1
	for piece: Node in get_tree().get_nodes_in_group(LoosePiece.GROUP):
		piece.queue_free()
	for index: int in _fighters.size():
		var was_dead: bool = _bodies[index].is_dead()
		_make_whole(index)
		if was_dead:
			_put_back(index)
		_panels[index].show_buffs()
		_devices[index].buttons_enabled = true
		_devices[index].ignore_held()
	_help.show()
	_set_phase(Phase.GET_READY)
	_banner.text = "Wave %d" % wave
	if _plan.has_boss():
		_banner.text += "\nA warlord is coming"
	_plan_size = _plan.enemies.size()
	_jaw.show_wave(wave, _plan_size, _plan_size, kills)


## Works out the wave after this one while there is time for it.
func _plan_next_wave() -> void:
	_plan = WavePlan.create(wave + 1, _fighters.size())
	_crowd.prepare(_plan)


func _begin_wave() -> void:
	_set_phase(Phase.WAVE)
	_crowd.start()


func _win_wave() -> void:
	_set_phase(Phase.WAVE_WON)
	_banner.text = "Wave %d beaten" % wave


func _let_pick() -> void:
	_set_phase(Phase.PICK)
	_banner.text = ""
	_help.hide()
	for index: int in _fighters.size():
		_devices[index].buttons_enabled = false
	_plan_next_wave()
	_picker.open("Wave %d beaten. Pick a buff" % wave, _seats, _builds)


func _lose() -> void:
	_set_phase(Phase.LOST)
	_crowd.stand_down()
	_banner.text = "Everyone is down"
	await get_tree().create_timer(LOST_TIME, false).timeout
	_banner.text = ""
	_pause_menu.open("You fell in wave %d, with %d killed" % [wave, kills], true)


## Counts how long the dead lie there, and lets those get up who have a life left.
func _watch_players(delta: float) -> void:
	var living: Array[Node2D] = []
	for index: int in _fighters.size():
		var fighter: FighterController = _fighters[index]
		if fighter.position.y > _fall_limit and not _bodies[index].is_dead():
			if phase == Phase.WAVE:
				_bodies[index].kill()
			else:
				# Between waves nobody loses a life over a careless step.
				_put_back(index)
		if not _bodies[index].is_dead():
			_dead_times[index] = 0.0
			living.append(fighter)
			continue
		_hold(fighter)
		_dead_times[index] += delta
		if _dead_times[index] >= STOPS_MOVING_AFTER:
			fighter.character.auto_animate = false
		if _dead_times[index] >= RISES_AFTER and _can_rise(index):
			_rise(index)
	# The camera stays where the last one fell.
	if not living.is_empty():
		_camera.targets = living


func _can_rise(index: int) -> bool:
	return _builds[index].lives_left > 0 and phase in [Phase.WAVE, Phase.WAVE_WON]


func _rise(index: int) -> void:
	var left: int = _builds[index].lives_left - 1
	var fell_off: bool = _fighters[index].position.y > _fall_limit
	_make_whole(index)
	_builds[index].lives_left = left
	_bodies[index].vitals.health = _bodies[index].get_most_health() * RISES_WITH
	_builds[index].update()
	if fell_off:
		_put_back(index)


## Heals a fighter and gives back all that was cut or knocked off.
func _make_whole(index: int) -> void:
	var fighter: FighterController = _fighters[index]
	fighter.climbing.let_go()
	fighter.character.stop_action()
	fighter.character.auto_animate = true
	fighter.set_physics_process(true)
	_builds[index].restore()
	(fighter.get_node(^"CombatControls") as AttackControls).reset()


## Puts a fighter where it started.
func _put_back(index: int) -> void:
	var fighter: FighterController = _fighters[index]
	fighter.velocity = Vector2.ZERO
	fighter.position = _spawns[index % _spawns.size()]
	fighter.reset_physics_interpolation()


## Everyone is down for good: nobody lives, and nobody will get up again.
func _is_everyone_down() -> bool:
	for index: int in _bodies.size():
		if not _bodies[index].is_dead() or _builds[index].lives_left > 0:
			return false
	return true


## Keeps the body of a dead fighter where it is. What falls over is the [Ragdoll].
func _hold(fighter: FighterController) -> void:
	if not fighter.is_physics_processing():
		return
	fighter.climbing.let_go()
	fighter.velocity = Vector2.ZERO
	fighter.set_physics_process(false)


func _on_enemy_fell(_enemy: WaveEnemy, killer: FighterBody) -> void:
	kills += 1
	var index: int = _bodies.find(killer)
	if index >= 0:
		_builds[index].on_killed_someone()


func _on_enemy_was_hit(
	enemy: WaveEnemy, blow: Blow, outcome: Vitals.Outcome, _was_blocked: bool
) -> void:
	var index: int = _bodies.find(blow.attacker)
	if index < 0:
		return
	if outcome.health_lost > 0.0:
		_builds[index].on_hurt_someone(outcome.health_lost)
	if blow.kind == AttackBook.Kind.KICK:
		enemy.body.shove *= _builds[index].kick_shove


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	_phase_time = 0.0


func _ignore_held() -> void:
	for device: PlayerDevice in _devices:
		device.ignore_held()


func _on_gamepad_changed(gamepad: int, is_connected_now: bool) -> void:
	if is_connected_now:
		return
	for index: int in _devices.size():
		var device: PlayerDevice = _devices[index]
		if device.kind == PlayerDevice.Kind.GAMEPAD and device.gamepad == gamepad:
			var number: int = _seats[index].number + 1
			_pause_menu.open("The controller of player %d is gone. Plug it in again" % number)


func _describe_controls() -> String:
	var lines: PackedStringArray = []
	for device: PlayerDevice in _devices:
		var help: String = device.get_help()
		if not help in lines:
			lines.append(help)
	return "\n".join(lines)


func _create_stand_in() -> VersusSetup.Seat:
	var seat: VersusSetup.Seat = VersusSetup.Seat.new()
	seat.kind = PlayerDevice.Kind.ANY
	seat.character = load(STAND_IN)
	seat.character_name = seat.character.display_name
	return seat
