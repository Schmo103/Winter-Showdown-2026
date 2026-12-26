class_name Ragdoll
extends Node2D
## The body of a fighter who died: heavy pieces on joints that fall the way the last blow threw
## them. [HitLayer] puts the character's bones where they are.
##
## The joints are not loose. The legs hold the body up for a moment, then the knees give in and
## it goes down over its feet, while the arms reach for the ground. The strength fades as it
## falls, and what stays is the stiffness of the joints. Every turn a joint makes pushes the
## other way on what it hangs on, so the weight goes through the hips and knees into the ground.
##
## Only for show. Nothing in the fight depends on it.


## One stiff piece of the body.
class Limb:
	extends RefCounted
	var bone: StringName
	var body: RigidBody2D
	## Half the length of its bone, up from the joint for the head and torso and down for limbs.
	var half: Vector2
	var parent: Limb
	## How far it can turn from its parent, for a character that faces right.
	var limits: Vector2
	## Most the joint can push, when it is awake and when it is limp.
	var strength: float
	var stiffness: float
	## How hard it is to turn around its joint.
	var inertia: float
	## The turn from its parent that it starts with, and the one it takes while it falls.
	var from: float
	var to: float


## Bone, bone it hangs on, tip, thickness, weight, how far it turns back and forth, and how
## strong its joint is. Weights are percent of the body, strengths are shares of what it takes
## to hold the whole body up on a leg stretched out sideways.
const LIMBS: Array[Array] = [
	[&"spine", &"", Vector2(0, -26), 7.0, 50.0, Vector2(0, 0), 0.0],
	[&"head", &"spine", Vector2(0, -13), 5.5, 8.0, Vector2(-0.5, 0.6), 0.09],
	[&"upper_arm_front", &"spine", Vector2(0, 17), 3.5, 3.0, Vector2(-2.8, 0.9), 0.07],
	[&"upper_arm_back", &"spine", Vector2(0, 17), 3.5, 3.0, Vector2(-2.8, 0.9), 0.07],
	[&"forearm_front", &"upper_arm_front", Vector2(0, 17), 3.2, 2.5, Vector2(-2.3, -0.05), 0.04],
	[&"forearm_back", &"upper_arm_back", Vector2(0, 17), 3.2, 2.5, Vector2(-2.3, -0.05), 0.04],
	[&"thigh_front", &"spine", Vector2(0, 24.5), 4.5, 10.0, Vector2(-1.8, 0.35), 0.42],
	[&"thigh_back", &"spine", Vector2(0, 24.5), 4.5, 10.0, Vector2(-1.8, 0.35), 0.42],
	[&"shin_front", &"thigh_front", Vector2(0, 25), 3.6, 6.0, Vector2(0.03, 2.2), 0.36],
	[&"shin_back", &"thigh_back", Vector2(0, 25), 3.6, 6.0, Vector2(0.03, 2.2), 0.36],
]
## The turns that a body takes as it goes down on its back, and on its knees and face.
const FALL_BACK: Dictionary[StringName, float] = {
	&"head": 0.45,
	&"upper_arm_front": 0.55,
	&"upper_arm_back": 0.8,
	&"forearm_front": -0.7,
	&"forearm_back": -0.45,
	&"thigh_front": -1.0,
	&"thigh_back": -0.6,
	&"shin_front": 1.25,
	&"shin_back": 0.95,
}
const FALL_FORWARD: Dictionary[StringName, float] = {
	&"head": -0.15,
	&"upper_arm_front": -1.35,
	&"upper_arm_back": -1.0,
	&"forearm_front": -0.7,
	&"forearm_back": -1.0,
	&"thigh_front": -0.65,
	&"thigh_back": -0.25,
	&"shin_front": 1.5,
	&"shin_back": 1.3,
}
const GROUND_MASK: int = 1
## Space a fighter takes up, and how far it starts above the feet.
const IN_FRONT: Vector2 = Vector2(90.0, 110.0)
const FEET_ROOM: float = 8.0
## How long the legs hold, how long they then take to give in, and when the strength is gone,
## in seconds.
const HOLD_TIME: float = 0.1
const GIVE_IN_TIME: float = 0.4
const LIMP_TIME: float = 1.15
## Share of its strength with which a limp joint still resists turning.
const STIFFNESS: float = 0.06
## Strength of a joint that is turned as far as it goes, in the unit of [constant LIMBS].
const LIMIT_STRENGTH: float = 1.6
## How fast a joint goes where it is wanted, and back from where it cannot go, per second.
const FOLLOW: float = 9.0
const LIMIT_FOLLOW: float = 16.0
## Share of the wanted change of speed that a joint makes each tick. All at once would shake.
const SMOOTHING: float = 0.45
## Share of the last blow that topples the body over its feet, and that the struck part gets.
const TOPPLES: float = 0.6
const STRUCK: float = 0.55
## In radians per second.
const FASTEST_SPIN: float = 9.0
const FASTEST_TOPPLE: float = 4.0
## Topples at least this fast, so that nobody goes straight down.
const SLOWEST_TOPPLE: float = 0.7
## How far an ankle bends up and down.
const ANKLE: Vector2 = Vector2(-0.45, 0.8)

## Whether they wore much metal, for how they are heard falling.
var is_armored: bool = false

var _limbs: Dictionary[StringName, Limb] = {}
var _facing: float = 1.0
var _size: float = 1.0
## Seconds since the fall began.
var _time: float = 0.0

## Lets the body of [param character] fall, without the bones in [param missing]. It keeps
## going at [param velocity], and [param bone] is hit by [param push] at [param point].
## Returns null for bodies that are not built like a person.
static func create(
	character: DamageableCharacter,
	missing: Array[StringName],
	velocity: Vector2,
	bone: StringName,
	push: Vector2,
	point: Vector2
) -> Ragdoll:
	if character.get_bone(&"spine") == null:
		return null
	var ragdoll: Ragdoll = Ragdoll.new()
	ragdoll._facing = character.get_facing()
	ragdoll._size = absf(character.global_scale.x)
	character.get_parent().get_parent().add_child(ragdoll)
	for settings: Array in LIMBS:
		if not missing.has(settings[0]) and character.get_bone(settings[0]) != null:
			ragdoll._add_limb(settings, character, velocity)
	for limb: Limb in ragdoll._limbs.values():
		pass_through(limb.body, character.global_position, ragdoll._size)
	ragdoll._throw(character.global_position, bone, push, point)
	return ragdoll


## Returns the piece of the body that [param bone] is, or null if it is missing.
func get_limb(bone: StringName) -> RigidBody2D:
	return _limbs[bone].body if _limbs.has(bone) else null


func get_size() -> float:
	return _size


## Lets [param body] fall through fighters, also the one it belongs to, and the one-way platforms
## that a fighter with the feet at [param feet] is in front of. It would be thrown about by the
## first and hang from the others otherwise.
static func pass_through(body: PhysicsBody2D, feet: Vector2, size: float) -> void:
	for fighter: Node in body.get_tree().get_nodes_in_group(FighterBody.GROUP):
		body.add_collision_exception_with(fighter.get_parent())
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = IN_FRONT * size
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, feet - Vector2(0.0, shape.size.y * 0.5 + FEET_ROOM * size))
	query.collision_mask = GROUND_MASK
	var space: PhysicsDirectSpaceState2D = body.get_world_2d().direct_space_state
	for found: Dictionary in space.intersect_shape(query):
		if ClimbFinder.is_one_way(found):
			body.add_collision_exception_with(found["collider"])


## Moves the bones of [param pose] to where the fallen body has them.
func pose_bones(pose: Pose, context: MotionContext) -> void:
	var torso: Limb = _limbs[&"spine"]
	var turns: Dictionary[StringName, float] = {}
	pose.rotations.clear()
	pose.offsets.clear()
	pose.scales.clear()
	pose.body_scale = Vector2.ONE
	for bone: BoneDefinition in context.bones_parent_first:
		var before: float = turns.get(bone.parent_name, 0.0)
		var turn: float = before + bone.rest_rotation
		if bone.name == &"hips":
			turn = _turn_of(torso)
			var place: Vector2 = context.rig_to_world.affine_inverse() * _joint_of(torso)
			# The torso starts a little above the hips.
			place += Vector2(0.0, 2.0).rotated(turn)
			pose.add_offset(bone.name, place - bone.rest_position)
		elif _limbs.has(bone.name):
			turn = _turn_of(_limbs[bone.name])
		elif bone.name.begins_with("foot"):
			turn = before + _bend_ankle(before)
		turns[bone.name] = turn
		pose.add_rotation(bone.name, turn - before - bone.rest_rotation)


## Returns where the middle of [param bone] is, in world space.
func get_place(bone: StringName) -> Vector2:
	return (_limbs[bone] if _limbs.has(bone) else _limbs[&"spine"]).body.global_position


func _physics_process(delta: float) -> void:
	_time += delta
	var awake: float = 1.0 - smoothstep(HOLD_TIME, LIMP_TIME, _time)
	var given_in: float = smoothstep(HOLD_TIME, HOLD_TIME + GIVE_IN_TIME, _time)
	for limb: Limb in _limbs.values():
		if limb.parent != null and not (limb.body.sleeping and limb.parent.body.sleeping):
			_push_joint(limb, awake, given_in, delta)


## Turns [param limb] and what it hangs on against each other, as muscles and stiff joints do.
func _push_joint(limb: Limb, awake: float, given_in: float, delta: float) -> void:
	var turn: float = _bend_of(limb)
	var speed: float = (
		(limb.body.angular_velocity - limb.parent.body.angular_velocity) * _facing
	)
	var over: float = turn - clampf(turn, limb.limits.x, limb.limits.y)
	var wanted: float = (lerpf(limb.from, limb.to, given_in) - turn) * FOLLOW * awake
	var most: float = lerpf(limb.stiffness, limb.strength, awake)
	if over != 0.0:
		wanted = -over * LIMIT_FOLLOW
		most = _strength_of(LIMIT_STRENGTH)
	var push: float = (wanted - speed) * limb.inertia * SMOOTHING
	push = clampf(push, -most * delta, most * delta) * _facing
	limb.body.apply_torque_impulse(push)
	limb.parent.body.apply_torque_impulse(-push)


## Topples the body over its feet with [param push] and knocks the part that was hit.
func _throw(feet: Vector2, bone: StringName, push: Vector2, point: Vector2) -> void:
	var hit: Limb = _limbs.get(bone, _limbs[&"spine"])
	var middle: Vector2 = _limbs[&"spine"].body.global_position
	var height: float = maxf(feet.y - middle.y, 1.0)
	# A blow to the head topples, one to the shins takes the legs away.
	var leverage: float = clampf((feet.y - point.y) / height, 0.0, 1.4)
	var topple: float = push.x * TOPPLES * leverage / height
	var side: float = signf(topple) if absf(push.x) > 1.0 else _facing
	topple = side * clampf(absf(topple), SLOWEST_TOPPLE, FASTEST_TOPPLE)
	var pose: Dictionary[StringName, float] = FALL_FORWARD if side == _facing else FALL_BACK
	for limb: Limb in _limbs.values():
		var arm: Vector2 = limb.body.global_position - feet
		limb.body.linear_velocity += Vector2(-arm.y, arm.x) * topple
		limb.body.linear_velocity.y += minf(push.y, 0.0) * TOPPLES
		limb.body.angular_velocity = topple
		if limb.parent != null:
			limb.from = clampf(_bend_of(limb), limb.limits.x, limb.limits.y)
			limb.to = pose[limb.bone] * randf_range(0.8, 1.2)
	var length: float = maxf(hit.half.length(), 1.0)
	var spin: float = ((point - hit.body.global_position) / length).cross(push) / length
	hit.body.linear_velocity += push * STRUCK
	hit.body.angular_velocity += clampf(spin * STRUCK, -FASTEST_SPIN, FASTEST_SPIN)


func _add_limb(settings: Array, character: DamageableCharacter, velocity: Vector2) -> void:
	var limb: Limb = Limb.new()
	limb.bone = settings[0]
	var tip: Vector2 = settings[2]
	limb.half = tip * 0.5 * _size
	limb.limits = settings[5]
	var bone: Node2D = character.get_bone(limb.bone)
	var body: RigidBody2D = RigidBody2D.new()
	body.collision_layer = 0
	body.collision_mask = GROUND_MASK
	body.mass = settings[4]
	body.angular_damp = 0.8
	body.linear_damp = 0.05
	body.linear_velocity = velocity
	body.can_sleep = true
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.friction = 1.0
	skin.bounce = 0.0
	body.physics_material_override = skin
	var shape: CapsuleShape2D = CapsuleShape2D.new()
	shape.radius = float(settings[3]) * _size
	shape.height = maxf(tip.length() * _size + shape.radius, shape.radius * 2.0)
	var collision: CollisionShape2D = CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)
	var joint: Vector2 = bone.global_position
	var along: Vector2 = joint.direction_to(bone.to_global(tip))
	body.rotation = tip.angle_to(along)
	body.position = joint + limb.half.rotated(body.rotation)
	add_child(body)
	limb.body = body
	limb.parent = _limbs.get(settings[1])
	limb.strength = _strength_of(settings[6])
	limb.stiffness = limb.strength * STIFFNESS
	# As a rod that turns around its end.
	limb.inertia = body.mass * tip.length_squared() * _size * _size / 3.0
	_limbs[limb.bone] = limb
	if limb.parent == null:
		return
	var pin: PinJoint2D = PinJoint2D.new()
	pin.position = joint
	pin.disable_collision = true
	add_child(pin)
	pin.node_a = pin.get_path_to(limb.parent.body)
	pin.node_b = pin.get_path_to(body)


## Returns how far [param limb] is turned in rig space, where characters face right.
func _turn_of(limb: Limb) -> float:
	return limb.body.global_rotation * _facing


## Returns how far [param limb] is turned from what it hangs on, in rig space.
func _bend_of(limb: Limb) -> float:
	var turn: float = wrapf(_turn_of(limb) - _turn_of(limb.parent), -PI, PI)
	# Turned further than half around, the nearer end is still the one it came from.
	var middle: float = (limb.limits.x + limb.limits.y) * 0.5
	return middle + wrapf(turn - middle, -PI, PI)


## Returns the strength of a joint that is [param share] of the strongest there could be.
func _strength_of(share: float) -> float:
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	return share * 100.0 * gravity * 25.0 * _size


## Returns how far a foot bends on a shin that is turned by [param shin]. It stays flat on the
## ground while it can, and points away when the body lies on its face.
func _bend_ankle(shin: float) -> float:
	var flat: float = clampf(-shin, ANKLE.x, ANKLE.y)
	return lerpf(flat, ANKLE.y, smoothstep(0.8, 1.4, wrapf(shin, -PI, PI)))


func _joint_of(limb: Limb) -> Vector2:
	return limb.body.to_global(-limb.half)
