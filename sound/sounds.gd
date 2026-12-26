class_name Sounds
extends Node
## Plays every sound of the game, and hangs what listens onto fighters, finishers, maps, menus and modes
## as they enter the tree. The game itself does not have to know about sounds.
##
## A player node of Godot turns a sound up over its first hundredth of a second, which takes the edge off
## every blow. So a few players run all the time, and [AudioStreamPlaybackPolyphonic] starts the clips in
## them at once. Each of those players is a lane, from the left of the screen to the right.
##
## In a browser the clips go to it directly, which is quicker than mixing them here, but they all come from
## the middle.

## Emitted for every clip that starts, with the seconds of it that were left out, for tests.
signal played(clip: SoundBank.Clip, skipped: float, volume: float)

const SECTION: String = "sound"
const VOLUME: String = "volume"
## What can be chosen in the settings, in steps of a tenth of the way.
const LEVELS: Array[int] = [10, 8, 6, 4, 2, 0]
const BUS: StringName = &"Sounds"
const LANE: String = "SoundLane%d"
const LANES: PackedFloat32Array = [-0.55, -0.28, 0.0, 0.28, 0.55]
const VOICES: int = 32
## Everything together, so that several blows at once stay clean.
const HEADROOM: float = -4.0
const CEILING: float = -0.5
## Quieter than this is not worth playing, in decibels.
const SILENT: float = -48.0
## How much is lost over one more screen width away from the middle, in decibels.
const FADES_BY: float = 26.0
const VARIES: float = 0.03
## The scenes with a wind of their own, see [MapSounds].
const PLACES: Array[String] = [
	"res://map/bell_gate/bell_gate.tscn", "res://map/wyrms_rest/wyrms_rest.tscn", "res://ui/menu_scene.tscn"
]
## What listens to whom, by class name.
const LISTENERS: Dictionary[StringName, String] = {
	&"FighterBody": "res://sound/fighter_sounds.gd",
	&"SkeletonBody": "res://sound/fighter_sounds.gd",
	&"Dragon": "res://sound/dragon_sounds.gd",
	&"SuddenDeath": "res://sound/sudden_death_sounds.gd",
	&"FinisherPlay": "res://sound/finisher_sounds.gd",
	&"LoosePiece": "res://sound/landing_sounds.gd",
	&"Ragdoll": "res://sound/landing_sounds.gd",
	&"Duel": "res://sound/mode_sounds.gd",
	&"Survival": "res://sound/mode_sounds.gd",
	&"JoinScreen": "res://sound/mode_sounds.gd",
	&"BuffPicker": "res://sound/buff_sounds.gd",
}

## The one that plays, or null before the game has started.
static var main: Sounds


## A clip that is playing. It stays valid after it has ended.
class Voice:
	extends RefCounted
	var volume: float
	var _lane: AudioStreamPlaybackPolyphonic
	var _id: int
	## Seconds left until it is silent, or below 0 while it is not fading.
	var _fades: float = -1.0
	var _fade_time: float = 0.0

	func is_playing() -> bool:
		return _lane != null and _lane.is_stream_playing(_id)

	## Turns it down and ends it, over [param seconds].
	func fade(seconds: float) -> void:
		if _fades >= 0.0 or not is_playing():
			return
		_fades = seconds
		_fade_time = seconds
		Sounds.main._fading.append(self)

	func _step(delta: float) -> bool:
		_fades -= delta
		if _fades <= 0.0 or not is_playing():
			if is_playing():
				_lane.stop_stream(_id)
			return true
		_lane.set_stream_volume(_id, volume + linear_to_db(_fades / _fade_time))
		return false


var bank: SoundBank
## When a key, a button, a stick or the mouse was last used, in milliseconds.
var last_input: int = 0
## Seconds since the first picture, like TIME in a shader.
var age: float = 0.0

var _lanes: Array[AudioStreamPlayer] = []
## For menus, which also sound while the game is stopped.
var _menu_lane: AudioStreamPlayer
var _fading: Array[Voice] = []


func _enter_tree() -> void:
	if OS.has_feature("dedicated_server"):
		return
	main = self
	bank = SoundBank.new()
	_add_buses()
	for index: int in LANES.size():
		_lanes.append(_add_lane(StringName(LANE % index)))
	_menu_lane = _add_lane(BUS)
	_menu_lane.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS
	for lane: AudioStreamPlayer in _lanes:
		lane.process_mode = Node.PROCESS_MODE_PAUSABLE
	set_volume(get_volume())
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if main == self:
		main = null


func _input(_event: InputEvent) -> void:
	last_input = Time.get_ticks_msec()


func _process(delta: float) -> void:
	age += delta
	for index: int in range(_fading.size() - 1, -1, -1):
		if _fading[index]._step(delta):
			_fading.remove_at(index)


## Plays something that happens at [param place] in the world, [param louder] decibels louder than usual. Its
## first [param skipped] seconds are left out. A [param pitch] of 0 lets it vary a little. Returns null if nobody
## could hear it.
func play_at(
	clip: SoundBank.Clip, place: Vector2, louder: float = 0.0, skipped: float = 0.0, pitch: float = 0.0
) -> Voice:
	if clip == null:
		return null
	var view: Viewport = get_viewport()
	var across: Vector2 = view.get_visible_rect().size
	# From -1 at the left edge of the screen to 1 at the right one.
	var seen: Vector2 = (view.get_canvas_transform() * place / across) * 2.0 - Vector2.ONE
	var outside: float = maxf(maxf(absf(seen.x), absf(seen.y)) - 1.0, 0.0)
	var volume: float = SoundLevels.of(clip.name) + louder - outside * 0.5 * FADES_BY
	var lane: int = clampi(roundi((seen.x + 1.0) * 0.5 * (LANES.size() - 1)), 0, LANES.size() - 1)
	return _play(_lanes[lane], clip, volume, skipped, pitch)


## Plays one of [param key] at [param place].
func play(key: StringName, place: Vector2, louder: float = 0.0, option: String = "") -> Voice:
	return play_at(bank.pick(key, option), place, louder)


## Plays one of [param key] for everyone alike, also while the game is stopped.
func tell(key: StringName, louder: float = 0.0) -> Voice:
	var clip: SoundBank.Clip = bank.pick(key)
	if clip == null:
		return null
	return _play(_menu_lane, clip, SoundLevels.of(clip.name) + louder, 0.0, 1.0)


func _play(
	lane: AudioStreamPlayer, clip: SoundBank.Clip, volume: float, skipped: float, pitch: float
) -> Voice:
	if volume < SILENT or get_volume() == 0:
		return null
	var playback: AudioStreamPlaybackPolyphonic = lane.get_stream_playback()
	if playback == null:
		return null
	if pitch <= 0.0:
		# A clip that has to be in time with something later keeps its speed.
		pitch = 1.0 if clip.at > 0.02 else randf_range(1.0 - VARIES, 1.0 + VARIES)
	var voice: Voice = Voice.new()
	voice.volume = volume
	voice._lane = playback
	voice._id = playback.play_stream(
		bank.get_stream(clip), skipped, volume, pitch, AudioServer.PLAYBACK_TYPE_DEFAULT, lane.bus
	)
	played.emit(clip, skipped, volume)
	return voice if voice._id != AudioStreamPlaybackPolyphonic.INVALID_ID else null


## Returns how loud the game is, from 0 to 10.
static func get_volume() -> int:
	if _volume < 0:
		_volume = LEVELS[0]
		var file: ConfigFile = ConfigFile.new()
		if file.load(GameSettings.FILE) == OK:
			var saved: Variant = file.get_value(SECTION, VOLUME, LEVELS[0])
			if saved is int and saved in LEVELS:
				_volume = saved
	return _volume


static func set_volume(value: int) -> void:
	_volume = value
	var bus: int = AudioServer.get_bus_index(BUS)
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, HEADROOM + linear_to_db(pow(value * 0.1, 1.5)))
		AudioServer.set_bus_mute(bus, value == 0)


## Goes on to the next level, from the loudest down to off and around, and saves it.
static func choose_next() -> void:
	set_volume(LEVELS[(LEVELS.find(get_volume()) + 1) % LEVELS.size()])
	var file: ConfigFile = ConfigFile.new()
	file.load(GameSettings.FILE)
	file.set_value(SECTION, VOLUME, get_volume())
	var error: Error = file.save(GameSettings.FILE)
	if error != OK:
		push_warning("Could not save %s: %s" % [GameSettings.FILE, error_string(error)])


static func get_label() -> String:
	return "off" if get_volume() == 0 else "%d%%" % (get_volume() * 10)


static var _volume: int = -1


func _add_buses() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	_add_bus(BUS, &"Master")
	if not OS.has_feature("web"):
		var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
		limiter.ceiling_db = CEILING
		AudioServer.add_bus_effect(AudioServer.get_bus_index(BUS), limiter)
	for index: int in LANES.size():
		_add_bus(StringName(LANE % index), BUS)
		if LANES[index] != 0.0 and not OS.has_feature("web"):
			var panner: AudioEffectPanner = AudioEffectPanner.new()
			panner.pan = LANES[index]
			AudioServer.add_bus_effect(AudioServer.get_bus_index(LANE % index), panner)


func _add_bus(bus: StringName, into: StringName) -> void:
	# Not add_bus(): in a browser Godot 4.7 then puts the new bus before the master bus, the two
	# feed each other, and the whole game is silent.
	AudioServer.bus_count += 1
	AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	AudioServer.set_bus_send(AudioServer.bus_count - 1, into)


func _add_lane(bus: StringName) -> AudioStreamPlayer:
	var lane: AudioStreamPlayer = AudioStreamPlayer.new()
	var many: AudioStreamPolyphonic = AudioStreamPolyphonic.new()
	many.polyphony = VOICES
	lane.stream = many
	lane.bus = bus
	# The lane itself is mixed here, also in a browser. What runs in it is not.
	lane.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(lane)
	lane.play()
	return lane


# ---- Who listens to what

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		MenuSounds.listen_to(node as BaseButton)
		return
	var title: StringName = title_of(node)
	if LISTENERS.has(title):
		# Loaded only now, so that the first menu does not wait for all of the game.
		_hang_on(node, (load(LISTENERS[title]) as GDScript).new(node))
	elif title == &"PauseMenu":
		node.connect(&"opened", MenuSounds.on_paused.bind(node))
	elif node.scene_file_path in PLACES:
		_hang_on(node, (load("res://sound/map_sounds.gd") as GDScript).new(node))


## Returns the class name of the script on [param node], or nothing.
static func title_of(node: Node) -> StringName:
	var script: Script = node.get_script()
	return script.get_global_name() if script != null else &""


## The node is still busy entering the tree.
func _hang_on(node: Node, listener: Node) -> void:
	listener.name = "Sounds"
	node.add_child.call_deferred(listener, false, Node.INTERNAL_MODE_BACK)
