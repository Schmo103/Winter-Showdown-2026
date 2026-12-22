# Combat

Open `combat/combat_demo.tscn` and press F6. It is the single player demo with a dummy to kill. H puts the dummy back whole, J makes it stand, guard or fight back, K gives it the next character's look, and L gives it a shield or takes that away.

## Three attacks

Every weapon has a slash (left click), an overhead (scroll up or R) and a thrust (scroll down or V), and all of them go toward the mouse. On a gamepad they are X, Y and the left trigger. One flick of the wheel is one attack.

- A **slash** is quick, costs little stamina and sweeps through a wide arc.
- An **overhead** takes longer to raise and costs twice the stamina. It does more damage, pushes harder and breaks armor and shields about twice as fast.
- A **thrust** reaches furthest in a straight line and gets more of its damage through armor.

Pressing the same button again during a blow goes on to the next blow in its list, for weapons that have more than one. Which clips a weapon uses is in `attack_book.tres`. Weapons without a thrust of their own borrow one from another weapon. A flail has no point, so it whirls instead. What each kind does is under "Three attacks" in `combat_rules.gd`, and its stamina in `fighting_stamina.tres`.

## How a blow works

`BlowFinder` follows the weapon through everything it passed since the last tick and compares it with the bones of every `FighterBody`. It uses no physics shapes. Of the body parts the weapon touches, the one nearest to the line from the shoulder to the mouse takes the blow.

Damage is the weapon's `cut`, `stab` and `blunt`, scaled by how fast the weapon went at the spot where it landed, less the speed of whoever it hit. The tip of a full swing hurts most. An edge that moves across its length cuts, a point that moves along its length stabs.

`Vitals` then works out what that does:

- **Armor** is read from the drawing: whatever is drawn in steel, iron, brass, bone, wood or leather protects the part it is on. A blow that lands in a gap ignores it. Armor stops most of a cut, less of a stab and half of a blunt blow, and wears down. It cracks at half its strength and falls off when it is used up.
- **Limbs** come off after enough cutting in one place, if the last cut is heavy enough. Without the weapon arm there are no weapon attacks. Losing the head or a leg kills.
- **Bleeding** takes health for a few seconds after a wound.
- **Guards** stop blows from the front, except to the shins. A shield breaks after a while.

## What the weapon does when it hits

`BlowFinder` also looks for hard things in the weapon's way: a shield, wherever it is held and even without guarding, a weapon that guards or strikes, and solid ground and walls (not one-way platforms, and not towers that are only for climbing). `WeaponRecoil` then turns the speed of the weapon, the spot it hit and the way that surface faces into a bounce, and `RecoilLayer` shows it.

- A shield, a guard, whole armor and stone throw the weapon back the way it came, harder the faster and the more head-on it hit. The attacker cannot strike or guard until a moment after that.
- A blow along a surface glances off and goes on.
- If both fighters strike and the weapons meet, both bounce.
- Flesh, and armor or a shield that breaks, only slow the weapon down.

None of this knows what swings the weapon. It gets the weapon's place now and a tick ago.

Every number is in `combat_rules.tres` and, with its default, in `combat_rules.gd`.

## Giving it to a fighter

Under the `CharacterBody2D`: a `DamageableCharacter` instead of a `ProceduralCharacter2D`, a `FighterBody` and a `BlowFinder`. `dummy/dummy.tscn` has all three. Put one `Splatter` in the level for blood and sparks.

## For online play

`Vitals` is plain numbers that change only in `take`, `block` and `step`, and `WeaponRecoil` is the same with `strike`, `jolt`, `slow` and `step`, so a rollback can store and restore them. Hits depend on the pose, so they need the same pose on both sides. Marks, blood, loose pieces and the limp body are only for show.

`BlowFinder` and `FighterBody` still run in `_physics_process`, so they have to be called from the rollback tick instead.

## When the addon is updated

`damageable_character.gd` and `loose_piece.gd` use private members of the addon's character and part renderers, because it has no way to repaint or hide one part. Check those two first. The addon itself is unchanged.
