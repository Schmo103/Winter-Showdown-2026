extends SceneTree
## Plays wave survival by itself and writes down where the time of each frame goes.
##
## Run it with [code]godot --path . -s res://survival/tools/speed_test.gd -- result.txt[/code].
## It takes about two minutes. Nobody can die, so that every run is about as heavy.

const LOOKS: Array[String] = ["sellsword", "wanderer", "huntress", "grave_knight"]
const WAVE: int = 9
const SECONDS: float = 14.0
const WARM_UP: float = 5.0
## Players, whether the picture is kept to the speed of the screen, and the size of the window.
const RUNS: Array[Array] = [
	[1, true, Vector2i(1280, 720)],
	[1, false, Vector2i(1280, 720)],
	[1, false, Vector2i(1920, 1080)],
	[2, false, Vector2i(1280, 720)],
	[4, false, Vector2i(1280, 720)],
	[4, true, Vector2i(1920, 1080)],
]
const STILL_FRAMES: int = 40


## Calls something before or after everything else of a tick and a frame.
class Clock:
	extends Node
	var on_tick: Callable
	var on_frame: Callable

	func _physics_process(_delta: float) -> void:
		on_tick.call()

	func _process(_delta: float) -> void:
		on_frame.call()


var _lines: PackedStringArray = []
var _run: int = -1
var _game: Survival
## Seconds by the clock since this run began.
var _time: float = 0.0
var _ticks: int = 0
var _tick_from: int = 0
var _frame_from: int = 0
var _last: int = 0
var _ticks_now: int = 0
## The numbers of every frame, by name.
var _numbers: Dictionary[String, PackedFloat32Array] = {}
var _held: Dictionary[int, bool] = {}
## What is hidden one after the other to see what drawing it costs.
var _parts: Array[Array] = []
var _part: int = -1
var _part_frames: int = 0


func _initialize() -> void:
	var first: Clock = Clock.new()
	first.process_physics_priority = -100000
	first.process_priority = -100000
	first.on_tick = func() -> void: _tick_from = Time.get_ticks_usec()
	first.on_frame = func() -> void: _frame_from = Time.get_ticks_usec()
	var last: Clock = Clock.new()
	last.process_physics_priority = 100000
	last.process_priority = 100000
	last.on_tick = func() -> void:
		_note("tick", (Time.get_ticks_usec() - _tick_from) / 1000.0)
		_ticks_now += 1
	last.on_frame = func() -> void: _note("scripts", (Time.get_ticks_usec() - _frame_from) / 1000.0)
	for clock: Clock in [first, last]:
		clock.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child(clock)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_say("%s, %s, %s, %d cores" % [
		OS.get_name(), RenderingServer.get_video_adapter_name(),
		OS.get_processor_name(), OS.get_processor_count()
	])
	_say("Godot %s, debug build %s, screen %s at %.0f Hz" % [
		Engine.get_version_info().string, OS.is_debug_build(),
		DisplayServer.screen_get_size(), DisplayServer.screen_get_refresh_rate()
	])
	_next_run.call_deferred()


func _say(text: String) -> void:
	_lines.append(text)
	print(text)


func _note(what: String, value: float) -> void:
	if _time < WARM_UP or _part >= 0:
		return
	if not _numbers.has(what):
		_numbers[what] = PackedFloat32Array()
	_numbers[what].append(value)


func _next_run() -> void:
	_run += 1
	_part = -1
	_time = 0.0
	_ticks = 0
	_last = 0
	_numbers.clear()
	_held.clear()
	if _run >= RUNS.size():
		var to: PackedStringArray = OS.get_cmdline_user_args()
		if not to.is_empty():
			FileAccess.open(to[0], FileAccess.WRITE).store_string("\n".join(_lines) + "\n")
		quit()
		return
	seed(5)
	paused = false
	root.size = RUNS[_run][2]
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if RUNS[_run][1] else DisplayServer.VSYNC_DISABLED
	)
	var seats: Array[VersusSetup.Seat] = []
	for index: int in RUNS[_run][0]:
		var seat: VersusSetup.Seat = VersusSetup.Seat.new()
		seat.kind = PlayerDevice.Kind.GAMEPAD
		seat.gamepad = index + 4
		seat.number = index
		seat.character = load("res://characters/%s.tres" % LOOKS[index])
		seat.character_name = LOOKS[index]
		seats.append(seat)
	VersusSetup.seats = seats
	_game = null
	change_scene_to_file("res://survival/survival.tscn")


func _physics_process(_delta: float) -> bool:
	if not current_scene is Survival or _part >= 0:
		return false
	_ticks += 1
	if _game != current_scene:
		_game = current_scene
		_game.wave = WAVE - 1
		_game._plan_next_wave()
		_game._start_wave()
	if _game.phase == Survival.Phase.PICK:
		_press(4, JOY_BUTTON_A, _ticks % 30 < 10)
		return false
	for index: int in _game._fighters.size():
		_play(index)
	return false


func _play(index: int) -> void:
	var pad: int = index + 4
	var me: FighterController = _game.get_fighter(index)
	var body: FighterBody = _game._bodies[index]
	if not body.is_dead():
		body.vitals.health = body.get_most_health()
	var nearest: WaveEnemy = null
	for enemy: WaveEnemy in _game._crowd.get_enemies():
		if not enemy.is_alive():
			continue
		var away: float = enemy.global_position.distance_to(me.global_position)
		if nearest == null or away < nearest.global_position.distance_to(me.global_position):
			nearest = enemy
	var gap: float = nearest.position.x - me.position.x if nearest != null else 0.0
	var reach: float = body.get_easy_reach()
	_push(pad, JOY_AXIS_LEFT_X, signf(gap) if absf(gap) > reach * 0.9 else 0.0)
	_push(pad, JOY_AXIS_RIGHT_X, signf(gap))
	var beat: int = (_ticks + index * 13) % 90
	var is_near: bool = nearest != null and absf(gap) < reach * 1.15
	_push(pad, JOY_AXIS_TRIGGER_RIGHT, 1.0 if is_near and beat % 45 < 12 else 0.0)
	_press(pad, JOY_BUTTON_RIGHT_SHOULDER, is_near and beat in range(25, 37))
	_press(pad, JOY_BUTTON_A, beat > 60 and beat < 75 and not is_near)


func _push(pad: int, axis: JoyAxis, value: float) -> void:
	var event: InputEventJoypadMotion = InputEventJoypadMotion.new()
	event.device = pad
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _press(pad: int, button: JoyButton, is_down: bool) -> void:
	var key: int = pad * 100 + button
	if _held.get(key, false) == is_down:
		return
	_held[key] = is_down
	var event: InputEventJoypadButton = InputEventJoypadButton.new()
	event.device = pad
	event.button_index = button
	event.pressed = is_down
	Input.parse_input_event(event)


func _process(_delta: float) -> bool:
	if _game == null or not is_instance_valid(_game):
		return false
	var now: int = Time.get_ticks_usec()
	if _last > 0:
		_time += (now - _last) / 1000000.0
	var screen: RID = root.get_viewport_rid()
	if _last > 0:
		_note("frame", (now - _last) / 1000.0)
		_note("ticks per frame", _ticks_now)
		_note("drawing, processor", RenderingServer.viewport_get_measured_render_time_cpu(screen))
		_note("drawing, graphics card", RenderingServer.viewport_get_measured_render_time_gpu(screen))
		_note(
			"draw calls",
			RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
			)
		)
	_last = now
	_ticks_now = 0
	if _part >= 0:
		_look_at_part()
	elif _numbers.get("frame", PackedFloat32Array()).size() > 5 and _time >= WARM_UP + SECONDS:
		_report()
		if not RUNS[_run][1] and RUNS[_run][0] in [1, 4]:
			_start_parts()
		else:
			_next_run()
	return false


func _report() -> void:
	_say("")
	_say("%d players, %s, %s" % [
		RUNS[_run][0], RUNS[_run][2], "kept to the screen" if RUNS[_run][1] else "as fast as it can"
	])
	for what: String in _numbers:
		var sorted: PackedFloat32Array = _numbers[what].duplicate()
		sorted.sort()
		var sum: float = 0.0
		for value: float in sorted:
			sum += value
		_say("  %-24s average %7.2f   middle %7.2f   slowest 5%% %7.2f   worst %7.2f" % [
			what, sum / sorted.size(), sorted[sorted.size() / 2],
			sorted[int(sorted.size() * 0.95)], sorted[-1]
		])


## Stops the game and hides one thing after the other.
func _start_parts() -> void:
	paused = true
	var fighters: Array[CanvasItem] = []
	for fighter: Node in _game._fighters + _game._crowd.get_enemies():
		if (fighter as CanvasItem).visible:
			fighters.append(fighter)
	_parts = [
		["everything shown", []],
		["without %d fighters" % fighters.size(), fighters],
		["without the map", [_game._map]],
		["without the texts", [_game.get_node(^"Interface")]],
		["without the blood", [_game._splatter]],
	]
	_part = 0
	_part_frames = 0
	_show_part(false)


func _show_part(on: bool) -> void:
	for item: Node in _parts[_part][1]:
		item.set(&"visible", on)


func _look_at_part() -> void:
	_part_frames += 1
	var screen: RID = root.get_viewport_rid()
	if _part_frames == 10:
		_parts[_part].append(Time.get_ticks_usec())
		_parts[_part].append(0.0)
	elif _part_frames > 10:
		_parts[_part][3] += RenderingServer.viewport_get_measured_render_time_gpu(screen)
	if _part_frames < 10 + STILL_FRAMES:
		return
	_say("    standing still, %-22s frame %6.2f   graphics card %6.2f" % [
		_parts[_part][0],
		(Time.get_ticks_usec() - _parts[_part][2]) / 1000.0 / STILL_FRAMES,
		_parts[_part][3] / STILL_FRAMES
	])
	_show_part(true)
	_part += 1
	_part_frames = 0
	if _part >= _parts.size():
		_next_run()
	else:
		_show_part(false)
