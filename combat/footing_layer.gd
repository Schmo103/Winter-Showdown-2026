@tool
class_name FootingLayer
extends MotionLayer
## Walks the feet of a fighter who strikes. Put it before the [LegIKLayer]. One of these belongs to one
## character.
##
## A foot is either on the ground, where it does not move at all, or in a step, which takes it in one arc to
## where it is needed when it lands. The steps that are drawn in the clip are taken when they are drawn, as
## far as the body really gets by then. The fighter takes steps of their own in between: to keep up with a
## body that runs into its blow, and to come back to the stance after it. If someone walks off meanwhile,
## the feet flow into the walk.

## A foot that is drawn this far up, in hundredths of a leg length, is in a step.
const LIFTED: float = 1.0
## How far a foot on the ground may be from where it belongs before it takes a step of its own, in
## hundredths of a leg length: usually, while the weapon swings, and in the end.
const FAR_OFF: float = 17.0
const FAR_OFF_SWINGING: float = 60.0
const FAR_OFF_AT_REST: float = 5.0
## How long before and after the strike counts as swinging, in seconds.
const SWINGS: Vector2 = Vector2(0.06, 0.1)
## How long a step of its own takes at the least and the most, and how much for each hundredth of a leg.
const STEP_TIMES: Vector2 = Vector2(0.13, 0.24)
const STEP_TIME_PER_WAY: float = 0.0024
## A step of its own goes this high: at least, at most, and for each hundredth of a leg.
const STEP_HEIGHTS: Vector2 = Vector2(4.0, 14.0)
const HEIGHT_PER_WAY: float = 0.16
## The next foot leaves the ground when the other one is this far through its step.
const OVERLAPS: float = 0.8
## How much further than needed a foot steps when the body is running on, in seconds of its speed.
const STEPS_AHEAD: float = 0.02
## The way that a body will still run is guessed from this much time at the most.
const LOOKS_AHEAD: float = 0.09
## A step of its own is not worth it if the clip has one for either foot within this time.
const DRAWN_SOON: float = 0.12
## How far the heel comes up when a step starts and the toes when it ends, in radians.
const PUSHES_OFF: float = 0.42
const LANDS_ON_HEEL: float = 0.2
## How far the heel is behind the ankle, compared to the toes in front of it.
const HEEL_LENGTH: float = 0.5
## How quickly the goal of a step and the turn of a foot follow what they should be.
const GOAL_FOLLOWS: float = 22.0
const TURNS: float = 24.0
## How long the feet take to flow into a walk.
const FLOWS: float = 0.24
## How quickly the feet come down when a blow is held up in the middle of a leap, and how quickly that is
## over when it goes on.
const COMES_DOWN: float = 16.0
## Share of its length to which a leg stretches.
const STRETCHES: float = 0.975
const LEAST_REACH: float = 0.4
## A body that gets this far in one tick was put somewhere else, in leg lengths.
const JUMPS: float = 0.8
## A drawn step moves on as it is drawn if it is at least this long, in hundredths of a leg length. What is
## left of one has to take this many seconds to be worth starting.
const FOLLOWS_DRAWN: float = 8.0
const SHORTEST_DRAWN: float = 0.03
## A foot slides along this far at the most when the leg is too short, in hundredths of a leg length. Then
## it takes a step.
const SLIPS: float = 1.5
const RUNS_ON_FROM: float = 0.3
## A body that is this much faster than drawn, in hundredths of a leg length a second, is running.
const RUNS_FROM: float = 25.0
## Share of the walking speed from which the feet are left to the walk.
const WALKS_OFF: float = 0.35
## Clips that are not blows, but in which the feet stay where a blow took them.
const AFTER_BLOWS: Array[StringName] = [&"blocked", &"parried"]


class Foot:
	extends RefCounted
	## Where it is along the ground, facing forward, how high its sole is and how far its toes point down.
	var x: float = 0.0
	var lift: float = 0.0
	var pitch: float = 0.0
	## The step it is in: how far that is, from 0 to 1, or below 0 on the ground.
	var done: float = -1.0
	var takes: float = 0.0
	var from: float = 0.0
	var from_lift: float = 0.0
	var from_pitch: float = 0.0
	var goal: float = 0.0
	var height: float = 0.0
	## When the drawn step of the clip that it is started and ends, or below 0 for one of its own.
	var begun: float = -1.0
	var ends: float = -1.0

	func is_down() -> bool:
		return done < 0.0

	func is_drawn() -> bool:
		return done >= 0.0 and ends >= 0.0


## What this layer needs to know about a clip.
class Drawing:
	extends RefCounted
	var curve: ActionCurve
	## From when to when each foot is off the ground.
	var steps: Dictionary[StringName, PackedVector2Array] = {}


class State:
	extends RefCounted
	var clip: ActionClip
	var time: float = 0.0
	## Null for a clip that is no blow.
	var drawing: Drawing
	## Whether the feet are walked by this layer.
	var is_on: bool = false
	var feet: Dictionary[StringName, Foot] = {}
	var body_x: float = 0.0
	var facing: int = 0
	## How far the feet came down while the clip stood still, from 0 to 1.
	var down: float = 0.0
	## How much of the way into what the feet do otherwise is left, from 1 to 0, and how far off each foot was
	## at its start: along the ground, up and turned.
	var flow: float = 0.0
	var off: Dictionary[StringName, Vector3] = {}


var near_foot: StringName
var far_foot: StringName
var aim_layer: AimLayer
var _drawings: Dictionary[ActionClip, Drawing] = {}


func create_state() -> RefCounted:
	return State.new()


func apply(pose: Pose, context: MotionContext, state: RefCounted) -> void:
	var memory: State = state as State
	if not pose.foot_targets.has(near_foot) or not pose.foot_targets.has(far_foot):
		return
	for name: StringName in [near_foot, far_foot]:
		if not memory.feet.has(name):
			memory.feet[name] = Foot.new()
	var action: ActionPlayer = context.action
	var way: float = _follow_body(context, memory)
	var is_new: bool = action.clip != memory.clip or action.time < memory.time
	var is_held: bool = action.clip != null and not is_new and action.time == memory.time
	var hangs: bool = is_held and action.clip.strikes() and action.time >= action.clip.strike_from
	memory.down = lerpf(memory.down, float(hangs), 1.0 - exp(-COMES_DOWN * context.delta))
	memory.clip = action.clip
	memory.time = action.time if action.clip != null else 0.0
	if is_new:
		memory.drawing = _find_drawing(action.clip)
	if _leads_feet(context, memory):
		if not memory.is_on or is_new:
			_take_over(memory)
		if not is_held:
			_walk(pose, context, memory, way / maxf(context.delta, 0.001))
		_put_feet(pose, context, memory)
		if action.clip == null and _is_at_rest(pose, context, memory):
			_let_go(pose, memory)
	else:
		if memory.is_on:
			_let_go(pose, memory)
		_flow(pose, context, memory)
	if not memory.is_on:
		for name: StringName in [near_foot, far_foot]:
			var foot: Foot = memory.feet[name]
			var target: Pose.FootTarget = pose.foot_targets[name]
			foot.x = memory.body_x + target.ground_point.x
			foot.lift = target.lift
			foot.pitch = target.pitch


## Returns how far the body got since the last tick, in character pixels.
func _follow_body(context: MotionContext, memory: State) -> float:
	var scale: float = maxf(absf(context.rig_to_world.get_scale().x), 0.001)
	var body_x: float = context.rig_to_world.origin.x * context.facing / scale
	var way: float = body_x - memory.body_x
	if memory.facing != context.facing or absf(way) > JUMPS * context.leg_length:
		way = 0.0
		memory.is_on = false
		memory.flow = 0.0
	memory.body_x = body_x
	memory.facing = context.facing
	return way


## Returns what is drawn in [param clip] if it is a blow on the ground or belongs to one, or null.
func _find_drawing(clip: ActionClip) -> Drawing:
	if clip == null or not clip.uses_legs() or clip.leaves_ground():
		return null
	if clip.kind != ActionClip.Kind.ATTACK and not clip.id in AFTER_BLOWS:
		return null
	if _drawings.has(clip):
		return _drawings[clip]
	var drawing: Drawing = Drawing.new()
	drawing.curve = ActionCurve.new(clip)
	for foot: StringName in [near_foot, far_foot]:
		var spans: PackedVector2Array = []
		var from: float = -1.0
		var last: float = 0.0
		for key: ActionKey in clip.keys:
			var up: float = -(key.near_foot.y if foot == near_foot else key.far_foot.y)
			if up > LIFTED and from < 0.0:
				from = last
			elif up <= LIFTED and from >= 0.0:
				spans.append(Vector2(from, key.time))
				from = -1.0
			last = key.time
		if from >= 0.0:
			spans.append(Vector2(from, clip.length))
		drawing.steps[foot] = spans
	_drawings[clip] = drawing
	return drawing


## Returns whether the feet go where this layer takes them: in a blow on the ground and after it, until
## they are back in the stance or the fighter walks off.
func _leads_feet(context: MotionContext, memory: State) -> bool:
	if not context.input.on_floor:
		return false
	if memory.drawing != null:
		return true
	var clip: ActionClip = memory.clip
	var stays: bool = clip == null or clip.kind == ActionClip.Kind.DEFENSE
	return memory.is_on and stays and context.move_amount < WALKS_OFF


## Starts from where the feet are. One in the air goes on in a step of its own.
func _take_over(memory: State) -> void:
	memory.is_on = true
	memory.flow = 0.0
	for foot: Foot in memory.feet.values():
		if foot.lift > 0.5 or foot.is_drawn():
			_start_step(foot, foot.x, 0.0)


func _start_step(foot: Foot, goal: float, leg: float) -> void:
	var way: float = absf(goal - foot.x) / maxf(leg, 1.0) * 100.0 if leg > 0.0 else 0.0
	foot.done = 0.0
	foot.begun = -1.0
	foot.ends = -1.0
	foot.from = foot.x
	foot.from_lift = foot.lift
	foot.from_pitch = foot.pitch
	foot.goal = goal
	foot.takes = clampf(way * STEP_TIME_PER_WAY, STEP_TIMES.x, STEP_TIMES.y)
	foot.height = clampf(way * HEIGHT_PER_WAY, STEP_HEIGHTS.x, STEP_HEIGHTS.y) * leg / 100.0


func _walk(pose: Pose, context: MotionContext, memory: State, speed: float) -> void:
	var leg: float = context.leg_length
	for name: StringName in [near_foot, far_foot]:
		var foot: Foot = memory.feet[name]
		if _is_kicking(context.action, name):
			var target: Pose.FootTarget = pose.foot_targets[name]
			foot.x = memory.body_x + target.ground_point.x
			foot.lift = target.lift
			foot.pitch = target.pitch
			foot.done = -1.0
			continue
		_begin_drawn_step(memory, foot, name)
		if foot.is_drawn():
			_go_on_as_drawn(pose, context, memory, foot, name, speed)
		elif not foot.is_down():
			_go_on(pose, context, memory, foot, name, speed)
		else:
			foot.lift = 0.0
			_turn(foot, pose.foot_targets[name].pitch, context.delta)
	_choose_step(pose, context, memory, speed)
	# Nothing takes a foot off the ground while the blow lands.
	var slips: float = INF if _is_swinging(memory) else SLIPS * leg / 100.0
	for name: StringName in [near_foot, far_foot]:
		var foot: Foot = memory.feet[name]
		if not foot.is_down() or _is_kicking(context.action, name):
			continue
		var beyond: float = _out_of_reach(pose, context, name, foot.x - memory.body_x, foot)
		var other: Foot = _other(memory, name)
		# As in a run, it does not wait for the other one to land.
		var is_free: bool = other.is_down() or (not other.is_drawn() and other.done > RUNS_ON_FROM)
		if absf(beyond) > slips and is_free:
			var goal: float = _find_goal(pose, context, memory, name, STEP_TIMES.x, speed)
			_start_step(foot, goal, leg)
			foot.takes = STEP_TIMES.x
		else:
			foot.x -= beyond


func _other(memory: State, name: StringName) -> Foot:
	return memory.feet[far_foot if name == near_foot else near_foot]


## Takes a foot into the step that the clip has for it now, if any.
func _begin_drawn_step(memory: State, foot: Foot, name: StringName) -> void:
	if memory.drawing == null or not foot.is_down() or _is_over(memory, memory.time):
		return
	for span: Vector2 in memory.drawing.steps[name]:
		if memory.time >= span.x and memory.time < span.y - SHORTEST_DRAWN:
			foot.done = 0.0
			foot.begun = memory.time
			foot.ends = span.y
			foot.from = foot.x
			foot.from_lift = foot.lift
			foot.goal = foot.x
			return


## A drawn step goes up and forward as it is drawn, but from where the foot was to where it has to be.
func _go_on_as_drawn(
	pose: Pose, context: MotionContext, memory: State, foot: Foot, name: StringName, speed: float
) -> void:
	var channel: int = _channel_of(name)
	var curve: ActionCurve = memory.drawing.curve
	var share: float = inverse_lerp(foot.begun, foot.ends, memory.time)
	if share >= 1.0:
		foot.x = foot.goal
		foot.lift = 0.0
		foot.done = -1.0
		foot.ends = -1.0
		return
	var start: float = curve.sample_channel(channel, foot.begun)
	var whole: float = curve.sample_channel(channel, foot.ends) - start
	var done: float = smoothstep(0.0, 1.0, share)
	if absf(whole) > FOLLOWS_DRAWN:
		var drawn: float = (curve.sample_channel(channel, memory.time) - start) / whole
		done = lerpf(clampf(drawn, 0.0, 1.0), 1.0, smoothstep(0.85, 1.0, share))
	foot.done = maxf(foot.done, done)
	var goal: float = _find_goal(pose, context, memory, name, foot.ends - memory.time, speed)
	foot.goal = goal if share < 0.05 else _follow(foot.goal, goal, GOAL_FOLLOWS, context.delta)
	foot.x = lerpf(foot.from, foot.goal, foot.done)
	var up: float = -curve.sample_channel(channel + 1, memory.time) * context.leg_length / 100.0
	foot.lift = maxf(up, 0.0) + foot.from_lift * pow(1.0 - share, 3.0)
	_turn(foot, pose.foot_targets[name].pitch, context.delta)


## A step of its own: the heel comes up, the foot swings over and lands on the heel.
func _go_on(
	pose: Pose, context: MotionContext, memory: State, foot: Foot, name: StringName, speed: float
) -> void:
	foot.done += context.delta / foot.takes
	if foot.done >= 1.0:
		foot.x = foot.goal
		foot.lift = 0.0
		foot.done = -1.0
		return
	var left: float = (1.0 - foot.done) * foot.takes
	var goal: float = _find_goal(pose, context, memory, name, left, speed)
	foot.goal = _follow(foot.goal, goal, GOAL_FOLLOWS, context.delta)
	# One that is in the air already goes on at its speed.
	var way: float = smoothstep(0.0, 0.94, foot.done)
	if foot.from_lift > 0.5:
		way = 1.0 - pow(1.0 - foot.done, 2.0)
	foot.x = lerpf(foot.from, foot.goal, way)
	foot.lift = sin(foot.done * PI) * foot.height + foot.from_lift * pow(1.0 - foot.done, 2.0)
	var forward: float = signf(foot.goal - foot.from)
	var turn: float = sin(clampf(foot.done * 1.6, 0.0, 1.0) * PI) * PUSHES_OFF
	turn -= sin(clampf(foot.done * 2.0 - 1.0, 0.0, 1.0) * PI) * LANDS_ON_HEEL
	var size: float = minf(foot.height / (STEP_HEIGHTS.y * context.leg_length / 100.0), 1.0)
	turn *= size * (1.0 if forward >= 0.0 else 0.6)
	foot.pitch = turn + foot.from_pitch * pow(1.0 - foot.done, 3.0)


func _turn(foot: Foot, pitch: float, delta: float) -> void:
	foot.pitch = _follow(foot.pitch, pitch, TURNS, delta)


func _follow(from: float, to: float, speed: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-speed * delta))


## Lets one foot on the ground take a step if it is too far from where it belongs.
func _choose_step(pose: Pose, context: MotionContext, memory: State, speed: float) -> void:
	var unit: float = context.leg_length / 100.0
	var most: float = 0.0
	var chosen: StringName = &""
	var goal: float = 0.0
	for name: StringName in [near_foot, far_foot]:
		var foot: Foot = memory.feet[name]
		var other: Foot = _other(memory, name)
		if not foot.is_down() or _is_kicking(context.action, name):
			continue
		if _steps_soon(memory, near_foot) or _steps_soon(memory, far_foot):
			continue
		if not other.is_down() and (other.is_drawn() or other.done < OVERLAPS):
			continue
		var place: float = _find_goal(pose, context, memory, name, STEP_TIMES.x, speed)
		var off: float = absf(place - foot.x) / unit
		if off > _allowed_off(memory) and off > most:
			most = off
			chosen = name
			goal = place
	if chosen != &"":
		_start_step(memory.feet[chosen], goal, context.leg_length)


func _allowed_off(memory: State) -> float:
	if memory.drawing == null or _is_over(memory, memory.time):
		return FAR_OFF_AT_REST
	return FAR_OFF_SWINGING if _is_swinging(memory) else FAR_OFF


func _is_swinging(memory: State) -> bool:
	var clip: ActionClip = memory.clip
	if clip == null or not clip.strikes():
		return false
	return memory.time > clip.strike_from - SWINGS.x and memory.time < clip.strike_to + SWINGS.y


## Returns whether the clip has a step for the foot [param name] in a moment.
func _steps_soon(memory: State, name: StringName) -> bool:
	if memory.drawing == null or _is_over(memory, memory.time):
		return false
	for span: Vector2 in memory.drawing.steps[name]:
		if span.x > memory.time and span.x < memory.time + DRAWN_SOON:
			return true
	return false


## Returns whether the clip is so far at [param time] that the feet go back to the stance.
func _is_over(memory: State, time: float) -> bool:
	var clip: ActionClip = memory.clip
	return time >= (clip.next_from if clip.next_from > 0.0 else clip.lead_out())


## Returns where along the ground the foot [param name] belongs [param later] seconds from now.
func _find_goal(
	pose: Pose, context: MotionContext, memory: State, name: StringName, later: float, speed: float
) -> float:
	var unit: float = context.leg_length / 100.0
	var body_x: float = memory.body_x
	if memory.drawing == null:
		# It stands, or raises its guard.
		return body_x + pose.foot_targets[name].ground_point.x
	var action: ActionPlayer = context.action
	var curve: ActionCurve = memory.drawing.curve
	var then: float = memory.time + later
	var steps_in: float = curve.sample_channel(ActionFrame.TRAVEL_X, then)
	steps_in = (steps_in - curve.sample_channel(ActionFrame.TRAVEL_X, memory.time)) * unit
	if aim_layer != null and aim_layer.room_ahead != INF:
		var scale: float = maxf(absf(context.rig_to_world.get_scale().x), 0.001)
		steps_in = minf(steps_in, maxf(aim_layer.room_ahead / scale, 0.0))
	var runs: float = speed - action.velocity.x
	if absf(runs) < RUNS_FROM * unit:
		runs = 0.0
	body_x += steps_in + runs * (minf(later, LOOKS_AHEAD) + STEPS_AHEAD)
	var stance: float = pose.standing_feet[name].x
	if _is_over(memory, then):
		return body_x + stance
	var ahead: float = curve.sample_channel(_channel_of(name), then)
	ahead -= curve.sample_channel(ActionFrame.TRAVEL_X, then)
	return body_x + stance + ahead * unit


func _channel_of(name: StringName) -> int:
	return ActionFrame.NEAR_FOOT_X if name == near_foot else ActionFrame.FAR_FOOT_X


func _put_feet(pose: Pose, context: MotionContext, memory: State) -> void:
	for name: StringName in [near_foot, far_foot]:
		var foot: Foot = memory.feet[name]
		var target: Pose.FootTarget = pose.foot_targets[name]
		target.ground_point.x = foot.x - memory.body_x + _heel_way(context, name, foot)
		# On its heel, the ankle is higher up.
		var heel: float = context.rig.find_bone(name).tip.length() * HEEL_LENGTH
		target.lift = (foot.lift + maxf(-sin(foot.pitch), 0.0) * heel) * (1.0 - memory.down)
		target.pitch = foot.pitch * (1.0 - memory.down)


## The toes stay where they are when the heel comes up. Returns how far the ankle goes forward then.
func _heel_way(context: MotionContext, name: StringName, foot: Foot) -> float:
	return context.rig.find_bone(name).tip.length() * (1.0 - cos(maxf(foot.pitch, 0.0)))


func _is_at_rest(pose: Pose, context: MotionContext, memory: State) -> bool:
	var most: float = FAR_OFF_AT_REST * context.leg_length / 100.0
	for name: StringName in [near_foot, far_foot]:
		var foot: Foot = memory.feet[name]
		var place: float = memory.body_x + pose.standing_feet[name].x
		if not foot.is_down() or absf(foot.x - place) > most:
			return false
	return true


## Leaves the feet to the other layers. They get there bit by bit.
func _let_go(pose: Pose, memory: State) -> void:
	memory.is_on = false
	memory.flow = 1.0
	for name: StringName in [near_foot, far_foot]:
		var foot: Foot = memory.feet[name]
		foot.done = -1.0
		foot.ends = -1.0
		memory.off[name] = Vector3(foot.x - memory.body_x, foot.lift, foot.pitch) - _spot_of(pose, name)


func _spot_of(pose: Pose, name: StringName) -> Vector3:
	var target: Pose.FootTarget = pose.foot_targets[name]
	return Vector3(target.ground_point.x, target.lift, target.pitch)


func _flow(pose: Pose, context: MotionContext, memory: State) -> void:
	if memory.flow <= 0.0:
		return
	memory.flow = maxf(memory.flow - context.delta / FLOWS, 0.0)
	var left: float = smoothstep(0.0, 1.0, memory.flow)
	for name: StringName in [near_foot, far_foot]:
		var off: Vector3 = memory.off[name] * left
		var target: Pose.FootTarget = pose.foot_targets[name]
		target.ground_point.x += off.x
		target.pitch += off.z
		# A foot with a long way to go steps over there.
		var arc: float = sin(memory.flow * PI) * absf(memory.off[name].x) * HEIGHT_PER_WAY
		target.lift = maxf(target.lift + off.y, minf(arc, STEP_HEIGHTS.y * context.leg_length / 100.0))


## A foot that strikes goes where the blow does.
func _is_kicking(action: ActionPlayer, foot: StringName) -> bool:
	if action.clip == null:
		return false
	var striker: ActionClip.Striker = action.clip.strikes_with
	var is_striker: bool = (
		striker == ActionClip.Striker.NEAR_FOOT and foot == near_foot
		or striker == ActionClip.Striker.FAR_FOOT and foot == far_foot
	)
	return is_striker and action.time <= action.clip.strike_to


## Returns how much too far ahead of the body [param place] is for the leg, below 0 if it is too far behind.
func _out_of_reach(
	pose: Pose, context: MotionContext, name: StringName, place: float, foot: Foot
) -> float:
	var ankle: BoneDefinition = context.rig.find_bone(name)
	var shin: BoneDefinition = context.rig.find_bone(ankle.parent_name)
	if shin == null or shin.is_root():
		return 0.0
	var hip: Vector2 = RigKinematics.bone_transform(context.rig, pose, shin.parent_name).origin
	var toe_room: float = ankle.tip.length() * maxf(sin(foot.pitch), 0.0)
	var down: float = pose.foot_targets[name].ground_point.y - foot.lift - toe_room - hip.y
	var reach: float = (shin.rest_position.length() + ankle.rest_position.length()) * STRETCHES
	if absf(down) >= reach:
		return 0.0
	# Hips that go up in a leap take the foot along instead of pulling it in.
	var most: float = maxf(sqrt(reach * reach - down * down), LEAST_REACH * reach)
	var ahead: float = place + _heel_way(context, name, foot) - hip.x
	return ahead - clampf(ahead, -most, most)
