class_name MapSounds
extends Node
## What a map sounds like: its wind, fires, bell, ravens, ice and bones, and the drops of blood on its snow.

const WINDS: Dictionary[String, StringName] = {
	"res://map/bell_gate/bell_gate.tscn": &"wo_bellgate",
	"res://map/wyrms_rest/wyrms_rest.tscn": &"wo_wyrm",
	"res://ui/menu_scene.tscn": &"wo_menu",
}
const FADES_IN: float = 2.5
## A fire is heard up to this many pixels away from the middle of the screen.
const FIRE_REACH: float = 620.0
const FIRE_PICTURE: String = "Brazier"
## Seconds between two calls of a raven, and two breaths of the dragon.
const RAVEN: Vector2 = Vector2(22.0, 55.0)
const DRAGON: Vector2 = Vector2(45.0, 100.0)
## Seconds between two cracks of the ice far away.
const ICE: Vector2 = Vector2(40.0, 95.0)
## The bell strikes at the far end of a swing in a strong gust, at most this often. See wind.gdshaderinc.
const BELL_PAUSE: float = 14.0
const BELL_LEANS: float = -0.86
const DRIP_PAUSE: float = 0.3


## Something that goes on forever. Two players take turns and blend into each other, because a browser leaves a gap
## when it starts a sound over.
class Loop:
	extends RefCounted
	const BLENDS: float = 1.5
	var clip: SoundBank.Clip
	var level: float
	var players: Array[AudioStreamPlayer] = []
	## How far the first of the players is.
	var time: float = 0.0

	func step(delta: float, share: float) -> void:
		time += delta
		var left: float = clip.length - time
		if left <= BLENDS and not players[1].playing:
			players[1].play()
		# As loud together as one alone.
		var blend: float = clampf(1.0 - left / BLENDS, 0.0, 1.0) * PI * 0.5
		players[0].volume_db = _to_decibels(cos(blend) * share)
		players[1].volume_db = _to_decibels(sin(blend) * share)
		if left <= 0.0:
			players[0].stop()
			players.reverse()
			time = BLENDS

	func _to_decibels(share: float) -> float:
		return maxf(level + linear_to_db(maxf(share, 0.0001)), -80.0)


var _map: CanvasItem
var _loops: Array[Loop] = []
var _age: float = 0.0
var _fire: Node2D
var _fire_loop: Loop
var _bell: Node2D
var _skull: Node2D
var _raven_in: float = randf_range(RAVEN.x * 0.4, RAVEN.y)
var _dragon_in: float = randf_range(DRAGON.x * 0.4, DRAGON.y)
var _ice_in: float = randf_range(ICE.x * 0.4, ICE.y)
var _bell_in: float = 4.0
var _leaned: Vector2 = Vector2.ZERO
var _since_drip: float = 0.0


func _init(of: CanvasItem) -> void:
	_map = of


func _ready() -> void:
	if Sounds.main == null:
		set_process(false)
		return
	_add_loop(WINDS[_map.scene_file_path])
	_fire = _map.find_child(FIRE_PICTURE) as Node2D
	if _fire != null:
		_fire_loop = _add_loop(&"wo_fire")
	_bell = _map.find_child("Bell") as Node2D
	_skull = _map.find_child("Skull") as Node2D
	var splatter: Splatter = Splatter.find(_map)
	if splatter != null:
		splatter.landed.connect(_on_blood_landed)


func _add_loop(key: StringName) -> Loop:
	var clip: SoundBank.Clip = Sounds.main.bank.pick(key)
	if clip == null:
		return null
	var loop: Loop = Loop.new()
	loop.clip = clip
	loop.level = SoundLevels.of(clip.name)
	for index: int in 2:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = Sounds.main.bank.get_stream(clip)
		player.bus = Sounds.BUS
		player.volume_db = -80.0
		add_child(player)
		loop.players.append(player)
	loop.time = randf() * (clip.length - Loop.BLENDS * 2.0)
	loop.players[0].play(loop.time)
	_loops.append(loop)
	return loop


func _process(delta: float) -> void:
	_age += delta
	_since_drip += delta
	var in_by: float = clampf(_age / FADES_IN, 0.001, 1.0)
	for loop: Loop in _loops:
		var near: float = 1.0
		if loop == _fire_loop:
			near = clampf(1.0 - _find_way_to(_fire) / FIRE_REACH, 0.0, 1.0)
		loop.step(delta, in_by * near)
	_step_bell(delta)
	if _bell != null:
		_raven_in -= delta
		if _raven_in <= 0.0:
			_raven_in = randf_range(RAVEN.x, RAVEN.y)
			Sounds.main.play(&"wo_raven", _find_middle() + Vector2(randf_range(-500.0, 500.0), 0.0))
	_ice_in -= delta
	if _ice_in <= 0.0:
		_ice_in = randf_range(ICE.x, ICE.y)
		Sounds.main.play(&"wo_ice", _find_middle() + Vector2(randf_range(-500.0, 500.0), 0.0))
	if _skull != null:
		_dragon_in -= delta
		if _dragon_in <= 0.0:
			_dragon_in = randf_range(DRAGON.x, DRAGON.y)
			Sounds.main.play(&"wo_dragon", _skull.global_position)


func _find_middle() -> Vector2:
	var view: Viewport = _map.get_viewport()
	return view.get_canvas_transform().affine_inverse() * (view.get_visible_rect().size * 0.5)


func _find_way_to(node: Node2D) -> float:
	return node.global_position.distance_to(_find_middle())


## The shader swings the bell, so this works out the same swing and listens for where it turns back.
func _step_bell(delta: float) -> void:
	if _bell == null:
		return
	_bell_in -= delta
	var time: float = Sounds.main.age
	var leans: float = _lean(_bell.global_position.x, time)
	var turns_back: bool = _leaned.y < _leaned.x and leans > _leaned.y
	if turns_back and _bell_in <= 0.0 and _leaned.y < BELL_LEANS:
		_bell_in = BELL_PAUSE + randf() * BELL_PAUSE
		Sounds.main.play(&"wo_bell", _bell.global_position)
	_leaned = Vector2(_leaned.y, leans)


func _lean(x: float, time: float) -> float:
	var at: float = time + x * 0.0016
	var gust: float = 0.45 + 0.3 * sin(at * 0.62) + 0.25 * sin(at * 0.37 + 1.3) * sin(at * 1.07)
	return -gust * 0.6 + sin(time * 2.1) * (0.12 + 0.28 * gust)


func _on_blood_landed(place: Vector2) -> void:
	if _since_drip < DRIP_PAUSE:
		return
	_since_drip = 0.0
	Sounds.main.play(&"go_drip", place)
