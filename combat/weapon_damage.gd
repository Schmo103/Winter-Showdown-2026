class_name WeaponDamage
extends Resource
## What a weapon does to whatever it hits, at the speed [member CombatRules.reference_speed].
## Slower blows do less and faster ones more.

## Damage of the edge, when it moves across its own length. Cuts bleed the most and take limbs off, but armor
## holds them off well.
@export_range(0.0, 200.0, 0.5) var cut: float = 20.0
## Damage of the point, when it moves along its own length. Gets through armor best, but shoves the least.
@export_range(0.0, 200.0, 0.5) var stab: float = 18.0
## Damage of the weight behind it. It breaks armor the fastest and does not bleed.
@export_range(0.0, 200.0, 0.5) var blunt: float = 4.0
## How hard it shoves.
@export_range(0.0, 10.0, 0.05) var weight: float = 1.0
## How far a single blow throws whoever it hits back, compared to others. Within a combo they land where the
## next blow meets them instead.
@export_range(0.1, 3.0, 0.05) var knockback: float = 1.0
