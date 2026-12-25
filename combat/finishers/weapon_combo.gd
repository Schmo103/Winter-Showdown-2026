class_name WeaponCombo
extends Resource
## One of the combos of a weapon, see [Combo].

## The buttons, first to last: 0 for a light blow, 1 for the heavy one up and 2 for the heavy one down.
@export var buttons: PackedInt32Array = []
## What the last one does. Empty strikes the usual blow of that button.
@export var finisher: Finisher
