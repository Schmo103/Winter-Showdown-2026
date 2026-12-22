class_name Ragdoll
extends Node2D
## The limp body of a fighter who died: rigid bodies on joints that fall the way the last blow
## threw them. [HitLayer] puts the character's bones where they are.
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


## Bone, bone it hangs on, tip, thickness, weight, and how far it turns back and forth.
const LIMBS: Array[Array] = [
	[&"spine", &"", Vector2(0, -26), 7.0, 6.0, Vector2(0, 0)],
	[&"head", &"spine", Vector2(0, -13), 5.5, 1.6, Vector2(-0.7, 0.7)],
	[&"upper_arm_front", &"spine", Vector2(0, 17), 3.5, 1.0, Vector2(-2.9, 1.2)],
	[&"upper_arm_back", &"spine", Vector2(0, 17), 3.5, 1.0, Vector2(-2.9, 1.2)],
	[&"forearm_front", &"upper_arm_front", Vector2(0, 17), 3.2, 0.9, Vector2(-2.3, 0.0)],
	[&"forearm_back", &"upper_arm_back", Vector2(0, 17), 3.2, 0.9, Vector2(-2.3, 0.0)],
	[&"thigh_front", &"spine", Vector2(0, 24.5), 4.5, 2.2, Vector2(-1.9, 0.5)],
	[&"thigh_back", &"spine", Vector2(0, 24.5), 4.5, 2.2, Vector2(-1.9, 0.5)],
	[&"shin_front", &"thigh_front", Vector2(0, 25), 3.6, 1.6, Vector2(0.0, 2.3)],
	[&"shin_back", &"thigh_back", Vector2(0, 25), 3.6, 1.6, Vector2(0.0, 2.3)],
]
const GROUND_MASK: int = 1
## Space a fighter takes up, and how far it starts above the feet.
const IN_FRONT: Vector2 = Vector2(90.0, 110.0)
const FEET_ROOM: float = 8.0
## How hard a joint pushes back when it is turned too far.
const LIMIT_PULL: float = 9.0
## Share of the last blow that the parts it did not hit get.
const CARRIED_ALONG: float = 0.45
## In radians per second.
const FASTEST_SPIN: float = 9.0
const TOE_DROOP: float = 0.5

var _limbs: Dictionary[StringName, Limb] = {}
var _facing: float = 1.0
var _size: float = 1.0


## Makes the body of [param character] limp, without the bones in [param missing]. It keeps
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
		pass_platforms(limb.body, character.global_position, ragdoll._size)
	var hit: Limb = ragdoll._limbs.get(bone, ragdoll._limbs.get(&"spine"))
	# Speeds instead of forces, so that light limbs don't fly off and nothing starts to whirl.
	for limb: Limb in ragdoll._limbs.values():
		limb.body.linear_velocity += push * (1.0 if limb == hit else CARRIED_ALONG)
	var lever: Vector2 = (point - hit.body.global_position) / maxf(hit.half.length(), 1.0)
	hit.body.angular_velocity = clampf(
		lever.cross(push) / maxf(hit.half.length(), 1.0), -FASTEST_SPIN, FASTEST_SPIN
	)
	return ragdoll


## Lets [param body] fall through the one-way platforms that a fighter with the feet at
## [param feet] is in front of. It would hang from them otherwise.
static func pass_platforms(body: PhysicsBody2D, feet: Vector2, size: float) -> void:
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


## Moves the bones of [param pose] to where the limp body has them.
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
			turn = before + TOE_DROOP
		turns[bone.name] = turn
		pose.add_rotation(bone.name, turn - before - bone.rest_rotation)


## Returns where the middle of [param bone] is, in world space.
func get_place(bone: StringName) -> Vector2:
	return (_limbs[bone] if _limbs.has(bone) else _limbs[&"spine"]).body.global_position


func _physics_process(delta: float) -> void:
	for limb: Limb in _limbs.values():
		if limb.parent == null:
			continue
		var turn: float = wrapf(_turn_of(limb) - _turn_of(limb.parent), -PI, PI)
		# Turned all the way around, the nearer end is the one it came from.
		var over: float = turn - clampf(turn, limb.limits.x, limb.limits.y)
		if over == 0.0:
			continue
		var wanted: float = limb.parent.body.angular_velocity - over * _facing * LIMIT_PULL
		limb.body.angular_velocity = lerpf(limb.body.angular_velocity, wanted, minf(delta * 30.0, 1.0))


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
	body.angular_damp = 2.5
	body.linear_damp = 0.15
	body.linear_velocity = velocity
	body.can_sleep = true
	var skin: PhysicsMaterial = PhysicsMaterial.new()
	skin.friction = 0.9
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


func _joint_of(limb: Limb) -> Vector2:
	return limb.body.to_global(-limb.half)
