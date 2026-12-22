# Combat

Open `combat/combat_demo.tscn` and press F6. It is the single player demo with a dummy to fight. H puts the dummy back whole, J makes it stand, attack or defend itself, K gives it the next character's look, and L gives it a shield or takes that away.

## Attacks

The button picks the blow and the mouse says where it lands.

| | Mouse and keyboard | Gamepad |
|---|---|---|
| Thrust | left click | X |
| Overhead, comes down | scroll up or R | Y |
| Underhand, comes up | scroll down or V | left trigger |
| Kick | F | right stick pressed |

One flick of the wheel is one attack. A button pressed during a blow counts as soon as that is over.

A blow goes to where the mouse was when it started. `AimLayer` brings the weapon there without delay and lets the fighter step in only as far as needed. The mouse is a dot where a blow reaches and a ring where it is too far away (`ReachCursor`).

- A thrust goes straight to any part of the body.
- An overhead comes from above. It suits the head and the shoulders. Aimed at the legs of someone who stands up, it meets what is over them.
- An underhand comes from below. It suits the legs and the belly.

How long each kind takes to start and to end is in `attack_book.tres` (`start_times`, `end_times`), the same for every character. Heavy weapons take up to a quarter longer (`heft`).

An overhead takes longer, costs twice the stamina, and is hard on armor and shields. A thrust gets more of its damage through armor. Which clips a weapon uses is in `attack_book.tres`; one that lacks a blow borrows it from another weapon. The poses made for this are in `moves/`.

## Blocks, parries and kicks

- **Block**: hold right click. The height of the mouse picks one of three stances, and nothing in between: high covers the head, mid the torso and low the legs. An arm belongs to the stance at whose height it is held. The right stance stops every blow at its part, with a weapon as well as with a shield, and the wrong one stops none. The bright bar in front of a fighter shows which part is covered. A weapon that bounces off comes back a little later. `GuardStance` has the rules, `stance_borders` and `stance_slack` where the stances change.
- **Parry**: raise the block, or bring it to the right stance, just before the blow lands (`parry_window`). The attacker staggers long enough to be hit for free. Holding the block never parries, and raising it again within `parry_rest` doesn't either.
- **Kick**: opens any block for a moment. Someone who does not block is knocked down. They can be hit until they start to get up, and then not until shortly after they stand. They look see-through for that time.

Whoever is hit loses the blow they were striking and can do nothing for a moment (`flinch_time`).

`FightCues` shows one sign for each blow, where it landed: a burst for a hit, a ring with "Armor", "Blocked", "Parry", "Guard broken" or "Knocked down", and a small "Miss". The part that was hit lights up.

## Seeing why

B shows the shapes that can be hit, the line of each weapon and where a blow is aimed. While someone blocks, what the stance covers is blue and what is open is red. Every blow that lands stops the game for a second and says which part it hit and why it was blocked or not. `HitView` does this.

## The dummy

`Dummy` presses the buttons and `FighterBrain` decides which. It has the same blows, blocks, parries and stamina as the player and aims with a mouse of its own that moves at a limited speed. It sees everything a moment late (`reaction_time`).

- It picks the blow and body part that promise the most, going by armor, what is still there, and what the opponent's block leaves open.
- It remembers how often and in which stance the opponent blocks, and how high they strike. It kicks those who block a lot.
- It punishes blows that missed, and anyone who was parried, kicked open or knocked down. It goes on after a hit and steps out after a blocked blow.
- It answers blows with a block, a parry, a step back, or not at all, and backs off when it is tired.
- In defend mode it holds its ground and only strikes back.

`skill`, `reaction_time` and the shares on the Brain node of `dummy/dummy.tscn` make it easier or harder.

## How a fighter falls

`Ragdoll` is ten heavy pieces with the weights of a real body. The joints have strength: the legs hold for a moment, then the knees give in while the arms reach for the ground, and the strength fades until only stiffness is left. A blow topples the body over its feet, more the higher it lands. `HOLD_TIME`, `GIVE_IN_TIME`, `LIMP_TIME` and `STIFFNESS` change how it goes down.

## How a blow works

`BlowFinder` follows the weapon through everything it passed since the last tick and compares it with the bones of every `FighterBody`. It uses no physics shapes. The first thing the weapon touches takes the blow, right there, and the weapon stops there. Where parts lie over each other, the one in front counts. There is one exception: a limb that hangs behind the part under the mouse does not catch a blow that is about to reach that part.

Damage is the weapon's `cut`, `stab` and `blunt`, scaled by how fast the weapon went at the spot where it landed, less the speed of whoever it hit. The tip of a full swing hurts most. An edge that moves across its length cuts, a point that moves along its length stabs.

`Vitals` then works out what that does:

- **Armor** is read from the drawing: whatever is drawn in steel, iron, brass, bone, wood or leather protects the part it is on. A blow that lands in a gap ignores it. Armor stops most of a cut, less of a stab and half of a blunt blow, and wears down. It cracks at half its strength and falls off when it is used up.
- **Limbs** come off after enough cutting in one place, if the last cut is heavy enough. Without the weapon arm there are no weapon attacks. Losing the head or a leg kills.
- **Bleeding** takes health for a few seconds after a wound.
- **Shields** break after they stopped enough.

## What the weapon does when it hits

`BlowFinder` also looks for hard things in the weapon's way: a block whose stance covers the part the blow is about to hit, a weapon that strikes, and solid ground and walls (not one-way platforms, and not towers that are only for climbing). `WeaponRecoil` then turns the speed of the weapon, the spot it hit and the way that surface faces into a bounce, and `RecoilLayer` shows it.

- A shield, a guard, whole armor and stone throw the weapon back the way it came, harder the faster and the more head-on it hit. The attacker cannot strike or block until then.
- A blow along a surface glances off and goes on.
- If both fighters strike and the weapons meet, both bounce.
- Flesh, and armor or a shield that breaks, only slow the weapon down.

None of this knows what swings the weapon. It gets the weapon's place now and a tick ago.

Every number is in `combat_rules.tres` and, with its default, in `combat_rules.gd`.

## Giving it to a fighter

Under the `CharacterBody2D`: a `DamageableCharacter` instead of a `ProceduralCharacter2D`, a `FighterBody` and a `BlowFinder`. `dummy/dummy.tscn` has all three. Put one `Splatter` in the level for blood and sparks.

## For online play

`Vitals` is plain numbers that change only in `take`, `block` and `step`, and `WeaponRecoil` is the same with `strike`, `jolt`, `slow` and `step`, so a rollback can store and restore them. So are `ParryTiming`, and `stance`, `guard_height`, `down` and `safe` of `FighterBody`. `FighterBrain` uses random numbers, so only one side should run it. Hits depend on the pose, so they need the same pose on both sides. Marks, blood, loose pieces and the falling body are only for show.

`BlowFinder` and `FighterBody` still run in `_physics_process`, so they have to be called from the rollback tick instead.

## When the addon is updated

`damageable_character.gd` and `loose_piece.gd` use private members of the addon's character and part renderers, because it has no way to repaint or hide one part. Check those two first. The addon itself is unchanged.
