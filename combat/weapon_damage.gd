class_name WeaponDamage
extends Resource
## What a weapon does to whatever it hits, at the speed [member CombatRules.reference_speed].
## Slower blows do less and faster ones more.

## Damage of the edge, when it moves across its own length. Cuts take limbs off.
@export_range(0.0, 200.0, 0.5) var cut: float = 20.0
## Damage of the point, when it moves along its own length. Gets through armor best.
@export_range(0.0, 200.0, 0.5) var stab: float = 18.0
## Damage of the weight behind it. Half of it goes through armor, which it wears down.
@export_range(0.0, 200.0, 0.5) var blunt: float = 4.0
## How hard it shoves.
@export_range(0.0, 10.0, 0.05) var weight: float = 1.0
