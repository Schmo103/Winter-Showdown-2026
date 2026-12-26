class_name LandingSounds
extends Node
## What falls to the ground on its own: the body of someone who died, a [Ragdoll], or a [LoosePiece] that was
## knocked off. Physics says in which tick they touch the ground.

## Slower than this, in pixels per second, nothing is heard. From the second one on it is as loud as it gets.
const SPEEDS: Vector2 = Vector2(90.0, 420.0)
const QUIETEST: float = -10.0
## Seconds until the same thing is heard again.
const PAUSE: float = 0.25
## The parts of a body that are heard. The knees go down first, but quietly. It lies once one of the heavy ones
## touches the ground, the back is hardly higher than that, in character pixels, and its fall is stopped: only this
## share of its speed is left.
const HEAVY: Array[StringName] = [
	&"spine", &"head", &"thigh_front", &"thigh_back", &"upper_arm_front", &"upper_arm_back",
	&"forearm_front", &"forearm_back",
]
const LIES_BELOW: float = 17.0
const STOOD_ABOVE: float = 30.0
const STOPPED: float = 0.6
const FALLS: Vector2 = Vector2(50.0, 240.0)
const KNEES: Array[StringName] = [&"shin_front", &"shin_back"]
## Edges of a piece move this much faster than it does for each radian per second.
const SWINGS: float = 10.0


class Thing:
	extends RefCounted
	var body: RigidBody2D
	## How fast it was before this tick. When it has touched something it is too late to ask.
	var speed: float = 0.0
	var waits: float = 0.0


var _falls: Node
var _things: Array[Thing] = []
var _is_armored: bool = false
var _back: RigidBody2D
var _size: float = 1.0
var _heavy: Array[RigidBody2D] = []
var _lies: bool = false
var _fell_at: float = 0.0


func _init(of: Node) -> void:
	_falls = of


func _ready() -> void:
	# Before anything else, with the speeds that the last tick left.
	process_physics_priority = -100
	if _falls is LoosePiece:
		_watch(_falls as LoosePiece, _on_piece_landed.bind(_falls))
		return
	var ragdoll: Ragdoll = _falls as Ragdoll
	_is_armored = ragdoll.is_armored
	_size = ragdoll.get_size()
	_back = ragdoll.get_limb(&"spine")
	for bone: StringName in HEAVY:
		if ragdoll.get_limb(bone) != null:
			_heavy.append(ragdoll.get_limb(bone))
			_heavy[-1].contact_monitor = true
			_heavy[-1].max_contacts_reported = 2
	for bone: StringName in KNEES:
		_watch(ragdoll.get_limb(bone), _on_knee_landed)


func _watch(body: RigidBody2D, tell: Callable) -> void:
	if body == null:
		return
	var thing: Thing = Thing.new()
	thing.body = body
	thing.speed = body.linear_velocity.length()
	_things.append(thing)
	body.contact_monitor = true
	body.max_contacts_reported = 2
	body.body_entered.connect(
		func(ground: Node) -> void:
			if Sounds.main == null or thing.waits > 0.0 or thing.speed < SPEEDS.x:
				return
			thing.waits = PAUSE
			var share: float = clampf(inverse_lerp(SPEEDS.x, SPEEDS.y, thing.speed), 0.0, 1.0)
			tell.call(body.global_position, Ground.is_hard_body(ground), lerpf(QUIETEST, 0.0, share))
	)


func _physics_process(delta: float) -> void:
	_step_body()
	for thing: Thing in _things:
		if is_instance_valid(thing.body):
			thing.waits -= delta
			thing.speed = thing.body.linear_velocity.length() + absf(thing.body.angular_velocity) * SWINGS


func _step_body() -> void:
	if _back == null or Sounds.main == null:
		return
	var speed: float = _back.linear_velocity.y
	_fell_at = maxf(_fell_at, speed)
	for limb: RigidBody2D in _heavy:
		if limb.get_contact_count() == 0:
			continue
		var height: float = (limb.global_position.y - _back.global_position.y) / _size
		if height > STOOD_ABOVE:
			_lies = false
		elif height < LIES_BELOW and not _lies and speed < _fell_at * STOPPED:
			_lies = true
			var share: float = clampf(inverse_lerp(FALLS.x, FALLS.y, _fell_at), 0.0, 1.0)
			_on_body_landed(
				_back.global_position, Ground.is_hard_body(limb.get_colliding_bodies().front()),
				lerpf(QUIETEST, 0.0, share)
			)
			_fell_at = 0.0


func _on_piece_landed(place: Vector2, is_hard: bool, louder: float, piece: LoosePiece) -> void:
	if is_hard:
		Sounds.main.play(&"mv_stone", place, louder)
	else:
		# Only the first choice is dry.
		var is_wet: bool = Gore.has_blood() and piece.is_limb()
		Sounds.main.play(&"go_limbland", place, louder, "" if is_wet else "a")
	if piece.is_metal():
		Sounds.main.play(&"mv_armor", place, louder + 6.0)


func _on_body_landed(place: Vector2, is_hard: bool, louder: float) -> void:
	var key: StringName = &"go_fallarmor" if _is_armored else &"go_fall"
	Sounds.main.play(&"go_fallstone" if is_hard else key, place, louder * 0.7)


func _on_knee_landed(place: Vector2, _is_hard: bool, louder: float) -> void:
	Sounds.main.play(&"mv_snow", place, louder)
