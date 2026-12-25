class_name QuickAnimator
extends RefCounted
## Moves the bones of one [DamageableCharacter] with the compiled library in [code]native[/code], which does the
## same as the scripts of the layers many times faster.
##
## The library knows the layers that every fighter has. The few that it doesn't know stay scripts and only run when
## they have something to do. The pose is then handed over to them and back.

## Has to be the version of the library, see [code]native/src/quick_motion.cpp[/code].
const VERSION: int = 1
const LIBRARY: StringName = &"QuickMotion"

## What the library knows, with the numbers it has for them. The rest are scripts.
enum Kind {
	NOTHING,
	BREATH,
	GAIT,
	LEAN,
	AIR,
	HOLD,
	ACTION,
	RECOIL,
	FOOTING,
	TURN,
	SHOULDER,
	SQUASH,
	LEG,
	LOOK,
	SPRING_BONES,
	CHAIN_PHYSICS,
	BLINK,
	HELD_ITEM,
	SHIELD,
	SWAY,
	WING,
	HOVER,
	SCRIPT,
}
## How many numbers of a bone and of a foot the library hands over.
const BONE_SIZE: int = 6
const FOOT_SIZE: int = 9

## The layers that the library knows.
static var _known: Dictionary[Script, Kind] = {
	IdleBreathLayer: Kind.BREATH,
	GaitCycleLayer: Kind.GAIT,
	BodyLeanLayer: Kind.LEAN,
	AirPoseLayer: Kind.AIR,
	WeaponHoldLayer: Kind.HOLD,
	ActionLayer: Kind.ACTION,
	RecoilLayer: Kind.RECOIL,
	FootingLayer: Kind.FOOTING,
	TurnLayer: Kind.TURN,
	ShoulderLayer: Kind.SHOULDER,
	SquashStretchLayer: Kind.SQUASH,
	LegIKLayer: Kind.LEG,
	LookAtLayer: Kind.LOOK,
	SpringBonesLayer: Kind.SPRING_BONES,
	ChainPhysicsLayer: Kind.CHAIN_PHYSICS,
	BlinkLayer: Kind.BLINK,
	HeldItemLayer: Kind.HELD_ITEM,
	ShieldLayer: Kind.SHIELD,
	SwayLayer: Kind.SWAY,
	WingLayer: Kind.WING,
	HoverLayer: Kind.HOVER,
}

## Tests may turn it off.
static var is_on: bool = true

var _motion: RefCounted
var _layers: Array[MotionLayer] = []
var _bones: Array[StringName] = []
var _feet: Array[StringName] = []
## Where in [member _layers] the scripts are.
var _scripts: PackedInt32Array = []
var _stance: StanceLayer
var _aim: AimLayer
var _hit: HitLayer
var _recoil: WeaponRecoil
var _footing: FootingLayer
var _ground: SwiftGround
var _character: DamageableCharacter
var _raised_arm: StringName
## What the library was told last.
var _clip: ActionClip
var _weapon: WeaponStyle
var _shield: ShieldStyle
var _looks: int = -1
var _facts: PackedFloat64Array = []


## Returns what moves [param character], or null if the scripts have to.
static func create(character: DamageableCharacter) -> QuickAnimator:
	if not is_on or Engine.is_editor_hint() or not ClassDB.class_exists(LIBRARY):
		return null
	if character.definition == null or character.definition.motion_set == null:
		return null
	if not character._ground is SwiftGround or character._action_layer == null:
		return null
	var motion: RefCounted = ClassDB.instantiate(LIBRARY)
	if motion == null or motion.call(&"version") != VERSION:
		return null
	var animator: QuickAnimator = QuickAnimator.new()
	animator._motion = motion
	animator._set_up(character)
	return animator


func _set_up(character: DamageableCharacter) -> void:
	var context: MotionContext = character._context
	_character = character
	# The same array, because a layer in it may be swapped for another of its kind.
	_layers = character._own_and_shared_layers
	_ground = character._ground as SwiftGround
	_raised_arm = context.rig.find_bone(character._action_layer.near_forearm).parent_name
	_facts.resize(33)
	var kinds: PackedInt32Array = []
	for index: int in _layers.size():
		var kind: Kind = _kind_of(_layers[index], context)
		kinds.append(kind)
		if kind == Kind.SCRIPT:
			_scripts.append(index)
	var nodes: Array[Node2D] = []
	for bone: BoneDefinition in context.bones_parent_first:
		_bones.append(bone.name)
		nodes.append(character._bones[bone.name])
	for layer: MotionLayer in _layers:
		if layer is GaitCycleLayer:
			_feet = (layer as GaitCycleLayer).feet
	_motion.set_up(context.bones_parent_first, nodes, _layers, kinds, context.leg_length)
	_motion.set_up_ground(_ground, character._appendages, _ground._mask)


## Returns what the library knows [param layer] as, and remembers those that are asked things later on.
func _kind_of(layer: MotionLayer, context: MotionContext) -> Kind:
	if layer == null or not layer.enabled:
		return Kind.NOTHING
	if layer is StanceLayer:
		_stance = layer as StanceLayer
		return Kind.NOTHING
	if layer is AimLayer:
		_aim = layer as AimLayer
	elif layer is HitLayer:
		_hit = layer as HitLayer
	elif layer is RecoilLayer:
		_recoil = (layer as RecoilLayer).recoil
	elif layer is FootingLayer:
		_footing = layer as FootingLayer
	elif layer is WeaponChainLayer and not (layer as WeaponChainLayer).fits(context.rig):
		return Kind.NOTHING
	return _known.get(layer.get_script(), Kind.SCRIPT)


## Forgets how everything moved. With [param only_chains], only what hangs and floats is forgotten.
func forget(only_chains: bool) -> void:
	_motion.forget(only_chains)


## Moves the bones on to the next frame, and leaves in [param pose] what is asked for later on.
func move(pose: Pose, context: MotionContext) -> void:
	if _stance != null:
		_stance.apply(pose, context, null)
	_tell_changes(context)
	_motion.begin(
		_read_facts(context), context.rig_to_world, context.action.frame.values, context.ground_probe
	)
	var next: int = 0
	for index: int in _scripts:
		if _applies(_layers[index], context):
			_motion.apply(next, index)
			next = index + 1
			_apply_script(_layers[index], pose, context)
	_motion.apply(next, _layers.size())
	_motion.spin()
	_look_at_ground(context)
	_motion.rest_on_ground()
	next = 0
	for index: int in _scripts:
		if _finishes(_layers[index]):
			_motion.finish(next, index)
			next = index + 1
			_hand_over(pose)
			_layers[index].finish(pose, context, _character._get_layer_state(_layers[index]))
			_take_back(pose)
	_motion.finish(next, _layers.size())
	_motion.move_bones()
	if context.is_turning():
		_hand_over(pose)
	else:
		_read_marks(pose)
		pose.rotations[_raised_arm] = _motion.get_rotation_of(_raised_arm)


func _applies(layer: MotionLayer, context: MotionContext) -> bool:
	if layer is AimLayer:
		return (layer as AimLayer).is_needed(context)
	if layer is GuardLayer:
		return (layer as GuardLayer).is_needed(context)
	return not layer is WeaponChainLayer


func _finishes(layer: MotionLayer) -> bool:
	if layer is HitLayer:
		return (layer as HitLayer).hangs()
	return not layer is AimLayer and not layer is GuardLayer


func _apply_script(layer: MotionLayer, pose: Pose, context: MotionContext) -> void:
	if layer == _hit:
		_hit.swing(context.delta)
		var turns: Dictionary[StringName, Vector2] = _hit.get_turns()
		for bone: StringName in turns:
			_motion.turn(bone, turns[bone].x)
		var shift: Vector2 = _hit.get_shift()
		if shift.length_squared() > 0.001:
			_motion.shift(&"spine", shift)
		return
	_hand_over(pose)
	layer.apply(pose, context, _character._get_layer_state(layer))
	_take_back(pose)
	if layer == _aim:
		_motion.set_room_ahead(_aim.room_ahead)


## Tells the library about a new clip, weapon or shield.
func _tell_changes(context: MotionContext) -> void:
	if context.action.clip != _clip:
		_clip = context.action.clip
		_tell_clip()
	if context.weapon != _weapon:
		_weapon = context.weapon
		_tell_weapon()
	if context.shield != _shield:
		_shield = context.shield
		_tell_shield()


func _tell_clip() -> void:
	var clip: ActionClip = _clip
	if clip == null:
		_motion.set_clip(false, PackedFloat64Array())
	else:
		var facts: PackedFloat64Array = [
			clip.kind,
			clip.legs,
			clip.strikes_with,
			clip.strike_from,
			clip.strike_to,
			clip.next_from,
			clip.lead_out(),
			clip.aim_share(),
			float(clip.handholds),
			float(clip.keeps_hold),
			float(clip.moves_shield),
			float(clip.follows_slope),
			float(clip.stows_weapon),
			float(clip.works_in_air),
			float(clip.leaves_ground()),
			float(clip.aims_leg),
			float(clip.far_arm_in_front),
			float(clip.lets_look()),
		]
		_motion.set_clip(true, facts)
	var drawing: FootingLayer.Drawing = _footing._find_drawing(clip) if _footing != null else null
	if drawing == null:
		_motion.set_drawing(false, PackedFloat32Array(), [], [], [])
		return
	var curve: ActionCurve = drawing.curve
	var steps: Array = [drawing.steps[_footing.near_foot], drawing.steps[_footing.far_foot]]
	_motion.set_drawing(true, curve._times, curve._values, curve._slopes, steps)


func _tell_weapon() -> void:
	var style: WeaponStyle = _weapon
	if style == null:
		_motion.set_weapon(false, false, PackedFloat64Array())
		return
	var facts: PackedFloat64Array = [
		style.stowed_place.x, style.stowed_place.y, style.stowed_angle, style.heft
	]
	if style.idle != null:
		var walk: WeaponHold = style.walk if style.walk != null else style.idle
		var run: WeaponHold = style.run if style.run != null else walk
		var air: WeaponHold = style.air if style.air != null else run
		for hold: WeaponHold in [style.idle, walk, run, air]:
			facts.append_array(
				[
					hold.arm.x,
					hold.arm.y,
					hold.arm_swing,
					hold.weapon_angle,
					hold.weapon_roll,
					hold.weapon_slide,
					hold.far_hand_on_weapon,
					hold.far_grip,
					hold.torso,
					hold.chest_turn,
					hold.stance,
					hold.crouch,
				]
			)
	_motion.set_weapon(true, style.idle != null, facts)


func _tell_shield() -> void:
	var style: ShieldStyle = _shield
	if style == null:
		_motion.set_shield(false, false, PackedFloat64Array())
		return
	var facts: PackedFloat64Array = [style.stowed_place.x, style.stowed_place.y, style.steadiness]
	if style.idle != null:
		for hold: ShieldHold in style.get_holds():
			facts.append_array([hold.arm.x, hold.arm.y, hold.arm_swing, hold.angle, hold.turn])
	_motion.set_shield(true, style.idle != null, facts)


## Tells the library how the ground lies, if that is new.
func _look_at_ground(context: MotionContext) -> void:
	var profile: SwiftGroundProfile = _ground.profile as SwiftGroundProfile
	profile.look(context, _ground._mask)
	if profile.looks == _looks:
		return
	_looks = profile.looks
	var facts: PackedFloat64Array = [
		float(profile._is_found), float(profile._is_level), profile._reach, profile.top
	]
	_motion.set_ground(profile._heights, profile._edges, profile._breaks, facts)


## Returns the numbers that change all the time, in the order the library takes them.
func _read_facts(context: MotionContext) -> PackedFloat64Array:
	var input: MotionInput = context.input
	var action: ActionPlayer = context.action
	var facts: PackedFloat64Array = _facts
	facts[0] = context.delta
	facts[1] = context.facing
	facts[2] = float(context.just_turned)
	facts[3] = context.body_turn
	facts[4] = context.rig_velocity.x
	facts[5] = context.rig_velocity.y
	facts[6] = context.move_amount
	facts[7] = context.run_amount
	facts[8] = context.air_amount
	facts[9] = context._rig_scale
	facts[10] = context.aim
	facts[11] = input.velocity.x
	facts[12] = input.velocity.y
	facts[13] = float(input.on_floor)
	facts[14] = float(input.just_landed)
	facts[15] = input.impact_speed
	facts[16] = float(input.has_look_target)
	facts[17] = input.look_target.x
	facts[18] = input.look_target.y
	facts[19] = float(input.is_gliding)
	facts[20] = action.time
	facts[21] = action.weight
	facts[22] = action.moved.x
	facts[23] = action.moved.y
	facts[24] = action.velocity.x
	facts[25] = action.velocity.y
	facts[26] = float(action.is_leaving())
	facts[27] = float(action.is_airborne())
	facts[28] = float(_recoil == null or _recoil.is_at_rest())
	facts[29] = _recoil.turn if _recoil != null else 0.0
	facts[30] = _recoil.shift.x if _recoil != null else 0.0
	facts[31] = _recoil.shift.y if _recoil != null else 0.0
	facts[32] = _aim.room_ahead if _aim != null else INF
	return facts


## Reads what is not about single bones: how things are held, and the body as a whole.
func _read_marks(pose: Pose) -> void:
	var marks: PackedFloat64Array = _motion.get_marks()
	if marks[0] == 0.0:
		pose.held = null
	else:
		if pose.held == null:
			pose.held = Pose.HeldPose.new()
		var held: Pose.HeldPose = pose.held
		held.angle = marks[1]
		held.roll = marks[2]
		held.tilt = marks[3]
		held.slide = marks[4]
		held.far_hand = marks[5]
		held.far_grip = marks[6]
		held.stowed = marks[7]
		held.firmness = marks[8]
		held.striking_end = Vector2(marks[9], marks[10])
	if marks[11] == 0.0:
		pose.shield = null
	else:
		if pose.shield == null:
			pose.shield = Pose.ShieldPose.new()
		pose.shield.angle = marks[12]
		pose.shield.turn = marks[13]
		pose.shield.stowed = marks[14]
		pose.shield.covers_body = marks[15] != 0.0
	pose.aim_turn = marks[16]
	pose.far_arm_in_front = marks[17] != 0.0
	pose.spin = marks[18]
	pose.spin_center = Vector2(marks[19], marks[20])
	pose.ground_tilt = marks[21]
	pose.body_scale = Vector2(marks[22], marks[23])


## Writes the whole pose to [param pose], for a script.
func _hand_over(pose: Pose) -> void:
	var numbers: PackedFloat64Array = _motion.save(_feet)
	var at: int = 0
	pose.afloat.clear()
	for bone: StringName in _bones:
		pose.rotations[bone] = numbers[at]
		pose.offsets[bone] = Vector2(numbers[at + 1], numbers[at + 2])
		pose.scales[bone] = Vector2(numbers[at + 3], numbers[at + 4])
		if numbers[at + 5] != 0.0:
			pose.afloat.append(bone)
		at += BONE_SIZE
	pose.foot_targets.clear()
	for foot: StringName in _feet:
		if numbers[at] != 0.0:
			pose.set_foot_target(
				foot, Vector2(numbers[at + 1], numbers[at + 2]), numbers[at + 3], numbers[at + 4]
			)
			pose.standing_feet[foot] = Vector2(numbers[at + 5], numbers[at + 6])
			pose.rest_feet[foot] = Vector2(numbers[at + 7], numbers[at + 8])
		at += FOOT_SIZE
	_read_marks(pose)


## Gives the library what a script made of the pose. Scripts don't change the spin.
func _take_back(pose: Pose) -> void:
	var numbers: PackedFloat64Array = []
	for bone: StringName in _bones:
		var offset: Vector2 = pose.get_offset(bone)
		var scale: Vector2 = pose.get_scale(bone)
		numbers.append_array([pose.get_rotation(bone), offset.x, offset.y, scale.x, scale.y])
	for foot: StringName in _feet:
		var target: Pose.FootTarget = pose.foot_targets.get(foot)
		if target == null:
			numbers.append_array([0.0, 0.0, 0.0, 0.0, 0.0])
		else:
			numbers.append_array(
				[1.0, target.ground_point.x, target.ground_point.y, target.lift, target.pitch]
			)
	var held: Pose.HeldPose = pose.held if pose.held != null else Pose.HeldPose.new()
	numbers.append_array(
		[
			float(pose.held != null),
			held.angle,
			held.roll,
			held.tilt,
			held.slide,
			held.far_hand,
			held.far_grip,
			held.stowed,
			held.firmness,
			held.striking_end.x,
			held.striking_end.y,
			pose.shield.angle if pose.shield != null else 0.0,
			pose.shield.turn if pose.shield != null else 0.0,
			pose.aim_turn,
			float(pose.far_arm_in_front),
			pose.body_scale.x,
			pose.body_scale.y,
		]
	)
	_motion.load(numbers, _feet)
