class_name WeaponCombo
extends Resource
## One of the combos of a weapon, see [Combo].

## The steps, first to last, by [enum AttackBook.Kind]: 0 for a light blow, 1 for the heavy one up, 2 for the heavy
## one down and 3 for a kick. 4 is a block that stops something, which can only be the first step.
@export var buttons: PackedInt32Array = []
## What the last one does. Empty strikes the usual blow of that button.
@export var finisher: Finisher
## When that comes. At any other moment the last button strikes the usual blow.
@export var situation: ComboSituation.Id = ComboSituation.Id.ANY
