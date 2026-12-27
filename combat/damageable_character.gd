@tool
class_name DamageableCharacter
extends FighterCharacter
## A fighter's drawing that shows what was done to it: wounds, scratched and broken armor, and
## limbs that are gone.
##
## It works on a copy of the [CharacterDefinition], so saved characters never change. What
## counts as armor is read from the drawing: every part in one of the colors in
## [member CombatRules.materials]. The part lowest down on each bone is the body itself and
## stays, however it is colored. Everything over it comes off when the armor breaks, but never the
## last thing that covers the chest.
##
## The addon has no way to change a single part of a built character, so this reaches into
## [member _layers] and the renderers. Look here first if an update of the addon breaks it.

## Most marks kept on one part. The oldest go first.
const MOST_DETAILS: int = 22
## How far from the drawn edge of a plate still counts as on it, in character pixels.
const PLATE_EDGE: float = 1.0
## Parts under each other that one mark is drawn on.
const MARKED_PARTS: int = 3
## How much stronger armor of several layers is than its strongest one.
const LAYERED: float = 1.2
## How much of a suit of armor each zone is, by its id.
const ZONE_WEIGHTS: PackedFloat32Array = [0.15, 0.35, 0.05, 0.05, 0.05, 0.05, 0.08, 0.08, 0.07, 0.07]
## Things worn at the waist are no armor.
const NO_ARMOR_GROUPS: Array[StringName] = [&"waist", &"weapon", &"shield", &"back"]
const STUMP_NEAR_DEPTH: int = 9
const FLASH_TIME: float = 0.12
## The color of a limb that is lost but still hangs on the body.
const USELESS: Color = Color(0.5, 0.5, 0.58)
## What the names of the bones of the chain of a flail and of its weight begin with.
const CHAIN: String = "weapon_"
## How fast a fighter makes room for a blow, in pixels per second.
const STEP_BACK_SPEED: float = 130.0
## Seconds that the body moves on when its pose is only shown again.
const SHORT_STEP: float = 0.0001
## How much heavier capes and skirts are than drawn, and how much less they feel the body move.
const CLOTH_WEIGHT: float = 1.5
const CLOTH_CALM: float = 0.6
const CLOTH_DRAG: float = 0.28
const CLOTH_STIFFNESS: float = 0.24
## It bends no further than this from row to row, so it does not roll up.
## How far cloth and sleeves can get in one step, in character pixels. Their room is known a step late.
const LAGS_BEHIND: float = 6.0
const CLOTH_BEND: float = deg_to_rad(28.0)
## The streak of a swing and of a stab starts at this share of the wind-up. It ends this long
## after the strike.
const STREAK_FROM: Vector2 = Vector2(0.97, 0.9)
const STREAK_AFTER: float = 0.01
## How far in front of the body a guard stops a weapon, in character pixels.
const GUARD_GAP: float = 12.0
const BARE_GUARD_GAP: float = 5.0
## Nobody gets this far in one tick on their own feet, in pixels.
const LEAPS: float = 45.0

## Turn this off to compare.
static var is_smooth: bool = true

@export var rules: CombatRules

## How much damage the armor of each zone takes, 0 where there is none.
var armor_strengths: PackedFloat32Array = []
## How heavy the armor of each zone is. A whole suit of steel weighs 1.
var armor_weights: PackedFloat32Array = []
## How big the body is, 1 for an average one, see [BodySize].
var body_size: float = 1.0
## Bends the body when it is hit.
var hit_layer: HitLayer
## Lets the weapon bounce back from what it hits.
var recoil: WeaponRecoil = WeaponRecoil.new()
## Seconds until a fighter whose blow missed can do something again.
var open_for: float = 0.0
## Seconds until they can block again after such a blow.
var unguarded_for: float = 0.0
## Whether a [FinisherPlay] decides what the fighter does.
var is_led: bool = false

## Aims blows.
var aim_layer: AimLayer = AimLayer.new()
## Holds blocks low, in the middle or high.
var stance_layer: StanceLayer = StanceLayer.new()
## Where a block meets a blow.
var meeting: GuardMeeting = GuardMeeting.new()
## What of the weapon hits.
var weapon_shape: WeaponShape = WeaponShape.new()
## Half the size of the weight of a flail, in character pixels. 0 for other weapons.
var _weight_radius: float = 0.0
var _saved: CharacterDefinition
## What is lit up now, and for how long.
var _lit: Array[Node2D] = []
var _lit_left: float = 0.0
var _own: CharacterDefinition
var _renderers: Dictionary[BodyPart, Node2D] = {}
## The parts of each zone, front to back.
var _zone_parts: Array[Array] = []
## What comes off when the armor of a zone breaks, and the armor that is sewn on.
var _plates: Array[Array] = []
var _mail: Array[Array] = []
## Parts that are hidden until they are needed: bare limbs under armor, and stumps.
var _under: Dictionary[int, BodyPart] = {}
var _stumps: Dictionary[int, BodyPart] = {}
var _gone: Dictionary[BodyPart, bool] = {}
## The parts of each limb that came off, without what it held.
var _cut_off: Dictionary[int, Array] = {}
## Number of details each part had to begin with.
var _painted: Dictionary[BodyPart, int] = {}
## Where the shield is drawn, in the space of its bone.
var _shield_box: Rect2
var _rest: Dictionary[StringName, Transform2D] = {}
## The bone and the middle line of each zone, while the bones are built. They are asked for a
## hundred times a tick.
var _zone_nodes: Array[Node2D] = []
var _zone_lines: Array[PackedVector2Array] = []
## Whether the zones were read while the bones were there. Without them no armor is found on limbs.
var _is_measured: bool = false
## True while the drawing, cloth, sleeves and trousers still have to follow the bones, and how much
## time went by since they last did. [ClothCrew] lets them catch up once before every picture.
var _parts_are_late: bool = false
var _parts_time: float = 0.0
## True if they were not moved for a while, because nobody saw them.
var _parts_are_stale: bool = false
## Whether there is a [ClothCrew] that moves them.
var _has_crew: bool = false
var _is_animating: bool = false
## The bones, parents first, and the place of the parent of each in here, or -1.
var _carriers: Array[Node2D] = []
var _carrier_parents: PackedInt32Array = []
## How they moved, for the parts that bend with several of them.
var _moves: SwiftBendRenderer.Moves
## What is drawn on the bones, on which one, and where on it.
var _carried: Array[Node2D] = []
var _carried_by: PackedInt32Array = []
var _carried_at: Array[Transform2D] = []
var _carried_rooms: Array[Rect2] = []
## What is drawn but hangs on no bone.
var _loose_layers: Array[Node2D] = []
## Those of the parts that hang.
var _cloth_renderers: Array[SwiftClothRenderer] = []
## Parts whose look has changed, or that have not been painted yet though nobody sees them.
var _to_paint: Array[FilledPart] = []
## Those of them that were just built.
var _is_new: Dictionary[FilledPart, bool] = {}
## Asks the physics where the ground is. Made once, as it is asked dozens of times a tick.
var _ground_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _streak: SwingStreak
## Moves the bones in place of the scripts. Null without the compiled library.
var _animator: QuickAnimator
var _wants_animator: bool = false
var _smoother: PoseSmoother
var _was_at: Vector2
## What is held but not shown, see [method hide_weapon].
var _hidden: Array[BodyPart] = []


func _init() -> void:
	super()
	# A scene that gives an inherited character this script keeps the connections of the script
	# it had before.
	for connection: Dictionary in get_incoming_connections():
		(connection["signal"] as Signal).disconnect(connection["callable"])


func _enter_tree() -> void:
	_has_crew = not Engine.is_editor_hint()
	if _has_crew:
		ClothCrew.join(self)


func _exit_tree() -> void:
	if _has_crew:
		ClothCrew.leave(self)
	_has_crew = false


## Returns whether what is drawn still has to follow the bones.
func has_late_parts() -> bool:
	return _parts_are_late


## Moves everything that is drawn to where the bones are now.
func update_parts() -> void:
	_parts_are_late = false
	var tick: float = _context.delta
	_context.delta = maxf(_parts_time, SHORT_STEP)
	_parts_time = 0.0
	super._stack_arms()
	_follow_bones()
	for part: PosedPartRenderer in _posed_parts:
		if _parts_are_stale:
			part.settle(_bones, _context)
		part.update_pose(_bones, _context)
	_parts_are_stale = false
	_moves.are_known = false
	_context.delta = tick


## Does what [method PartLayers.follow_bones] does while nobody turns around.
func _follow_bones() -> void:
	if _carriers.size() != _context.bones_parent_first.size():
		_find_carriers()
	if not _layers._surfaces.is_empty() and _layers._inherited_modulate() != _layers._shown_modulate:
		# It passes the new color on.
		_layers.follow_bones(_bones.values())
	var places: Array[Transform2D] = _moves.places
	places.clear()
	for index: int in _carriers.size():
		var parent: int = _carrier_parents[index]
		var place: Transform2D = _carriers[index].transform
		places.append(places[parent] * place if parent >= 0 else place)
	var least: Vector2 = Vector2.INF
	var most: Vector2 = -Vector2.INF
	for index: int in _carried.size():
		var spot: Transform2D = places[_carried_by[index]] * _carried_at[index]
		_carried[index].transform = spot
		var room: Rect2 = spot * _carried_rooms[index]
		least = least.min(room.position)
		most = most.max(room.end)
	for layer: Node2D in _loose_layers:
		var room: Rect2 = BlendingCover.room_of(layer)
		if room.has_area():
			least = least.min(room.position)
			most = most.max(room.end)
	BlendingCover.put_over(_layers, Rect2(least, most - least).grow(LAGS_BEHIND))
	_moves.update()


## Writes down which bone carries what, for [method _follow_bones].
func _find_carriers() -> void:
	_carriers.clear()
	_carrier_parents.clear()
	_carried.clear()
	_carried_by.clear()
	_carried_at.clear()
	_carried_rooms.clear()
	_loose_layers.clear()
	_moves = SwiftBendRenderer.Moves.new(_context.bones_parent_first, _rest)
	for part: PosedPartRenderer in _posed_parts:
		if part is SwiftBendRenderer:
			(part as SwiftBendRenderer).moves = _moves
	for bone: BoneDefinition in _context.bones_parent_first:
		var node: Node2D = _bones[bone.name]
		_carrier_parents.append(_carriers.find(node.get_parent()))
		_carriers.append(node)
	for layer: PartLayers.Layer in _layers._layers:
		if layer.bone == null:
			_loose_layers.append(layer.item)
			continue
		_carried.append(layer.item)
		_carried_by.append(_carriers.find(layer.bone))
		_carried_at.append(layer.on_bone)
		_carried_rooms.append(BlendingCover.room_of(layer.item))


func get_cloth_renderers() -> Array[SwiftClothRenderer]:
	return _cloth_renderers


## A fighter whose weapon just bounced off something, or whose blow missed, is open for a moment.
func can_act() -> bool:
	return open_for <= 0.0 and _has_control()


## Returns whether a block can come up now. It can before the fighter can strike again.
func can_guard() -> bool:
	return unguarded_for <= 0.0 and _has_control()


func _has_control() -> bool:
	return not is_led and not recoil.is_stopped() and super.can_act()


## Plays [param clip] from the pose of the one before it, also in this tick and while it is held still. Without
## that, the first pose of it would flash up.
func play_action(clip: ActionClip, direction: float = 0.0) -> void:
	super(clip, direction)
	if clip == null or clip.keys.is_empty():
		return
	var action: ActionPlayer = _context.action
	if not action._leftover.is_empty():
		# The weapon goes there the short way, whatever turns it has made.
		var turned: float = action._leftover[ActionFrame.WEAPON_ANGLE]
		action._leftover[ActionFrame.WEAPON_ANGLE] = wrapf(turned, -180.0, 180.0)
	action.advance(0.0, Vector2.ZERO, _context.leg_length)


## A kick in a combo is drawn at the speed it has there.
func _at_own_rate(clip: ActionClip) -> ActionClip:
	return clip if rules != null and rules.attacks.follows(clip) else super(clip)


## A blow steps in only as far as it needs to, and back from someone who is too near for it.
func plan_action_velocity(delta: float) -> Vector2:
	var velocity: Vector2 = super(delta)
	var clip: ActionClip = get_action()
	if clip == null or not clip.strikes() or aim_layer.room_ahead == INF:
		return velocity
	var ahead: float = velocity.x * get_facing()
	var most: float = maxf(aim_layer.room_ahead / delta, -STEP_BACK_SPEED)
	if get_action_time() > clip.strike_to:
		most = maxf(most, 0.0)
	velocity.x = minf(ahead, most) * get_facing()
	return velocity


## Heals everything and puts every part back.
func restore() -> void:
	var is_same: bool = definition != null and definition == _own and not _rebuild_queued
	if is_same and _is_measured and _rig_root != null and _action_layer != null:
		_mend()
	else:
		_rebuild()


## Does what building the character again would do, with the nodes that are there. That is much
## quicker, so a new round starts without a hitch.
func _mend() -> void:
	_context.action.stop()
	_layer_states.clear()
	if _animator != null:
		_animator.forget(false)
	if _smoother != null:
		_smoother.forget()
	hit_layer.reset()
	recoil.reset()
	open_for = 0.0
	unguarded_for = 0.0
	meeting.reset()
	_streak.clear()
	for index: int in _own_and_shared_layers.size():
		var layer: ChainLayer = _own_and_shared_layers[index] as ChainLayer
		if layer != null:
			_own_and_shared_layers[index] = _create_chain(layer)
	_put_out()
	_gone.clear()
	_cut_off.clear()
	for part: BodyPart in _renderers:
		_tint(_renderers[part], Color.WHITE)
		_show(part, part.visible)
		if _painted.has(part) and (part as FilledPart).details.size() > _painted[part]:
			(part as FilledPart).details.resize(_painted[part])
			if is_visible_in_tree():
				_repaint(part as FilledPart)
			else:
				_repaint_soon(part as FilledPart)
	_measure_shield()
	_own.disabled_actions = _saved.disabled_actions.duplicate()
	for part: PosedPartRenderer in _posed_parts:
		if part is ClothPartRenderer:
			# It was carried here, it did not fly.
			(part as ClothPartRenderer)._last_root_position = Vector2.INF
			(part as ClothPartRenderer)._tangled = 0.0
	show_rest_pose()
	_parts_are_late = false
	_parts_time = 0.0
	_parts_are_stale = false
	rebuilt.emit()


## Returns whether [param point], in world space, is on the armor of [param zone] and not in a gap.
func is_on_armor(zone: int, point: Vector2) -> bool:
	var place: Vector2 = _to_bone(zone, point)
	for part: BodyPart in _plates[zone] + _mail[zone]:
		if _gone.has(part):
			continue
		if _covers(part, zone, place):
			return true
		for step: int in 4:
			if _covers(part, zone, place + Vector2.from_angle(TAU * step / 4.0) * PLATE_EDGE):
				return true
	return false


## Returns whether plates still protect [param zone]. Otherwise it is mail at the most.
func has_plates(zone: int) -> bool:
	return _plates[zone].any(func(part: BodyPart) -> bool: return not _gone.has(part))


## Draws what [param kind], a method of [DamageMarks], leaves on [param zone] at
## [param point], going [param way]. With [param on_plate] only on its armor.
func mark(
	zone: int, kind: StringName, point: Vector2, way: Vector2, size: float, on_plate: bool = false
) -> void:
	var parts: Array = _zone_parts[zone]
	if on_plate:
		parts = parts.filter(func(part: BodyPart) -> bool: return _is_armor(part, zone))
	_mark_parts(parts, zone, _marks_at(get_zone_bone(zone), point, way, size), kind)


## Smears blood along the weapon at [param point].
func mark_weapon(point: Vector2) -> void:
	if _action_layer == null or get_bone(_action_layer.item_bone) == null:
		return
	var bone: StringName = _action_layer.item_bone
	var parts: Array = _own.parts.filter(
		func(part: BodyPart) -> bool: return part.bone_name == bone and part is ShapePart
	)
	var blade: Vector2 = definition.rig.find_bone(bone).tip
	var along: Vector2 = get_bone(bone).global_transform.basis_xform(blade)
	_paint(parts, bone, _marks_at(bone, point, along, 7.0), &"smear")


## Marks the shield at [param point].
func mark_shield(kind: StringName, point: Vector2, way: Vector2, size: float) -> void:
	if _shield_layer == null or get_bone(_shield_layer.shield_bone) == null:
		return
	var bone: StringName = _shield_layer.shield_bone
	var parts: Array = _own.parts.filter(
		func(part: BodyPart) -> bool: return part.bone_name == bone and part is ShapePart
	)
	parts.reverse()
	_paint(parts, bone, _marks_at(bone, point, way, size), kind)


## Takes the plates off [param zone] and returns them.
func take_plates(zone: int) -> Array[BodyPart]:
	var taken: Array[BodyPart] = _take(_plates[zone])
	if not taken.is_empty() and _under.has(zone):
		_show(_under[zone], true)
	return taken


## Takes the whole limb from [param zone] on off, and returns its parts. What the hand
## holds goes with it.
func take_limb(zone: int) -> Array[BodyPart]:
	var bones: Array[StringName] = get_bones_from(get_zone_bone(zone))
	var shown: Array = _own.parts.filter(
		func(part: BodyPart) -> bool: return bones.has(part.bone_name) and _is_shown(part)
	)
	var held: Array[StringName] = _get_held_bones()
	_cut_off[zone] = shown.filter(
		func(part: BodyPart) -> bool: return not held.has(part.bone_name)
	)
	var taken: Array[BodyPart] = _take(shown)
	if _shield_layer != null and bones.has(_shield_layer.shield_bone):
		_shield_box = Rect2()
	for other: int in _stumps:
		# A stump further down goes with the limb it is on.
		if bones.has(_stumps[other].bone_name):
			_show(_stumps[other], false)
	if _stumps.has(zone):
		_show(_stumps[zone], true)
	var zone_info: BodyZone = BodyZone.all()[zone]
	taken.append(_create_stump(zone_info.bone, zone_info.start, zone_info, 1.0, 40))
	return taken


## Lets the whole limb from [param zone] on hang down, for players who don't want to see it come off.
func let_limb_hang(zone: int) -> void:
	for gone: int in BodyZone.all()[zone].with_rest():
		var bone: StringName = get_zone_bone(gone)
		if get_bone(bone) != null and not BodyZone.is_leg(gone) and gone != BodyZone.Id.HEAD:
			hit_layer.let_hang(bone)
			_dim(bone)


## Puts limbs that came off back on, but they only hang there.
func reattach_limbs() -> void:
	for zone: int in _cut_off:
		if _stumps.has(zone):
			_show(_stumps[zone], false)
		for part: BodyPart in _cut_off[zone]:
			_gone.erase(part)
			_show(part, true)
		let_limb_hang(zone)
	_cut_off.clear()


## Returns whether [param zone] is not on the body any more.
func is_cut_off(zone: int) -> bool:
	return _cut_off.keys().any(
		func(gone: int) -> bool: return BodyZone.all()[gone].with_rest().has(zone)
	)


## Wipes off all blood and wounds. Scratches and dents in armor stay.
func wipe_blood() -> void:
	for part: BodyPart in _renderers:
		if not part is FilledPart or part in _stumps.values():
			continue
		var details: Array[PartDetail] = (part as FilledPart).details
		var is_changed: bool = false
		for index: int in range(details.size() - 1, _painted.get(part, 0) - 1, -1):
			if details[index].color_slot in DamageMarks.BLOODY:
				details.remove_at(index)
				is_changed = true
		if is_changed:
			_repaint_soon(part as FilledPart)


func _dim(bone: StringName) -> void:
	var held: Array[StringName] = _get_held_bones()
	var bones: Array[StringName] = get_bones_from(bone)
	for part: BodyPart in _renderers:
		if bones.has(part.bone_name) and not held.has(part.bone_name):
			_tint(_renderers[part], USELESS)


## Returns the bones of what is in the hands.
func _get_held_bones() -> Array[StringName]:
	var bones: Array[StringName] = _item_bones.duplicate()
	if _shield_layer != null:
		bones.append(_shield_layer.shield_bone)
	return bones


## Takes the weapon out of the hand and returns its parts.
func take_weapon() -> Array[BodyPart]:
	return _take_on(_item_bones)


func take_shield() -> Array[BodyPart]:
	var bones: Array[StringName] = []
	if _shield_layer != null:
		bones.append(_shield_layer.shield_bone)
	var pieces: Array[BodyPart] = _take_on(bones)
	_shield_box = Rect2()
	return pieces


## Takes away what floats around the body and returns the parts of each thing.
func take_floating() -> Array[Array]:
	var things: Array[Array] = []
	for layer: MotionLayer in definition.get_layers():
		if layer is HoverLayer:
			for bone: StringName in (layer as HoverLayer).bones:
				if get_bone(bone) != null:
					things.append(_take_on(get_bones_from(bone)))
	return things


## Returns the weapon from grip to tip in world space. Empty if there is none in the hand.
func get_weapon_line() -> PackedVector2Array:
	if definition == null or AttackBook.is_bare(definition) or _action_layer == null:
		return []
	var bone: Node2D = get_bone(_action_layer.item_bone)
	if bone == null:
		return []
	var tip: Vector2 = definition.rig.find_bone(_action_layer.item_bone).tip
	return PackedVector2Array([bone.global_position, bone.to_global(tip)])


## Returns what of the weapon hits, in world space: the line from the grip to the tip, and the outer
## edge of its head if it has one. The weight of a flail hits with all of its chain.
func get_blade_lines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = get_striking_lines().slice(0, 1)
	var weapon: PackedVector2Array = get_weapon_line()
	if lines.is_empty() or weapon.is_empty():
		return lines
	lines[0][0] = weapon[0]
	if _weight_radius > 0.0:
		# The addon tells where the middle of the weight is.
		lines[0][1] += weapon[1].direction_to(lines[0][1]) * _weight_radius * absf(global_scale.x)
	if not weapon_shape.edge.is_empty():
		lines.append(get_bone(_action_layer.item_bone).global_transform * weapon_shape.edge)
	return lines


## Returns what a block stops blows with, in world space: the shield, the weapon, or the forearm of
## bare hands.
func get_guard_line() -> PackedVector2Array:
	var line: PackedVector2Array = get_shield_line()
	if line.is_empty():
		line = get_weapon_line()
	if line.is_empty() and _action_layer != null:
		var arm: StringName = _action_layer.near_forearm
		if AttackBook.uses_off_arm(definition):
			arm = _action_layer.far_forearm
		var fore: Node2D = get_bone(arm)
		if fore != null:
			var tip: Vector2 = definition.rig.find_bone(arm).tip
			line = PackedVector2Array([fore.global_position, fore.to_global(tip)])
	return line


## Returns how far before the body a guard stops blows, in pixels. Bare arms do not get as far out.
func get_guard_gap() -> float:
	var is_bare: bool = AttackBook.is_bare(definition) and get_shield_line().is_empty()
	return BARE_GUARD_GAP if is_bare else GUARD_GAP


## Shows the pose again after something about it has changed, in the same tick.
func refresh() -> void:
	animate(SHORT_STEP)


## Returns the shield from top to bottom in world space. Empty if there is none on the arm.
func get_shield_line() -> PackedVector2Array:
	if not has_shield() or _shield_layer == null or not _shield_box.has_area():
		return []
	if get_action() != null and get_action().frees_hands():
		return []
	var bone: Node2D = get_bone(_shield_layer.shield_bone)
	var middle: float = _shield_box.get_center().x
	return PackedVector2Array(
		[
			bone.to_global(Vector2(middle, _shield_box.position.y)),
			bone.to_global(Vector2(middle, _shield_box.end.y)),
		]
	)


## Returns half the width that is seen of the shield, in world space.
func get_shield_half_width() -> float:
	var bone: Node2D = get_bone(_shield_layer.shield_bone)
	return bone.global_transform.basis_xform(Vector2(_shield_box.size.x * 0.5, 0.0)).length()


## Turns the fighter to [param side] at once, 1 or -1, without the motion of turning around.
func face_at_once(side: float) -> void:
	_context.facing = int(side)
	_context.clip_side = int(side)
	_context.aim = side
	_context._turn = side
	_context._head_turn = side
	_context._wanted_side = side
	_context.turn_target = 0.0
	aim = side


## Call this after putting the fighter somewhere else at once: the clip is over, and nothing is dragged along
## from where they were.
func appear_at_once() -> void:
	_context.action.stop()
	_context.action.clip = null
	motion.set_state(Vector2.ZERO, true, Vector2.UP)
	if _smoother != null:
		_smoother.forget()
	force_update_transform()
	animate(SHORT_STEP)
	settle_chains()
	for part: PosedPartRenderer in _posed_parts:
		part.settle(_bones, _context)


## Shows the hand without what it holds, or a flail without its chain and ball if [param only_chain].
func hide_weapon(only_chain: bool = false) -> void:
	show_weapon_again()
	for part: BodyPart in _renderers:
		var is_held: bool = String(part.bone_name).begins_with(CHAIN)
		if not only_chain:
			is_held = is_held or part.bone_name in _item_bones
		if is_held and _is_shown(part):
			_show(part, false)
			_hidden.append(part)


func show_weapon_again() -> void:
	for part: BodyPart in _hidden:
		if not _gone.has(part):
			_show(part, true)
	_hidden.clear()


func tint_streak(color: Color) -> void:
	if _streak != null:
		_streak.modulate = color


## Puts the clip that is playing back by [param seconds], which slows it down.
func hold_action_back(seconds: float) -> void:
	_context.action.time = maxf(_context.action.time - seconds, 0.0)


## Puts the clip back by [param seconds] and shows the pose it had then.
func go_back(seconds: float) -> void:
	if get_action() == null:
		return
	hold_action_back(seconds * get_action().speed)
	_context.action.advance(0.0, Vector2.ZERO, _context.leg_length)
	refresh()


## Lets the pose that the clip was moved on to come up in a moment instead of at once.
func catch_up() -> void:
	if _smoother != null and is_smooth:
		_smoother.catch_up()


## Lights up what is drawn of [param zone] for a moment.
func flash(zone: int, color: Color) -> void:
	_lit.clear()
	for part: BodyPart in _zone_parts[zone]:
		if _is_shown(part):
			_lit.append(_renderers[part])
			_tint(_renderers[part], color)
	_lit_left = FLASH_TIME


## Lights up the weapon, or the shield if there is one, for [param seconds] and a moment longer.
func flash_guard(color: Color, seconds: float, on_shield: bool) -> void:
	_put_out()
	var held: Array[StringName] = _item_bones
	if on_shield and _shield_layer != null:
		held = [_shield_layer.shield_bone]
	for part: BodyPart in _renderers:
		if held.has(part.bone_name) and _is_shown(part):
			_lit.append(_renderers[part])
			_tint(_renderers[part], color)
	_lit_left = seconds + FLASH_TIME


func _process(delta: float) -> void:
	super(delta)
	if _lit_left <= 0.0:
		return
	_lit_left -= delta
	if _lit_left <= 0.0:
		_put_out()


## Ends a [method flash].
func _put_out() -> void:
	_lit_left = 0.0
	for renderer: Node2D in _lit:
		if is_instance_valid(renderer):
			_tint(renderer, Color.WHITE)
	_lit.clear()


## Moves the bones. What only follows them is left for [method update_parts]. Also draws the streak
## of a blow, instead of the one of the addon.
func animate(delta: float) -> void:
	_is_animating = _has_crew
	if delta > SHORT_STEP:
		_parts_time += delta
	if _rebuild_queued:
		_rebuild()
	if _animator == null and _wants_animator:
		_wants_animator = false
		_animator = QuickAnimator.create(self)
	if _animator != null and _rig_root != null:
		_keep_feet_under_body(delta)
		_animate_quickly(delta)
	else:
		super(delta)
	_is_animating = false
	# It was the time for the parts.
	_context.delta = delta
	if delta <= SHORT_STEP:
		return
	if _streak == null or rules == null:
		return
	var clip: ActionClip = get_action()
	var is_on: bool = clip != null and clip.leaves_streak() and not recoil.is_stopped()
	var line: PackedVector2Array = []
	if is_on:
		var is_thrust: bool = rules.attacks.kind_of(clip) == AttackBook.Kind.THRUST
		_streak.is_stab = is_thrust and not rules.attacks.is_swipe(definition, clip)
		_streak.is_wide = rules.attacks.find_drawn(clip) != null
		var from: float = STREAK_FROM.y if _streak.is_stab else STREAK_FROM.x
		var time: float = get_action_time()
		is_on = time >= clip.strike_from * from and time <= clip.strike_to + STREAK_AFTER
		line = get_blade_lines()[0]
	_streak.follow(line, is_on, delta)


## Does what the addon does in [method animate], with the compiled library.
func _animate_quickly(delta: float) -> void:
	var rig_scale: float = absf(global_scale.x)
	_context.ground_probe = _pick_ground_probe()
	_context.update(definition.motion_set, delta, rig_scale, _rig_root.global_transform)
	_rig_root.scale = Vector2(_context.facing, 1.0)
	_context.rig_to_world = _rig_root.global_transform
	_context.weapon = definition.get_weapon_style()
	_context.shield = definition.shield
	_context.action.advance(
		delta,
		_context.clip_step(),
		_context.leg_length,
		_context.input.on_floor,
		_context.move_amount
	)
	_animator.move(_pose, _context)
	_smooth(delta)
	_stack_arms()
	_rig_root.scale = Vector2(_context.facing, 1.0) * _pose.body_scale
	_sight_delay = maxi(_sight_delay - 1, 0)
	if is_unseen():
		_was_unseen = true
		_draw_trail(delta)
		return
	_layers.follow_bones(_bones.values())
	for part: PosedPartRenderer in _posed_parts:
		if _was_unseen:
			part.settle(_bones, _context)
		part.update_pose(_bones, _context)
	_was_unseen = false
	if _context.is_turning():
		_show_turn()
	_draw_trail(delta)


## Takes the jerks out of what the layers made of the bones.
func _smooth(delta: float) -> void:
	# A dragon has no hips.
	if not is_smooth or not PoseSmoother.fits(_bones):
		return
	if _smoother == null:
		_smoother = PoseSmoother.new(_context.bones_parent_first, _bones)
	var steps: float = delta if delta > SHORT_STEP else 0.0
	if global_position.distance_squared_to(_was_at) > LEAPS * LEAPS:
		# They were put somewhere else, as in a finisher.
		_smoother.forget()
	_was_at = global_position
	_smoother.smooth(_context.action, _context.facing, recoil.out_of_control > 0.0, steps)


func _move_bones() -> void:
	super()
	if _is_animating:
		_smooth(_context.delta)


## Call this after putting the character somewhere else at once.
func settle_chains() -> void:
	super()
	if _animator != null:
		_animator.forget(true)


## The addon asks this once the bones are in place, and leaves out everything that follows them if
## the answer is yes. That is how it all waits for [method update_parts], except partway through a
## turn: the bones are then moved on to where they are seen, and the parts have to go first.
func is_unseen() -> bool:
	var is_hidden: bool = super()
	if not _is_animating:
		return is_hidden
	_parts_are_late = not is_hidden
	if is_hidden:
		_parts_are_stale = true
		_parts_time = 0.0
		return true
	if not _context.is_turning():
		return true
	_parts_are_late = false
	super._stack_arms()
	_was_unseen = _parts_are_stale
	_parts_are_stale = false
	_context.delta = maxf(_parts_time, SHORT_STEP)
	_parts_time = 0.0
	return false


## Which arm is in front is only seen, so it waits for [method update_parts].
func _stack_arms() -> void:
	if not _is_animating:
		super()


## Returns whether the ground is looked for in the physics of the world.
func sees_real_ground() -> bool:
	return not ground_probe_override.is_valid() and not Engine.is_editor_hint()


func _physics_ground_probe(from: Vector2, to: Vector2, mask: int) -> Dictionary:
	_ground_query.from = from
	_ground_query.to = to
	_ground_query.collision_mask = mask
	if body != null and _ground_query.exclude.is_empty():
		_ground_query.exclude = [body.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(_ground_query)


func _find_ground_layers() -> void:
	super()
	if _ground == null:
		return
	_ground = SwiftGround.new(self)
	for layer: MotionLayer in definition.motion_set.layers:
		if layer is LegIKLayer:
			_ground.setup(definition, _action_layer, (layer as LegIKLayer).ground_mask)
	_context.ground = _ground.profile


## Returns whether this body has [param zone]. One that is not built like a human has only a torso.
func has_zone(zone: int) -> bool:
	if zone == BodyZone.Id.TORSO:
		return true
	# The rig knows this before the bones are built.
	return has_human_body() and definition.rig.find_bone(get_zone_bone(zone)) != null


## Returns the bone [param zone] is on. The torso of a body without a spine is the first bone on
## its root.
func get_zone_bone(zone: int) -> StringName:
	if zone != BodyZone.Id.TORSO or has_human_body():
		return BodyZone.all()[zone].bone
	for bone: BoneDefinition in definition.rig.bones:
		if not bone.parent_name.is_empty():
			return bone.name
	return &""


## Returns the ends of the middle line of [param zone] in world space. Empty if it is not there.
func get_zone_line(zone: int) -> PackedVector2Array:
	if not _zone_nodes.is_empty():
		var node: Node2D = _zone_nodes[zone]
		return node.global_transform * _zone_lines[zone] if node != null else PackedVector2Array()
	var bone: Node2D = get_bone(get_zone_bone(zone)) if has_zone(zone) else null
	if bone == null:
		return []
	var info: BodyZone = BodyZone.all()[zone]
	if has_human_body():
		return PackedVector2Array([bone.to_global(info.start), bone.to_global(info.end)])
	var tip: Vector2 = definition.rig.find_bone(bone.name).tip
	return PackedVector2Array([bone.global_position, bone.to_global(tip)])


func has_human_body() -> bool:
	return definition.rig.find_bone(BodyZone.all()[BodyZone.Id.TORSO].bone) != null


func has_shield() -> bool:
	return definition != null and definition.shield != null


## Returns [param bone] and every bone that hangs on it.
func get_bones_from(bone: StringName) -> Array[StringName]:
	var found: Array[StringName] = [bone]
	for other: BoneDefinition in _context.bones_parent_first:
		if found.has(other.parent_name):
			found.append(other.name)
	return found


## Returns the bones that [param bone] hangs on, nearest first.
func get_parents_of(bone: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	var step: BoneDefinition = definition.rig.find_bone(bone)
	while step != null and not step.is_root():
		step = definition.rig.find_bone(step.parent_name)
		if step != null and not step.is_root():
			found.append(step.name)
	return found


func _rebuild() -> void:
	_animator = null
	_smoother = null
	_wants_animator = true
	_is_measured = not _bones.is_empty()
	_zone_nodes.clear()
	_zone_lines.clear()
	_parts_are_late = false
	_parts_time = 0.0
	_renderers.clear()
	_cloth_renderers.clear()
	_carriers.clear()
	_to_paint.clear()
	_is_new.clear()
	_gone.clear()
	_cut_off.clear()
	_painted.clear()
	if Engine.is_editor_hint() or definition == null or definition.rig == null or rules == null:
		super()
		return
	if definition != _own:
		_saved = definition
	hit_layer = HitLayer.new()
	_own = _copy(_saved)
	_rest = RigKinematics.global_transforms(_own.rig.bones_parent_first(), null)
	_fit_weapon()
	_sort_parts()
	_find_armor()
	_add_stumps()
	_measure_shield()
	recoil.reset()
	open_for = 0.0
	unguarded_for = 0.0
	meeting.reset()
	definition = _own
	super()
	if _action_layer == null or _rig_root == null:
		return
	if _streak == null:
		_streak = SwingStreak.new()
		add_child(_streak, false, Node.INTERNAL_MODE_BACK)
	_streak.clear()
	show_swing_trail = false
	var recoil_layer: RecoilLayer = RecoilLayer.new()
	recoil_layer.recoil = recoil
	recoil_layer.forearm = _action_layer.near_forearm
	recoil_layer.item_bone = _action_layer.item_bone
	recoil_layer.spine_bone = _action_layer.spine_bone
	aim_layer.rules = rules
	aim_layer.definition = _own
	aim_layer.near_forearm = _action_layer.near_forearm
	aim_layer.far_forearm = _action_layer.far_forearm
	aim_layer.item_bone = _action_layer.item_bone
	aim_layer.spine_bone = _action_layer.spine_bone
	aim_layer.front_foot = _action_layer.far_foot
	aim_layer.length = _find_length()
	stance_layer = StanceLayer.new()
	stance_layer.rules = rules
	stance_layer.definition = _own
	_own_and_shared_layers.insert(_own_and_shared_layers.find(_action_layer), stance_layer)
	var footing_layer: FootingLayer = FootingLayer.new()
	footing_layer.near_foot = _action_layer.near_foot
	footing_layer.far_foot = _action_layer.far_foot
	footing_layer.aim_layer = aim_layer
	var place: int = _own_and_shared_layers.find(_action_layer) + 1
	_own_and_shared_layers.insert(place, footing_layer)
	_own_and_shared_layers.insert(place, recoil_layer)
	_own_and_shared_layers.insert(place, _create_guard_layer(false))
	_own_and_shared_layers.insert(place, aim_layer)
	_guide_chain()
	if has_shield() and _shield_layer != null:
		place = _own_and_shared_layers.find(_shield_layer) + 1
		_own_and_shared_layers.insert(place, _create_guard_layer(true))
	_find_zones()
	if not is_visible_in_tree():
		for part: BodyPart in _renderers:
			if part is FilledPart and _is_shown(part):
				_is_new[part as FilledPart] = true
				_to_paint.append(part as FilledPart)


## Remembers what [method get_zone_line] works with.
func _find_zones() -> void:
	for zone: BodyZone in BodyZone.all():
		var node: Node2D = get_bone(get_zone_bone(zone.id)) if has_zone(zone.id) else null
		var line: PackedVector2Array = [zone.start, zone.end]
		if node != null and not has_human_body():
			line = [Vector2.ZERO, definition.rig.find_bone(node.name).tip]
		_zone_nodes.append(node)
		_zone_lines.append(line)


## Lets a [ChainLayer] swing the weight of a flail instead of what the addon has for it.
func _guide_chain() -> void:
	for index: int in _own_and_shared_layers.size():
		var layer: WeaponChainLayer = _own_and_shared_layers[index] as WeaponChainLayer
		if layer != null and layer.fits(_own.rig):
			_own_and_shared_layers[index] = _create_chain(layer)
			return


func _create_chain(like: WeaponChainLayer) -> ChainLayer:
	var layer: ChainLayer = ChainLayer.new()
	layer.take_after(like)
	layer.recoil = recoil
	return layer


func _create_guard_layer(with_shield: bool) -> GuardLayer:
	var layer: GuardLayer = GuardLayer.new()
	layer.meeting = meeting
	layer.with_shield = with_shield
	layer.definition = _own
	layer.near_forearm = _action_layer.near_forearm
	layer.far_forearm = _action_layer.far_forearm
	layer.item_bone = _action_layer.item_bone
	if with_shield:
		layer.shield_bone = _shield_layer.shield_bone
		layer.shield_size = _shield_box.size * 0.5
	return layer


## Makes the bone of the weapon as long as the weapon is drawn, so that what hits, the streak and
## the aim agree with what is seen.
func _fit_weapon() -> void:
	weapon_shape = WeaponShape.new()
	if _action_layer_of(_own) == null or _own.weapon == null:
		return
	var bone: StringName = _action_layer_of(_own).item_bone
	weapon_shape = WeaponShape.read(_own, bone)
	if weapon_shape.tip.y <= 0.0:
		return
	_own.rig = _own.rig.duplicate()
	var bones: Array[BoneDefinition] = _own.rig.bones.duplicate()
	for index: int in bones.size():
		if bones[index].name == bone:
			bones[index] = bones[index].duplicate()
			bones[index].tip = weapon_shape.tip
	_own.rig.bones = bones


func _action_layer_of(from: CharacterDefinition) -> ActionLayer:
	if from.motion_set == null:
		return null
	for layer: MotionLayer in from.motion_set.layers:
		if layer is ActionLayer:
			return layer
	return null


## Returns the bones of the chain of a flail, with its weight.
func _find_chain(rig: RigDefinition) -> Array[BoneDefinition]:
	return rig.bones.filter(
		func(bone: BoneDefinition) -> bool: return bone.name.begins_with(CHAIN)
	)


## Returns how far the weapon goes from the hand, with its chain if it has one.
func _find_length() -> float:
	var length: float = weapon_shape.tip.length() if _own.weapon != null else 0.0
	_weight_radius = 0.0
	for bone: BoneDefinition in _find_chain(_own.rig):
		length += bone.tip.length()
		_weight_radius = bone.tip.length() * 0.5
	return length


func _measure_shield() -> void:
	_shield_box = Rect2()
	for part: BodyPart in _own.parts:
		if not part is ShapePart or part.group != &"shield" or not part.visible:
			continue
		var place: Transform2D = Transform2D(part.rotation, part.offset)
		for point: Vector2 in place * PackedVector2Array((part as ShapePart).points):
			if _shield_box == Rect2():
				_shield_box.position = point
			_shield_box = _shield_box.expand(point)


## Returns a copy of [param saved] that shares everything but what damage changes.
func _copy(saved: CharacterDefinition) -> CharacterDefinition:
	var copy: CharacterDefinition = saved.duplicate()
	copy.palette = saved.palette.duplicate()
	copy.palette.colors = saved.palette.colors.merged(DamageMarks.COLORS, true)
	copy.disabled_actions = saved.disabled_actions.duplicate()
	copy.own_layers = saved.own_layers + ([hit_layer] as Array[MotionLayer])
	var parts: Array[BodyPart] = []
	for part: BodyPart in saved.parts:
		if part == null:
			continue
		var twin: BodyPart = part.duplicate()
		if twin is FilledPart:
			(twin as FilledPart).details = (part as FilledPart).details.duplicate()
			_painted[twin] = (twin as FilledPart).details.size()
		if twin is ClothPart:
			_weigh_down(twin as ClothPart)
		parts.append(twin)
	copy.parts = parts
	return copy


## Makes [param cloth] heavy enough that a lunge does not throw it over the head.
func _weigh_down(cloth: ClothPart) -> void:
	cloth.gravity *= CLOTH_WEIGHT
	cloth.inertia *= CLOTH_CALM
	cloth.drag = maxf(cloth.drag, CLOTH_DRAG)
	cloth.stiffness = maxf(cloth.stiffness, CLOTH_STIFFNESS)
	cloth.max_bend = minf(cloth.max_bend, CLOTH_BEND)


func _sort_parts() -> void:
	_zone_parts.clear()
	var order: Dictionary[BodyPart, int] = {}
	for index: int in _own.parts.size():
		order[_own.parts[index]] = _own.parts[index].z_index * 1000 + index
	for zone: BodyZone in BodyZone.all():
		var bones: Array[StringName] = [get_zone_bone(zone.id)]
		if not has_zone(zone.id):
			bones.clear()
		elif zone.id == BodyZone.Id.TORSO:
			bones.append(&"hips")
		elif BodyZone.is_leg(zone.id):
			bones.append(StringName(String(zone.bone).replace("shin", "foot")))
		var parts: Array = _own.parts.filter(
			func(part: BodyPart) -> bool: return bones.has(part.bone_name) and part is FilledPart
		)
		parts.sort_custom(func(a: BodyPart, b: BodyPart) -> bool: return order[a] > order[b])
		_zone_parts.append(parts)


func _find_armor() -> void:
	body_size = BodySize.measure(_zone_parts, get_leg_length())
	_plates.clear()
	_mail.clear()
	_under.clear()
	armor_strengths.resize(BodyZone.COUNT)
	armor_weights.resize(BodyZone.COUNT)
	var heaviest: float = rules.materials.values().max()
	for zone: BodyZone in BodyZone.all():
		var plates: Array[BodyPart] = []
		var mail: Array[BodyPart] = []
		var strength: float = 0.0
		var from_behind: Array = _zone_parts[zone.id].duplicate()
		from_behind.reverse()
		var body: FilledPart = null
		var is_below_plate: bool = false
		for part: FilledPart in from_behind:
			if part.flush and body != null:
				# Buckles and trims go with what they lie on.
				if is_below_plate:
					plates.append(part)
				continue
			is_below_plate = false
			var is_metal: bool = rules.materials.has(part.color_slot)
			is_metal = is_metal and not NO_ARMOR_GROUPS.has(part.group) and part.visible
			if is_metal:
				strength = maxf(strength, rules.materials[part.color_slot])
			if body == null and not part is ClothPart:
				body = part
				if is_metal:
					mail.append(part)
			elif is_metal:
				plates.append(part)
				is_below_plate = true
		if zone.id == BodyZone.Id.TORSO:
			_keep_chest(plates, mail)
		if zone.id == BodyZone.Id.HEAD:
			# A bare skull or beak is a face, not a helmet.
			var face: Array[BodyPart] = plates.filter(
				func(part: BodyPart) -> bool: return part.group == &"head"
			)
			for part: BodyPart in face:
				plates.erase(part)
			mail = mail.filter(func(part: BodyPart) -> bool: return part.group != &"head")
			strength = 0.0
			for part: BodyPart in plates:
				strength = maxf(strength, rules.materials.get((part as FilledPart).color_slot, 0.0))
		armor_weights[zone.id] = strength / heaviest * ZONE_WEIGHTS[zone.id]
		if plates.size() + mail.size() > 1:
			strength *= LAYERED
		_plates.append(plates)
		_mail.append(mail)
		armor_strengths[zone.id] = strength
		if body != null and not plates.is_empty():
			_add_bare_limb(zone, body, plates)


## Moves the innermost of [param plates] on the torso to [param mail], which stays on, if there would be
## no chest without it. The hips are part of the torso, so they can be the lowest part of it.
func _keep_chest(plates: Array[BodyPart], mail: Array[BodyPart]) -> void:
	var torso: BodyZone = BodyZone.all()[BodyZone.Id.TORSO]
	var middle: Vector2 = torso.start.lerp(torso.end, 0.5)
	var side: Vector2 = Vector2(torso.radius * 0.45, 0.0)
	var covers_chest: Callable = func(part: BodyPart) -> bool:
		return [middle - side, middle, middle + side].all(
			func(place: Vector2) -> bool: return _covers(part, torso.id, place)
		)
	for part: BodyPart in _zone_parts[torso.id]:
		# Capes and the lining of coats hang behind the body. Those on the shoulders swing aside.
		var is_chest: bool = part.group == &"torso" and part.z_index >= 0 and part.visible
		if is_chest and not plates.has(part) and covers_chest.call(part):
			return
	var kept: int = plates.find_custom(covers_chest)
	if kept < 0:
		return
	mail.append(plates.pop_at(kept))
	# Its buckles and trims stay with it.
	while kept < plates.size() and plates[kept].flush:
		mail.append(plates.pop_at(kept))


## Adds a limb to show once [param plates] are gone, where nothing else is drawn under them.
func _add_bare_limb(zone: BodyZone, body: FilledPart, plates: Array[BodyPart]) -> void:
	if zone.id <= BodyZone.Id.TORSO:
		return
	var middle: Vector2 = zone.start.lerp(zone.end, 0.4)
	for part: BodyPart in _zone_parts[zone.id]:
		if not plates.has(part) and _covers(part, zone.id, middle):
			return
	var width: float = zone.radius * 0.68
	var length: float = zone.end.y
	var limb: ShapePart = ShapePart.new()
	limb.bone_name = zone.bone
	limb.z_index = body.z_index
	limb.points = [
		Vector2(-width, -2.0),
		Vector2(width * 0.9, -2.0),
		Vector2(width * 1.05, length * 0.3),
		Vector2(width * 0.65, length * 0.78),
		Vector2(-width * 0.6, length * 0.78),
		Vector2(-width * 1.1, length * 0.35),
	]
	limb.color_slot = &"skin" if _own.palette.colors.has(&"skin") else body.color_slot
	limb.shade_slot = &""
	limb.outline_width = 0.0
	limb.hidden_in_shadow = body.hidden_in_shadow
	limb.visible = false
	var fold: PartDetail = PartDetail.new()
	fold.points = [Vector2(-width, 1.0), Vector2(-width * 0.2, length * 0.3), Vector2(-width * 0.5, length * 0.8), Vector2(-width * 1.4, length * 0.5)]
	fold.color_slot = StringName(limb.color_slot + "_shade")
	if _own.palette.colors.has(fold.color_slot):
		limb.details.append(fold)
	_painted.set(limb, limb.details.size())
	_under[zone.id] = limb
	_own.parts.append(limb)
	_zone_parts[zone.id].append(limb)


func _add_stumps() -> void:
	_stumps.clear()
	for zone: BodyZone in BodyZone.all():
		var bone: BoneDefinition = _own.rig.find_bone(zone.bone)
		if zone.id == BodyZone.Id.TORSO or bone == null or not has_zone(zone.id):
			continue
		var depth: int = STUMP_NEAR_DEPTH
		for part: BodyPart in _zone_parts[zone.id]:
			depth = mini(depth, part.z_index)
		var stump: BodyPart = _create_stump(bone.parent_name, bone.rest_position, zone, -1.0, depth + 1)
		stump.visible = false
		_stumps[zone.id] = stump
		_own.parts.append(stump)


## Returns the cut end of a limb, on [param bone] at [param place]. [param end] is 1 for the
## limb that came off and -1 for what it came off from.
func _create_stump(
	bone: StringName, place: Vector2, zone: BodyZone, end: float, depth: int
) -> ShapePart:
	var out: Vector2 = zone.start.direction_to(zone.end) * -end
	var marks: DamageMarks = DamageMarks.new(place, out, Vector2.DOWN, zone.radius)
	var stump: ShapePart = ShapePart.new()
	stump.bone_name = bone
	stump.z_index = depth
	stump.points = marks.spot(place, zone.radius * 0.75, zone.radius * 0.85)
	stump.smoothing = 1
	stump.color_slot = DamageMarks.GORE
	stump.outline_width = 0.0
	stump.details = marks.stump()
	return stump


func _create_posed_renderer(
	part: BodyPart,
	built: CharacterDefinition,
	rest: Dictionary[StringName, Transform2D],
	style: ArtStyle
) -> PosedPartRenderer:
	var renderer: PosedPartRenderer
	if part is ClothPart:
		renderer = SwiftClothRenderer.new()
		(renderer as SwiftClothRenderer).setup(part as ClothPart, built, rest, style)
		_cloth_renderers.append(renderer)
	elif part is BendPart:
		renderer = SwiftBendRenderer.new()
		(renderer as SwiftBendRenderer).setup(part as BendPart, built, rest, style)
	else:
		renderer = super(part, built, rest, style)
	if renderer != null:
		_renderers[part] = renderer
	return renderer


func _create_renderer(part: BodyPart, palette: Palette, style: ArtStyle) -> Node2D:
	var renderer: Node2D
	if part is ShapePart:
		renderer = SwiftShapeRenderer.new()
		(renderer as SwiftShapeRenderer).setup(part as ShapePart, palette, style)
	else:
		renderer = super(part, palette, style)
	if renderer != null:
		_renderers[part] = renderer
	return renderer


func _is_shown(part: BodyPart) -> bool:
	return _renderers.has(part) and _renderers[part].visible


func _show(part: BodyPart, on: bool) -> void:
	var renderer: Node2D = _renderers.get(part)
	if renderer == null:
		return
	renderer.visible = on
	if renderer is ClothPartRenderer and (renderer as ClothPartRenderer).get_front() != null:
		(renderer as ClothPartRenderer).get_front().visible = on


func _take(parts: Array) -> Array[BodyPart]:
	var taken: Array[BodyPart] = []
	for part: BodyPart in parts:
		if _gone.has(part):
			continue
		_gone[part] = true
		_show(part, false)
		var piece: BodyPart = part.duplicate()
		piece.visible = true
		if piece is FilledPart:
			(piece as FilledPart).details = (part as FilledPart).details.duplicate()
		taken.append(piece)
	return taken


func _take_on(bones: Array[StringName]) -> Array[BodyPart]:
	return _take(
		_own.parts.filter(func(part: BodyPart) -> bool: return bones.has(part.bone_name))
	)


func _is_armor(part: BodyPart, zone: int) -> bool:
	return _plates[zone].has(part) or _mail[zone].has(part)


func _to_bone(zone: int, point: Vector2) -> Vector2:
	return get_bone(get_zone_bone(zone)).global_transform.affine_inverse() * point


## Returns whether [param part] is drawn at [param place], in the space of the zone's bone.
func _covers(part: BodyPart, zone: int, place: Vector2) -> bool:
	var spot: Vector2 = _to_part(part, get_zone_bone(zone)) * place
	if part is ClothPart:
		return Rect2(0.0, 0.0, 1.0, 1.0).has_point((part as ClothPart).share_at(spot))
	return part is ShapePart and Geometry2D.is_point_in_polygon(spot, (part as ShapePart).points)


## Leads from the space of [param bone] to that of [param part], with the body at rest.
func _to_part(part: BodyPart, bone: StringName) -> Transform2D:
	var place: Transform2D = _rest[part.bone_name] * Transform2D(part.rotation, part.offset)
	return place.affine_inverse() * _rest[bone]


func _marks_at(bone: StringName, point: Vector2, way: Vector2, size: float) -> DamageMarks:
	var to_bone: Transform2D = get_bone(bone).global_transform.affine_inverse()
	return DamageMarks.new(
		to_bone * point, to_bone.basis_xform(way), to_bone.basis_xform(Vector2.DOWN), size
	)


func _mark_parts(parts: Array, zone: int, marks: DamageMarks, kind: StringName) -> void:
	var seen: Array = parts.filter(
		func(part: BodyPart) -> bool: return not part.flush and _is_shown(part)
	)
	var hit: Array = []
	for reach: float in [0.0, 0.6, -0.6, 1.1, -1.1]:
		for part: BodyPart in seen:
			if not hit.has(part) and _covers(part, zone, marks.place + marks.way * marks.size * reach):
				hit.append(part)
	if hit.is_empty() and not seen.is_empty():
		hit.append(seen[-1])
	_paint(hit.slice(0, MARKED_PARTS), get_zone_bone(zone), marks, kind)


## Paints one mark on all of [param parts]. It is made in the space of [param bone].
func _paint(parts: Array, bone: StringName, marks: DamageMarks, kind: StringName) -> void:
	var details: Array[PartDetail] = marks.call(kind)
	for part: FilledPart in parts:
		if not _is_shown(part):
			continue
		var to_part: Transform2D = _to_part(part, bone)
		for detail: PartDetail in details:
			var own: PartDetail = detail.duplicate()
			own.points = to_part * detail.points
			if part is ClothPart:
				var shares: PackedVector2Array = []
				for point: Vector2 in own.points:
					shares.append((part as ClothPart).share_at(point))
				own.points = shares
			# Appending does not tell the definition, which would build everything again.
			part.details.append(own)
		while part.details.size() > _painted.get(part, 0) + MOST_DETAILS:
			part.details.remove_at(_painted.get(part, 0))
		_repaint_soon(part)


## Colors one part. Its details and lines are drawn by nodes below [param renderer].
func _tint(renderer: Node2D, color: Color) -> void:
	renderer.self_modulate = color
	for painted: Node in renderer.get_children():
		if painted is CanvasItem:
			(painted as CanvasItem).self_modulate = color


## Paints one part again, with the details it has now.
func _repaint(part: FilledPart) -> void:
	if _read_look(part):
		_forget_paint(_renderers[part])


## Paints [param part] again as soon as there is time for it. Until then it looks as before.
func _repaint_soon(part: FilledPart) -> void:
	if not _read_look(part):
		return
	_is_new.erase(part)
	if not _to_paint.has(part):
		_to_paint.append(part)


## Reads the colors and details of [param part] again. Returns false if it is not drawn.
func _read_look(part: FilledPart) -> bool:
	var renderer: Node2D = _renderers.get(part)
	var painter: PartPainter
	if renderer is ShapePartRenderer:
		painter = (renderer as ShapePartRenderer)._painter
	elif renderer is BendPartRenderer:
		painter = (renderer as BendPartRenderer)._painter
	elif renderer is ClothPartRenderer:
		painter = (renderer as ClothPartRenderer)._painter
	else:
		return false
	painter.setup(part, _own.palette, style_override if style_override != null else _own.style)
	return true


func _forget_paint(renderer: Node2D) -> void:
	if renderer is SwiftShapeRenderer:
		(renderer as SwiftShapeRenderer).forget_paint()
	elif renderer is SwiftBendRenderer:
		(renderer as SwiftBendRenderer).forget_paint()
	elif renderer is SwiftClothRenderer:
		(renderer as SwiftClothRenderer).forget_paint()


## Paints one of the parts that wait for it. Returns false if there are none. [ClothCrew] calls this
## as often as there is time for. All at once, the marks of a single blow would be a hitch.
func paint_next() -> bool:
	if _to_paint.is_empty() or _rebuild_queued or _rig_root == null:
		return false
	var part: FilledPart = _to_paint.pop_front()
	var renderer: Node2D = _renderers.get(part)
	if renderer == null or not renderer.is_inside_tree():
		return true
	if not _is_new.erase(part):
		_forget_paint(renderer)
	if renderer is SwiftShapeRenderer:
		(renderer as SwiftShapeRenderer).paint_ahead()
	elif renderer is SwiftBendRenderer:
		(renderer as SwiftBendRenderer).paint_ahead()
	elif renderer is SwiftClothRenderer:
		(renderer as SwiftClothRenderer).paint_ahead()
	return true
