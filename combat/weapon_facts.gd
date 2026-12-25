class_name WeaponFacts
extends RefCounted
## What a player wants to know about a weapon before they pick it, worked out from the numbers that the
## fight itself uses ([CombatRules] and [AttackBook]). So it is right again after any of them changes.
##
## It is about the drawn blows, on a body of average size without armor.

enum Type { SLASH, PIERCE, BLUNT }

const TYPE_NAMES: PackedStringArray = ["Slash", "Pierce", "Blunt"]
## What each type is good and bad at.
const TYPE_TRAITS: PackedStringArray = [
	"Bleeds and cuts off limbs", "Gets through armor", "Breaks armor and shields"
]
## The same for a weapon with two types.
const SHORT_TRAITS: PackedStringArray = ["cuts off limbs", "gets through armor", "breaks armor"]
const BARE_HANDS: String = "Bare hands"
## What the kinds of the blows in a combo are called, by [enum AttackBook.Kind].
const KIND_NAMES: PackedStringArray = ["light", "heavy up", "heavy down"]
## A weapon has a second type if that does at least this share of what the first one does.
const SECOND_TYPE: float = 0.75

var name: String = ""
## One type, or two for a weapon that is about as much of both. The stronger one comes first.
var types: Array[Type] = []
## From the middle of one fighter to the middle of the other, in pixels, the mean of all blows.
var reach: float = 0.0
## The least and the most health that a light and a heavy blow take, depending on where they go.
var light_damage: Vector2 = Vector2.ZERO
var heavy_damage: Vector2 = Vector2.ZERO
## Seconds from the button until a light and until a heavy blow lands.
var light_time: float = 0.0
var heavy_time: float = 0.0
## How far it throws whoever it hits, compared to others.
var knockback: float = 0.0
## The [enum AttackBook.Kind] of each blow of the combo.
var combo: PackedInt32Array = []


## Returns the facts about the weapon of [param definition], or null if it has no drawn blows.
static func read(rules: CombatRules, definition: CharacterDefinition) -> WeaponFacts:
	var damage: WeaponDamage = rules.unarmed
	var title: String = BARE_HANDS
	if definition.weapon != null:
		var id: StringName = WeaponShape.name_of(definition)
		damage = rules.weapons.get(id, rules.unarmed)
		title = String(id).capitalize()
	return _work_out(rules, rules.attacks.find_set(definition), damage, title)


## Returns the facts about every weapon there is, and bare hands. They tell how good a number is.
static func read_all(rules: CombatRules) -> Array[WeaponFacts]:
	var all: Array[WeaponFacts] = []
	for id: StringName in rules.attacks.weapons:
		var damage: WeaponDamage = rules.weapons.get(id, rules.unarmed)
		all.append(_work_out(rules, rules.attacks.weapons[id], damage, String(id).capitalize()))
	all.append(_work_out(rules, rules.attacks.bare_hands, rules.unarmed, BARE_HANDS))
	return all.filter(func(facts: WeaponFacts) -> bool: return facts != null)


## Returns the names of the types, such as "Slash" or "Slash, blunt".
func describe_types() -> String:
	var names: PackedStringArray = []
	for type: Type in types:
		names.append(TYPE_NAMES[type] if names.is_empty() else TYPE_NAMES[type].to_lower())
	return ", ".join(names)


func describe_trait() -> String:
	if types.size() == 1:
		return TYPE_TRAITS[types[0]]
	var traits: PackedStringArray = []
	for type: Type in types:
		traits.append(SHORT_TRAITS[type])
	var line: String = " and ".join(traits)
	return line.left(1).to_upper() + line.substr(1)


## Returns the combo in words, such as "light, light, heavy up".
func describe_combo() -> String:
	var names: PackedStringArray = []
	for kind: int in combo:
		names.append(KIND_NAMES[kind])
	return ", ".join(names)


static func _work_out(
	rules: CombatRules, known: AttackSet, damage: WeaponDamage, title: String
) -> WeaponFacts:
	if known == null or known.lights.is_empty():
		return null
	var facts: WeaponFacts = WeaponFacts.new()
	facts.name = title
	facts.knockback = damage.knockback
	facts.combo = known.combo
	var shares: PackedFloat32Array = rules.health_shares
	var head: float = shares[BodyZone.Id.HEAD]
	var leg: float = shares[BodyZone.Id.NEAR_SHIN]
	# The light ones go for the legs, the torso and the head, see [member AttackSet.lights].
	var light_shares: PackedFloat32Array = [leg, shares[BodyZone.Id.TORSO], head]
	var lights: PackedFloat32Array = []
	var reaches: float = known.heavy_up.reach + known.heavy_down.reach
	var sums: PackedFloat32Array = [0.0, 0.0, 0.0]
	for index: int in known.lights.size():
		var blow: DrawnBlow = known.lights[index]
		lights.append(
			_hurt(rules, known, damage, blow, AttackBook.Kind.THRUST, light_shares[index], sums)
		)
		reaches += blow.reach
		facts.light_time += blow.lands_at / known.lights.size()
	facts.light_damage = Vector2(Array(lights).min(), Array(lights).max())
	var up: float = _hurt(
		rules, known, damage, known.heavy_up, AttackBook.Kind.OVERHEAD, head, sums
	)
	var down: float = _hurt(
		rules, known, damage, known.heavy_down, AttackBook.Kind.UNDERHAND, leg, sums
	)
	facts.heavy_damage = Vector2(minf(up, down), maxf(up, down))
	facts.heavy_time = (known.heavy_up.lands_at + known.heavy_down.lands_at) * 0.5
	facts.reach = reaches / (known.lights.size() + 2)
	facts._find_types(sums)
	return facts


## Returns how much health [param blow] takes where [param share] of the damage counts, the same way as
## [BlowFinder] and [Vitals] do. Adds what each type does of it to [param sums].
static func _hurt(
	rules: CombatRules,
	known: AttackSet,
	damage: WeaponDamage,
	blow: DrawnBlow,
	kind: AttackBook.Kind,
	share: float,
	sums: PackedFloat32Array
) -> float:
	var power: float = rules.kind_damage[kind] * known.power * blow.power * share
	var pointed: float = damage.stab if blow.stabs else 0.0
	var edged: float = 0.0 if blow.stabs else damage.cut
	sums[Type.SLASH] += edged * power
	sums[Type.PIERCE] += pointed * power
	sums[Type.BLUNT] += damage.blunt * power
	return minf((edged + pointed + damage.blunt) * power, rules.strongest_blow)


func _find_types(sums: PackedFloat32Array) -> void:
	var most: float = maxf(Array(sums).max(), 0.001)
	for type: int in sums.size():
		if sums[type] >= most * SECOND_TYPE:
			types.append(type as Type)
	types.sort_custom(func(one: Type, other: Type) -> bool: return sums[one] > sums[other])
