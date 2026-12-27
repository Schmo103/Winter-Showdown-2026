class_name CombatRules
extends Resource
## Every number of the fighting: health, armor, limbs, weapons and how blows push.

@export_range(1.0, 1000.0, 1.0) var health: float = 150.0
## No single blow takes more health than this.
@export_range(1.0, 1000.0, 1.0) var strongest_blow: float = 80.0

## How much more health a bigger fighter has, and how much of its speed that costs, for each time
## its size ([BodySize]) is above the average. Smaller ones have less and are faster.
@export_range(0.0, 2.0, 0.05) var size_health: float = 0.8
@export_range(0.0, 2.0, 0.05) var size_burden: float = 0.6
## Bodies are small below the first size, medium up to the second one, then large, and huge from the
## third one on.
@export var size_borders: Vector3 = Vector3(0.94, 1.06, 1.2)
## Share of its speed that a huge fighter loses on top of that.
@export_range(0.0, 1.0, 0.01) var huge_burden: float = 0.1

@export_group("Blows")
## Speed of the weapon where it lands, in pixels per second, at which it does the damage listed.
@export_range(50.0, 5000.0, 10.0, "suffix:px/s") var reference_speed: float = 1400.0
## How much speed matters. 1 is in step with the speed, 2 with its square, as energy is.
@export_range(0.0, 3.0, 0.05) var speed_power: float = 1.2
## The least and the most that speed changes the damage.
@export var speed_limits: Vector2 = Vector2(0.7, 1.3)
## Damage of each weapon, by the file name of its WeaponStyle.
@export var weapons: Dictionary[StringName, WeaponDamage] = {}
## The thrust, overhead, underhand and guards of each weapon.
@export var attacks: AttackBook
## Fists, feet, shields and weapons that are not listed.
@export var unarmed: WeaponDamage
## Share of the damage that health loses, for each [enum BodyZone.Id].
@export var health_shares: PackedFloat32Array = [1.7, 1.0, 0.6, 0.6, 0.5, 0.5, 0.75, 0.75, 0.6, 0.6]

## Share of its damage that a weapon does below [member AttackSet.sharp_from].
@export_range(0.0, 1.0, 0.01) var haft_damage: float = 0.35

@export_group("Keeping apart")
## Opponents can't get closer to each other than this, from middle to middle, in character pixels.
## Only a roll or a dash goes through, or a jump over them.
@export_range(0.0, 100.0, 1.0) var fighting_gap: float = 60.0

@export_group("Locking on")
## A player who faces an opponent this near is locked on to them, see [LockOn], and until they are this
## far apart, in pixels.
@export_range(0.0, 1000.0, 5.0, "suffix:px") var locks_at: float = 130.0
@export_range(0.0, 1000.0, 5.0, "suffix:px") var lock_ends_at: float = 240.0

@export_group("Being hit")
## How long a fighter who is hit can do nothing. It breaks off the blow they were striking.
@export_range(0.0, 1.0, 0.01, "suffix:s") var flinch_time: float = 0.2
## Speed that a blow gives whoever it hits at least, so that nobody can stay in their face. Each weapon has
## its own share of it, [member WeaponDamage.knockback].
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var hit_push: float = 300.0
## How long after a light and after a heavy blow that landed the attacker can do nothing. Whoever was
## hit gets to act before the next one can land.
@export var landed_time: Vector2 = Vector2(0.42, 0.62)
## What a stab and a heavy blow do to that.
@export_range(0.1, 2.0, 0.05) var stab_knockback: float = 0.85
@export_range(0.1, 2.0, 0.05) var heavy_knockback: float = 1.15
@export_group("Combos")
## How long after a blow of a combo is over the button for the next one still counts. It counts from the start
## of that blow.
@export_range(0.0, 1.0, 0.01, "suffix:s") var combo_patience: float = 0.3
## How long after a block the next step of a combo that begins with one can follow.
@export_range(0.0, 2.0, 0.01, "suffix:s") var combo_answer_time: float = 0.45
## Below this share of their health a fighter counts as badly hurt, see [ComboSituation].
@export_range(0.0, 1.0, 0.01) var hurt_below: float = 0.5
## The least and the most that a blow of a combo throws whoever it hits back, in pixels. In between it is as
## far as the next one needs, see [method Combo.find_next_spot].
@export var combo_push: Vector2 = Vector2(5.0, 130.0)
@export_group("Ways to strike")
## The mouse only says which way and how high a blow goes, and [AutoRange] finds how far. Off, a blow
## lands right where the mouse is.
@export var auto_range: bool = true
## How high a low, a middle and a high thrust go, in leg lengths above the feet of the opponent. The
## mouse only picks one of them, with the borders of the stances. Needs [member auto_range].
@export var thrust_heights: Vector3 = Vector3(0.45, 1.2, 1.7)
## A fighter whose head is lower than this ducks under high thrusts, in leg lengths above the feet.
@export var ducked_below: float = 1.4
## What each kind of blow does to the damage: a thrust, an overhead, an underhand and a kick.
@export var kind_damage: Vector4 = Vector4(1.05, 1.3, 1.5, 0.45)
## What they do to how fast armor and shields wear down.
@export var kind_wear: Vector4 = Vector4(0.7, 1.7, 1.4, 0.5)
## What they do to the share that armor stops. Below 1, more gets through.
@export var kind_stopped: Vector4 = Vector4(0.72, 0.9, 1.0, 1.0)
## What they do to how hard whoever is hit is pushed.
@export var kind_push: Vector4 = Vector4(0.8, 2.0, 2.0, 1.0)
@export_group("Blocking and parrying")
## Heights of the hips and the neck, in leg lengths. A mouse below the hips blocks low, above the
## neck high, and between them in the middle.
@export var stance_borders: Vector2 = Vector2(0.95, 1.52)
## How far past a border the mouse has to go to change a block that is up, in leg lengths.
@export_range(0.0, 1.0, 0.01) var stance_slack: float = 0.09
## Height of the top of the head, in leg lengths. Only for show.
@export var top_at: float = 2.1
## How fast the hands go from one stance to another, and to meet a blow.
@export_range(0.0, 5000.0, 10.0, "suffix:px/s") var guard_speed: float = 650.0
## Heights, in leg lengths, at which a guard is held low, the usual way, and over the head.
@export var low_guard_at: float = 0.45
@export var guard_at: float = 1.25
@export var high_guard_at: float = 1.85
## How soon before a blow lands a block has to be raised, or brought to the right stance, to parry it.
@export_range(0.0, 1.0, 0.005, "suffix:s") var parry_window: float = 0.15
## A block raised sooner than this after the last one cannot parry.
@export_range(0.0, 3.0, 0.05, "suffix:s") var parry_rest: float = 0.6
## How long a fighter whose blow was parried reels and can do nothing, and how they do that. If whoever
## parried hits them meanwhile, they fall.
@export_range(0.0, 3.0, 0.05, "suffix:s") var parried_time: float = 1.5
@export var parried_clip: ActionClip = preload("res://combat/moves/parried.tres")
## Stamina it costs to be parried.
@export_range(0.0, 200.0, 1.0) var parried_cost: float = 36.0
## Stamina that it gives whoever parried.
@export_range(0.0, 200.0, 1.0) var parry_breath: float = 40.0
## How fast the weapon flies back from a parry, as a share of how fast it came.
@export_range(0.0, 2.0, 0.01) var parry_bounce: float = 1.0
## How long both are held still at the moment of a parry.
@export_range(0.0, 0.5, 0.005, "suffix:s") var parry_pause: float = 0.2
## How long a fighter whose guard was kicked open can do nothing.
@export_range(0.0, 3.0, 0.05, "suffix:s") var broken_time: float = 1.05
@export_range(0.0, 200.0, 1.0) var broken_cost: float = 22.0
## Speed that the kick gives a fighter whose guard it breaks.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var broken_push: float = 310.0
## How long a hit in the back makes someone stumble.
@export_range(0.0, 3.0, 0.05, "suffix:s") var stumble_time: float = 0.9
## How long a kick that is not blocked stuns, and how long after that no kick stuns again.
@export_range(0.0, 3.0, 0.05, "suffix:s") var stun_time: float = 1.05
@export_range(0.0, 3.0, 0.05, "suffix:s") var steady_time: float = 0.8
## Whoever is kicked can kick back from when to when after it, in seconds. They have one try.
@export var kick_back_window: Vector2 = Vector2(0.1, 0.32)
## Speed that a kick gives whoever it hits without a block.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var kick_push: float = 340.0
## How far a kick steps forward, in character pixels.
@export_range(0.0, 100.0, 1.0) var kick_step: float = 70.0
## The furthest that someone who kicks back steps to get to who kicked them.
@export_range(0.0, 200.0, 1.0) var kick_back_step: float = 160.0
@export_group("Open for a counter")
## How long after a light and after a heavy blow that touched nothing the fighter can do nothing. The
## end of the blow plays on meanwhile.
@export var missed_time: Vector2 = Vector2(0.83, 0.87)
## How soon after such a miss a block can come up already, or once the blow has played to its end if that is
## sooner. After a blow that landed it can as soon as the weapon has swung out.
@export var missed_guard_time: Vector2 = Vector2(0.4, 0.55)
## The same after a blow that was blocked, and how much of that the weapon flies back. It is long enough for a
## light blow of whoever blocked it. If they strike a heavy one instead, whoever was blocked can act again
## [member heavy_warning] before that lands. Only a parry earns a heavy blow.
@export var blocked_time: Vector2 = Vector2(1.05, 1.1)
@export_range(0.0, 1.0, 0.01, "suffix:s") var heavy_warning: float = 0.3
## How they stand meanwhile, once the weapon has flown back, so that it shows.
@export var blocked_clip: ActionClip = preload("res://combat/moves/blocked.tres")
@export_range(0.0, 1.0, 0.01, "suffix:s") var blocked_flight: float = 0.3
@export_group("Knocking down")
## How much harder the last blow of a full combo hits. It also knocks down. Nothing else makes a blow hit
## harder.
@export_range(1.0, 5.0, 0.05) var finisher_damage: float = 1.5
## The share of its damage that a finisher does which came although the steps before it hit nobody.
@export_range(0.1, 1.0, 0.05) var free_finisher_damage: float = 0.6
## The same for one that follows a block which was no parry. It hurts about as much as a light blow.
@export_range(0.1, 1.0, 0.05) var blocked_finisher_damage: float = 0.55
## Speed that it gives whoever is knocked down.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var knockdown_push: float = 190.0
## How long they lie there, and how many times faster than drawn they get up.
@export_range(0.0, 5.0, 0.01, "suffix:s") var lying_time: float = 0.08
@export_range(0.5, 5.0, 0.05) var get_up_speed: float = 2.2
## How long before they stand they can already roll away, block or strike.
@export_range(0.0, 1.0, 0.01, "suffix:s") var breaks_off: float = 0.2
@export_group("Losing limbs")
## Cutting damage a zone takes before it comes off, for each [enum BodyZone.Id]. 0 never does.
@export var limb_strengths: PackedFloat32Array = [
	42.0, 0.0, 38.0, 38.0, 32.0, 32.0, 56.0, 56.0, 44.0, 44.0
]
## Share of that which is enough for the blow that kills.
@export_range(0.0, 1.0, 0.01) var killing_share: float = 0.6
## Only a cut at least this heavy takes a limb off.
@export_range(0.0, 200.0, 0.5) var severing_cut: float = 13.0

@export_group("Armor")
## How much damage a piece of each material takes before it breaks. By palette slot: whatever a
## character has drawn in these colors is armor.
@export var materials: Dictionary[StringName, float] = {
	&"steel": 17.0, &"brass": 15.5, &"iron": 14.0, &"bone": 12.0, &"wood": 12.0, &"leather": 6.5
}
## Share of its speed that a fighter loses who wears steel from head to foot. Less armor, and
## lighter one, slows down less, and what has broken off no longer does.
@export_range(0.0, 1.0, 0.01) var armor_burden: float = 0.36
## Share of a cut, a stab and a blunt blow that whole armor stops.
@export var stops: Vector3 = Vector3(0.9, 0.45, 0.6)
## How much a cut, a stab and a blunt blow wear down the armor or the shield that they land on.
@export var wears: Vector3 = Vector3(0.75, 0.8, 1.6)
## How much damage a shield takes in blocks before it breaks. Its owner blocks with the weapon from then on.
@export_range(1.0, 500.0, 1.0) var shield_strength: float = 180.0

@export_group("Bleeding")
## Health lost per second for each point of cut and of stab damage, right after the wound. Blunt blows don't
## bleed.
@export var bleeding: Vector2 = Vector2(0.075, 0.035)
## Share of the bleeding that is left after a second.
@export_range(0.0, 1.0, 0.01) var bleeding_kept: float = 0.62
## Added when a limb comes off.
@export_range(0.0, 100.0, 0.5) var stump_bleeding: float = 6.0

@export_group("Pushing")
## Speed that a weapon of weight 1 at the reference speed gives a fighter it hits.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var push: float = 150.0
## No push is stronger than this.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var strongest_push: float = 430.0
## How much of the push of an overhead or an underhand goes sideways at least, however steep it is.
@export_range(0.0, 1.0, 0.01) var heavy_sideways: float = 0.85
## A push at least this strong makes the fighter stagger.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var stagger_push: float = 270.0
## How fast a push wears off.
@export_range(0.0, 10000.0, 10.0, "suffix:px/s²") var push_friction: float = 900.0
## How long both fighters are held still when a blow lands.
@export_range(0.0, 0.5, 0.005, "suffix:s") var hit_pause: float = 0.06
## Share of the push that gets through a guard.
@export_range(0.0, 1.0, 0.01) var guarded_push: float = 0.4
## Stamina a guard costs for each point of damage it stops.
@export_range(0.0, 5.0, 0.05) var guard_cost: float = 0.4
## Stamina that a block which stops a blow gives back, and what it costs whoever struck it. Throwing
## blows at a block tires the attacker and not the blocker.
@export_range(0.0, 200.0, 1.0) var block_breath: float = 20.0
@export_range(0.0, 200.0, 1.0) var blocked_cost: float = 12.0

## Share of a blow that gets through the block of someone out of breath. It never kills. The speed that
## it gives them at least.
@export_range(0.0, 1.0, 0.01) var tired_block_damage: float = 0.35
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var tired_block_push: float = 280.0

@export_group("Clashing")
## Two blows of the same kind clash if the later one strikes within this time of the other one.
@export_range(0.0, 0.5, 0.005, "suffix:s") var clash_window: float = 0.1
## Speed that it gives both fighters, away from each other.
@export_range(0.0, 2000.0, 5.0, "suffix:px/s") var clash_push: float = 205.0
## How long both are held still, how long their weapons fly back, and when both can act again.
@export_range(0.0, 0.5, 0.005, "suffix:s") var clash_pause: float = 0.1
@export_range(0.0, 1.0, 0.01, "suffix:s") var clash_flight: float = 0.16
@export_range(0.0, 2.0, 0.01, "suffix:s") var clash_time: float = 0.34
## How fast the weapons turn away from each other, in radians per second.
@export_range(0.0, 24.0, 0.5) var clash_turn: float = 11.0

@export_group("Bouncing off")
## How fast a weapon comes back from what it hits head-on, as a share of how fast it came.
@export_range(0.0, 1.0, 0.01) var shield_bounce: float = 0.65
@export_range(0.0, 1.0, 0.01) var weapon_bounce: float = 0.7
@export_range(0.0, 1.0, 0.01) var armor_bounce: float = 0.5
@export_range(0.0, 1.0, 0.01) var stone_bounce: float = 0.45
## The same for something blunt that is pushed into a body.
@export_range(0.0, 1.0, 0.01) var body_bounce: float = 0.2
## A blow that goes less straight into the surface than this glances off and goes on. 0 is
## along it, 1 is head-on.
@export_range(0.0, 1.0, 0.01) var glance_below: float = 0.34
## Armor has to stop at least this share of a blow to stop the weapon too.
@export_range(0.0, 1.0, 0.01) var armor_holds: float = 0.45
## How much later than usual the next blow can come after a light and after a hard bounce.
@export var opening: Vector2 = Vector2(0.03, 0.12)
## How long the weapon flies back freely after a light and after a hard bounce, in seconds.
@export var flight: Vector2 = Vector2(0.07, 0.17)
## Speed that a bounce gives the attacker's body, as a share of the push of the blow.
@export_range(0.0, 1.0, 0.01) var push_back: float = 0.35
## Slowest hit on walls and ground that counts.
@export_range(0.0, 5000.0, 10.0, "suffix:px/s") var stone_speed: float = 450.0
@export_group("Going through")
## Share of its speed a blade and a blunt weapon lose in flesh, and for how long.
@export_range(0.0, 1.0, 0.01) var blade_drag: float = 0.45
@export_range(0.0, 1.0, 0.01) var blunt_drag: float = 0.75
@export_range(0.0, 0.5, 0.005, "suffix:s") var drag_time: float = 0.07

func damage_of(definition: CharacterDefinition, clip: ActionClip) -> WeaponDamage:
	var style: WeaponStyle = definition.weapon
	if style == null or clip.moves_shield or clip.strikes_with != ActionClip.Striker.WEAPON:
		return unarmed
	return weapons.get(WeaponShape.name_of(definition), unarmed)


## Returns what [param speed] does to the damage.
func speed_share(speed: float) -> float:
	var share: float = pow(speed / reference_speed, speed_power)
	return clampf(share, speed_limits.x, speed_limits.y)


## Returns the health of an unhurt fighter of [param size], see [BodySize].
func health_for(size: float) -> float:
	return health * (1.0 + (size - 1.0) * size_health)


## Returns the share of its speed that a fighter of [param size] loses when its armor weighs [param weight],
## where a whole suit of steel weighs 1. Below 0 for a small one without armor.
func burden_for(size: float, weight: float) -> float:
	var kept: float = (1.0 - weight * armor_burden) * (1.0 - (size - 1.0) * size_burden)
	return 1.0 - (kept * (1.0 - huge_burden) if is_huge(size) else kept)


func is_huge(size: float) -> bool:
	return size >= size_borders.z
