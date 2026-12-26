class_name SkeletonKind
extends RefCounted
## The skeletons of [SuddenDeath], from slow ones that only know a blow or two to kings who fight like a good
## player. Every number of how hard they are is here.

const LOOKS: String = "res://sudden_death/looks/%s.tres"
const RISEN: Array[String] = ["risen_sword", "risen_axe"]
const GUARDS: Array[String] = ["guard_mace", "guard_spear"]
const KINGS: Array[String] = ["king_greatsword", "king_scythe"]
## The stages in which guards and kings come for the first time, and how likely each is from then on.
const FIRST_GUARDS: int = 1
const FIRST_KINGS: int = 3
const GUARD_SHARE: Vector2 = Vector2(0.5, 0.25)
const KING_SHARE: Vector2 = Vector2(0.35, 0.15)
## What every stage adds to health and damage, as a share. The damage has no end, so no round goes on forever.
const HEALTH_PER_STAGE: float = 0.06
const DAMAGE_PER_STAGE: float = 0.1
## What every stage takes off their reaction time and the pause between their blows, up to the last share.
const QUICKER_PER_STAGE: float = 0.06
const QUICKEST: float = 0.55
const SKILL_PER_STAGE: float = 0.05


## Returns who comes next in [param stage], counted from 0.
static func pick(stage: int) -> EnemyKind:
	var kind: EnemyKind = null
	if stage >= FIRST_KINGS and randf() < KING_SHARE.x + KING_SHARE.y * (stage - FIRST_KINGS):
		kind = king()
	elif stage >= FIRST_GUARDS and randf() < GUARD_SHARE.x + GUARD_SHARE.y * (stage - FIRST_GUARDS):
		kind = guard()
	else:
		kind = risen()
	_train(kind, stage)
	return kind


static func risen() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Risen"
	kind.looks = _paths(RISEN)
	kind.health = 45.0
	kind.damage = 0.45
	kind.speed = 0.72
	kind.toughness = 0.55
	kind.skill = 0.2
	kind.reaction_time = 0.34
	kind.attack_pause = Vector2(1.0, 2.1)
	kind.answers = 0.2
	kind.mobility = 0.05
	return kind


static func guard() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Bone guard"
	kind.looks = _paths(GUARDS)
	kind.health = 75.0
	kind.damage = 0.6
	kind.speed = 0.92
	kind.toughness = 1.1
	kind.skill = 0.5
	kind.reaction_time = 0.21
	kind.attack_pause = Vector2(0.7, 1.5)
	kind.answers = 0.65
	kind.mobility = 0.35
	return kind


static func king() -> EnemyKind:
	var kind: EnemyKind = EnemyKind.new()
	kind.label = "Bone king"
	kind.looks = _paths(KINGS)
	kind.health = 150.0
	kind.damage = 0.85
	kind.speed = 0.96
	kind.size = 1.14
	kind.toughness = 3.0
	kind.skill = 0.85
	kind.reaction_time = 0.14
	kind.attack_pause = Vector2(0.45, 1.1)
	kind.answers = 0.8
	kind.mobility = 0.5
	kind.is_boss = true
	return kind


static func _train(kind: EnemyKind, stage: int) -> void:
	kind.strengthen(1.0 + HEALTH_PER_STAGE * stage, 1.0 + DAMAGE_PER_STAGE * stage)
	var pace: float = maxf(1.0 - QUICKER_PER_STAGE * stage, QUICKEST)
	kind.reaction_time *= pace
	kind.attack_pause *= pace
	kind.skill = minf(kind.skill + SKILL_PER_STAGE * stage, 1.0)


static func _paths(names: Array[String]) -> Array[String]:
	var paths: Array[String] = []
	for look: String in names:
		paths.append(LOOKS % look)
	return paths
