class_name GuardStance
extends RefCounted
## The three ways to hold a block. Each covers its own part of the body completely and nothing of
## the others: the head, the torso with the arms, or the legs.

enum Id { LOW, MID, HIGH }

const NAMES: Array[String] = ["Low", "Mid", "High"]
const ALL: Array[Id] = [Id.LOW, Id.MID, Id.HIGH]


## Returns the stance for a mouse at [param height], in leg lengths above the feet. Going from
## [param current] to another one takes a little more than reaching the border, so that a mouse
## that rests there does not switch back and forth. -1 for a block that was not up yet.
static func at(height: float, current: int, rules: CombatRules) -> Id:
	var hips: float = rules.stance_borders.x
	var neck: float = rules.stance_borders.y
	if current >= 0:
		hips += rules.stance_slack * (1.0 if current == Id.LOW else -1.0)
		neck += rules.stance_slack * (-1.0 if current == Id.HIGH else 1.0)
	if height < hips:
		return Id.LOW
	return Id.HIGH if height > neck else Id.MID


## Returns the stance that covers [param zone] of a body. An arm is wherever it is held, so for that
## [param height] counts, in leg lengths above the feet.
static func covering(zone: int, height: float, rules: CombatRules) -> Id:
	if BodyZone.is_leg(zone):
		return Id.LOW
	match zone:
		BodyZone.Id.HEAD:
			return Id.HIGH
		BodyZone.Id.TORSO:
			return Id.MID
	return at(height, -1, rules)


## Returns the only stance that stops a heavy attack of [param kind]: high for an overhead and low for
## an underhand, whatever they hit.
static func against(kind: int) -> Id:
	return Id.HIGH if kind == AttackBook.Kind.OVERHEAD else Id.LOW


## Returns how high a thrust at a stance goes at someone who stands, in leg lengths above the feet.
static func thrust_height_of(stance: Id, rules: CombatRules) -> float:
	match stance:
		Id.LOW:
			return rules.thrust_heights.x
		Id.HIGH:
			return rules.thrust_heights.z
	return rules.thrust_heights.y


## Returns how high the hands of a stance are, in leg lengths above the feet.
static func height_of(stance: Id, rules: CombatRules) -> float:
	match stance:
		Id.LOW:
			return rules.low_guard_at
		Id.HIGH:
			return rules.high_guard_at
	return rules.guard_at


## Returns the lower and the upper end of what a stance covers, in leg lengths above the feet.
static func span_of(stance: Id, rules: CombatRules) -> Vector2:
	match stance:
		Id.LOW:
			return Vector2(0.0, rules.stance_borders.x)
		Id.HIGH:
			return Vector2(rules.stance_borders.y, rules.top_at)
	return rules.stance_borders
