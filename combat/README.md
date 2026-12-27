# Combat

Open `combat/combat_demo.tscn` and press F6. It is the single player demo with a dummy to fight. H puts the dummy back whole, J makes it stand, attack or defend itself, K gives it the next character's look, and L gives it a shield or takes that away. N makes it easier or harder.

## Attacks

The button picks the blow and the mouse says which way and how high it goes. How far away the mouse is does not matter.

| | Mouse and keyboard | Gamepad |
|---|---|---|
| Thrust | left click | RT |
| Overhead, comes down | scroll up or R | RB |
| Underhand, comes up | scroll down or V | LB |
| Kick | F | X |

One flick of the wheel is one attack. A button pressed during a blow counts as soon as that is over.

The blow finds its own distance (`AutoRange`). It lands on the nearest opponent on the side of the mouse, at the height the blow goes to. If nobody is near, it goes toward the mouse at the standard range, with only a small step. The long lunge is for an opponent who can't be reached without it. The height is fixed at the click; the distance follows the opponent for most of the wind-up. `AimLayer` brings the weapon there and lets the fighter step in only as far as needed.

A free mouse is a dot, or a ring while the opponent is too far away. In the menus and while the game is paused it is an arrow (`ui/pointer.png`). When the mouse is beside them, a small mark on the opponent shows where the blow will land (`ReachCursor`). With `auto_range` off in `combat_rules.tres`, a blow lands exactly where the mouse is instead. A computer fighter that fights a player shows its own dot, which stays where its blow goes until that is over.

- A thrust goes straight to any part of the body.
- A thrust snaps to the head, the torso or the legs (`thrust_heights`). The mouse only picks one of the three, with the same borders as the stances of a block. Whoever crouches ducks under a high thrust, and a middle or low one goes for the torso or the legs, below the head.
- An overhead always goes for the head, wherever the mouse is, and only a high block stops it.
- An underhand always goes for the legs, and only a low block stops it.

How long each weapon takes to start and to end each kind is in `attack_book.tres` (`start_times`, `end_times`), and how much stamina it costs (`tiring`).

Every blow is drawn in the same four parts:

- **Standing pose**: it starts there and ends there.
- **Wind-up**: it jumps far back in the first ticks, so the click is answered and the opponent can read it. Then the weapon creeps on back until the strike and never stands still (`HANGS` and `DRIFTS` in `attack_book.gd`). A clip with its own drawn wind-up keeps it.
- **Contact**: the pose is at its fullest when the blow lands.
- **Follow-through**: the weapon flies on, settles and comes back. From `next_from` of the clip the fighter can walk, jump, roll or strike before the pose is over.

The overhead and the underhand are heavy attacks. They wind up longer than a thrust, cost twice the stamina, and hit harder: more damage (`kind_damage`), more wear on armor and shields (`kind_wear`), and a push that throws the target back and makes it stagger (`kind_push`, `heavy_sideways`, `strongest_push`).

### Drawn attacks and combos

Every weapon, and bare hands, has its own drawing for every attack instead of a shared one that is bent to the target: three lights (head, torso and legs, picked by the mouse) and two heavies (up for the head, down for the legs). They are `DrawnBlow` resources in the weapon's `AttackSet`. They always play the same way and reach equally far (`DrawnBlow.reach`), so `AutoRange` and `AimLayer` leave them alone. In the air a fighter still uses the shared ones, because the drawn ones need the ground. The windup shows where the blow goes: low behind the body for the legs, beside the body for the torso, raised for the head.

The attacker stops at the distance where the blade and not the handle hits (`meets_at`), and steps back a little if they stand too near. `FootingLayer` does the footwork: a foot that is on the ground stays exactly there, and when the body goes too far for it, it lifts and steps to where it will be needed. That goes for the steps drawn in a clip, for a run-in before it and for stepping back into the stance. The dot sits on the opponent where the blow will land (see `ReachCursor` below). A drawn blow does the same damage at any distance, wherever in the swing and along the weapon it lands, and armor does not throw it back, so it always plays to its end.

An attack set has two `combos` (`WeaponCombo`): both of two steps. One always works. The other hurts clearly more, but only works at a certain moment (`ComboSituation`). A step is a light, a heavy up or down, or a kick, and a combo can also begin with a block. The last step is a finisher, see below. `Combo` keeps track of them, and the first step decides which one it is, so the two of a weapon never begin the same way:

- Press the next step any time from the start of the last one until shortly after it (`combo_patience`). It waits for its moment by itself, and so does the one after that. Pressing the wrong one ends the combo, so that hammering buttons doesn't get through it. For the same reason no combo is the same button twice.
- A light in a combo goes where the mouse is, so all of them can be blocked. A kick can't: it breaks the guard and the combo goes on.
- A combo that begins with a block goes on from any blow that the fighter blocks or parries. The next step has to come within `combo_answer_time`, with the guard still up or not, and then it gets them. After a plain block it only does `blocked_finisher_damage` of its damage, about as much as a light blow, and all of it after a parry.
- Whoever is kicked can still kick back (`kick_back_window`), which ends the combo.
- A blow that follows starts sooner than usual (`DrawnBlow.follows_in`). `ComboLink` draws how one goes over into the next: the weapon swings on, the arm folds past the body and is wound up in the same sweep, and the rear foot steps through. Nobody goes back to the stance in between.
- Each hit pushes the opponent to where the next one lands (`FighterBody._go_to_next_spot`, `combo_push`), and the attacker's own steps carry them there.
- A block, a parry, a miss or being hit ends it. The opponent can block, roll or hit back between the blows.
- If all steps before it hit, the last press starts the finisher, which does `finisher_damage` times what a heavy does, times its own `power`, and knocks the opponent down. The `power` is highest for those that need a certain moment. Nothing else in the game does more. If a step touched nobody, nobody is in reach, or the moment is not there, the last press strikes the ordinary blow for that button.
- When the moment for the strong finisher is there, the button for it glows above the dot on the opponent (`Combo.get_chance`, drawn by `ReachCursor`). The combos on character select say when that is.
- Finishers that are thrown, shot or called (`Finisher.comes_freely`) also come if the steps before them touched nobody, but then they do only `free_finisher_damage` of their damage: Powder and steel, Graveyard, Spirit wolf, Boulder batter, Wisp storm, Lantern's breath, Mountain breaker, King's judgement, Pinned and Death knell. A block ends those combos like all others.
- Someone with a lost arm, or with a body that is not human, ends the combo with the ordinary blow for that button instead, which also knocks down and at the end of the strong combo does `finisher_damage` times as much.

### Finishers

A finisher is an attack for two that is drawn as a whole: teleports, grabs, spells, thrown things. Each is a `Finisher` resource in `finishers/`: the attacker's clip, when it catches the opponent (`catches_at`), how far it reaches, and a list of `FinisherCue`s, which are a time, an act and its settings. `FinisherPlay` plays it, and its constant `ACTS` lists all acts: `hit`, `grab`, `drop`, `throw`, `appear`, `things`, `bolt` and so on.

- Until `catches_at` the opponent is free. They can roll away, step out of reach, hit the attacker, or block and parry with the stance for the last button. Then the attacker pays like for any other blow. Whoever was stunned by the step before it comes to at `frees_at`, if that is set, and what flies level can be jumped over (`jumped_at`): Boulder batter has both. What was thrown and hit nobody flies on.
- From then on both are led (`LedFighter`) and nobody else can hit them. Places in the cues are fitted to where the opponent really is, so it lands from any distance within reach.
- Only the last hit can kill, and whoever is still held then, such as on the swords of Graveyard, goes limp when they are let go.
- With nobody near, those that come freely play all the same.

The pictures of the effects are in `finishers/pieces/` (drawn with the character shader and baked by `tools/bake_props.gd`) and `finishers/pictures/` (painted by `tools/paint_finishers.py`). `FinisherEffects` draws them, `FinisherGhosts` the ghosts of a fighter. The wolf of "Spirit wolf" is a puppet of its own: `SpiritWolf` bends the six `wolf_*` pictures along their bones, and holds its poses, its run and where it drags the opponent. Its times have to match the cues in `finishers/spirit_wolf.tres`.

| | Always | At the right moment | Which moment |
|---|---|---|---|
| Sword | block, light: Flash step | light, up: Falling star | the light comes out of a run or a dash |
| Sabre | kick, light: Powder and steel | light, down: Blade of three ghosts | right after a roll |
| Greatsword | block, light: Out of the grave | light, down: Graveyard | the attacker is below half health |
| Twinblade | light, up: Lightning step | up, light: Storm wheel | the opponent was parried, kicked or missed |
| Axe | down, light: Hook, haul and boot | light, up: Spirit wolf | the light is too far away to touch them |
| Cleaver | kick, down: Boulder batter | light, up: Choke slam | the light hits them while they strike |
| Mace | block, light: Wisp storm | light, up: Lantern's breath | right after a roll |
| War hammer | light, down: Mountain breaker | kick, up: King's judgement | the kick breaks their guard |
| Spear | kick, light: Vault kick | down, up: Pinned | the first blow is too far away to touch them |
| Scythe | light, down: Reaper's pull | block, up: Death at your back | the block is a parry |
| Flail | light, down: Leg snare | up, light: Death knell | the opponent is below half health |
| Bare hands | block, light: Frost palm | up, light: Hundred fists | the opponent was parried, kicked or missed |

Computer fighters do them too, see [The dummy](#the-dummy).

Reach is from the middle of one fighter to the middle of the other, in pixels, the mean of the five attacks. `tools/measure_blows.gd` measures it. The type is what most of the attacks do; a real stab with a sword is still a stab. Damage is on bare skin, before the opponent's size and armor count.

| | Reach | Type | Hits after (s), light / heavy | Damage: legs / torso / head / up / down | Knockback |
|---|---|---|---|---|---|
| Spear | 176 | stab | .59 / .72 | 22 / 24 / 28 / 46 / 32 | 0.80 |
| Greatsword | 157 | cut | .63 / .80 | 35 / 38 / 43 / 59 / 46 | 1.10 |
| Flail | 153 | blunt | .60 / .80 | 27 / 29 / 34 / 58 / 42 | 1.25 |
| Sword | 144 | cut | .59 / .73 | 23 / 25 / 29 / 50 / 36 | 0.95 |
| Scythe | 148 | cut | .67 / .74 | 29 / 31 / 36 / 62 / 46 | 1.00 |
| Twinblade | 141 | cut | .57 / .70 | 21 / 23 / 27 / 46 / 33 | 0.95 |
| Sabre | 139 | cut | .56 / .69 | 20 / 22 / 26 / 46 / 32 | 0.90 |
| Cleaver | 132 | cut | .64 / .76 | 28 / 31 / 36 / 61 / 45 | 1.00 |
| War hammer | 131 | blunt | .69 / .83 | 37 / 40 / 46 / 78 / 58 | 1.45 |
| Axe | 131 | cut and blunt | .61 / .73 | 27 / 29 / 34 / 58 / 42 | 1.10 |
| Mace | 115 | blunt | .60 / .72 | 26 / 28 / 33 / 56 / 40 | 1.25 |
| Bare hands | 105 | blunt | .41 / .60 | 16 / 18 / 21 / 34 / 24 | 1.05 |

The types trade one thing for another, none is a bonus:

- **Cut**: the most bleeding and lost limbs (`bleeding`), but armor stops most of it (`stops`) and hardly wears down (`wears`).
- **Stab**: about half gets through armor. The least knockback (`stab_knockback`).
- **Blunt**: breaks armor and shields fastest and shoves the furthest, but barely bleeds.

`knockback` of `WeaponDamage` scales the shove of a hit (`hit_push`), a little more for a heavy (`heavy_knockback`). Inside a combo the shove goes to the spot of the next blow instead. After changing a clip, measure again and put the numbers in `reach` and `hits_at` of its `DrawnBlow`.

### The weapons

This is about the shared attacks, which are only used in the air now.

Reach is the largest distance between two fighters at which the blow still hits, in pixels. The time is from the click to the hit at a distance of 72. Damage is to a standing fighter without much armor, and counts what armor takes. Here the thrust hits the torso, the overhead the head and the underhand a leg. No single blow takes more than `strongest_blow`.

Light blows land after .5 to .7 seconds and heavy ones after .7 to .9. `more_prep` in `attack_book.tres` is the part of that which every blow has, all of it spent drawing back. A slow weapon hits a little harder than its numbers in `combat_rules.tres` say and a quick one a little softer (`power`). A thrust pulls back early and waits there, so that others see it coming, and then goes as fast as it was drawn (`_wait_drawn_back`).

| | Reach | Hits after (s) | Damage | The thrust is |
|---|---|---|---|---|
| Sabre | 120 / 112 / 112 | .50 / .70 / .72 | 17 / 64 / 21 | a lunge from beside the head |
| Sword | 128 / 120 / 120 | .55 / .75 / .78 | 21 / 48 / 19 | a lunge from the hip |
| Twinblade | 128 / 88 / 112 | .53 / .73 / .75 | 19 / 44 / 21 | a two-handed lance |
| Mace | 120 / 104 / 112 | .58 / .77 / .78 | 21 / 51 / 18 | a flat swing |
| Axe | 104 / 112 / 112 | .62 / .80 / .82 | 27 / 69 / 24 | a flat hew from the shoulder |
| Cleaver | 120 / 112 / 120 | .63 / .82 / .83 | 27 / 65 / 24 | a flat hew from the shoulder |
| War hammer | 104 / 112 / 112 | .70 / .90 / .92 | 35 / 77 / 31 | a sledge swing off the shoulder |
| Scythe | 104 / 120 / 120 | .65 / .85 / .87 | 36 / 80 / 39 | a mowing swing |
| Spear | 136 / 136 / 128 | .58 / .78 / .80 | 24 / 50 / 26 | a two-handed stab |
| Greatsword | 136 / 128 / 144 | .65 / .83 / .85 | 27 / 92 / 34 | a two-handed drive from the hip |
| Flail | 120 / 128 / 136 | .68 / .87 / .87 | 36 / 77 / 36 | a flat swing of the ball |

The left click is drawn for each kind of weapon, after how it is really used. Stabs load on the rear leg with the hand at the hip, then the arm goes first, the rear leg pushes and the front foot lands last. Axe, mace, cleaver, scythe and flail load over the rear shoulder like a baseball bat, the hips turn first, and the weapon swings flat past the viewer at the height of the mouse. All go a little past their goal and pull back. A flat swing gets no extra damage for being faster than a stab.

`SwingStreak` draws the streak: a crescent behind a swing, a point with speed lines on a stab. It takes the place of the addon's trail. Capes and skirts are made heavier in combat (`_weigh_down` in `damageable_character.gd`), so a lunge does not throw them over the head.

What hits is the weapon as it is drawn (`WeaponShape`): its real length, and the outer edge of its head. Below `sharp_from` it is only a haft, which hurts less (`haft_damage`). A thrust that is a flat swipe (`swipes`) still lands where the mouse is, like any other. It hits only while it is close to that line, so that it doesn't catch a leg on the way to the head.

A thrust gets more of its damage through armor. Which clips a weapon uses is in `attack_book.tres`; one that lacks a blow borrows it from another weapon. The poses made for this are in `moves/`.

The ball of the flail is a pendulum (`ChainLayer`). The haft leads it in a strike, so that it lands where the blow is aimed. Then it flies on, swings out and comes to rest.

## Blocks, parries and kicks

- **Block**: hold right click, or LT on a gamepad. The height of the mouse picks one of three stances, and nothing in between: high covers the head, mid the torso and low the legs. Only the stance for the part that a drawn blow is meant for stops it, whatever it touches on the way. In the air an arm belongs to the stance at whose height it is held. The right stance stops every blow at its part, with a weapon as well as with a shield, and the wrong one stops none. The bright bar in front of a fighter shows which part is covered. Whoever was blocked stands off balance (`blocked_clip`) and can do nothing for `blocked_time`, so the blocker can always strike first, but only a light blow: if they start a heavy one, whoever was blocked can act again `heavy_warning` before it lands, in time to block or dodge. A kick does not stun them either. It also costs them stamina (`blocked_cost`) and gives the blocker some back (`block_breath`), so throwing blows at a block tires the attacker. The weapon or shield moves the last bit to the blow, crosses it and touches it, and both rest there for an instant (`GuardMeeting` says where, `GuardLayer` brings it there). Each kind of weapon has its own pose for each stance (`StanceLayer`). `GuardStance` has the rules, `stance_borders` and `stance_slack` where the stances change. While the button is held the block comes back by itself: right after a blow has swung out, or as soon as the fighter can act again after a hit, a roll or a dash. It can't come up while they swing, reel or are down, and not for `blocked_time` after their own blow was blocked.
- **Parry**: raise the block, or bring it to the right stance, just before the blow lands (`parry_window`). Whoever was parried reels, wide open, for `parried_time`, with a ring of ice splinters over the head that go out one by one. That is long enough for a heavy blow. If the one who parried hits them meanwhile, that knocks them down. It does the usual damage. A parry also gives stamina back (`parry_breath`). Holding the block never parries, and raising it again within `parry_rest` doesn't either.
- **Hit**: shoves whoever was hit out of easy reach (`hit_push`), and the attacker can only block for `landed_time`. So the one who was hit gets to act before the next blow can land. With their back to a wall, it is the attacker who slides back. A blow at someone who was open, such as after they missed or were blocked, does neither: whoever earned that hit can go on.
- **Kick**: opens any block for a moment. It always goes for the middle of the body, wherever the mouse is. Someone who does not block is stunned for `stun_time`. After that, or after an opened block, no kick stuns them for `steady_time`. Every kick shoves them back, with a block or without (`broken_push`, `kick_push`).
- **Kicking back**: whoever was just kicked can press kick for a brief moment (`kick_back_window`). They step in and stun the first kicker instead (`FighterBody.kick_back`). Pressed too early or too late, they stay stunned.
- **Knocked down**: they can be hit all the while. Shortly before they stand (`breaks_off`) they can already roll away, block or strike.
- **Miss**: a blow that touches nothing plays to its end, long enough for a quick answer (`missed_time`). Only a block can cut it short, after `missed_guard_time` or once the blow has played out. Computer fighters wait the whole time.
- **Running away**: a blow at someone takes along the speed with which its fighter comes at them, a little faster if it has to, and follows them until it lands (`FighterBody._chase`). One that misses slides on. It never carries anyone over an edge.
- **In the back**: makes them stumble for `stumble_time`, but not twice in a row (`steady_time`).
- **Backing up**: whoever faces an opponent nearby only backs away at a walk.
- **Size**: `BodySize` measures how big a character is drawn. Bigger ones have more health and are slower (`size_health`, `size_burden`), smaller ones the other way around. From `size_borders.z` on they are huge and lose another 10% of their speed (`huge_burden`). Enemies of the waves are left out, since their kind says how tough and fast they are.
- **Without a weapon**: whoever loses the weapon arm goes on with the bare hands' attacks, punching and blocking with the other arm. With no arms left, all buttons kick (`AttackBook.uses_off_arm`, `has_no_arms`). When a shield breaks, the weapon blocks.
- **Armor**: a whole suit of steel takes 36% of the speed (`armor_burden`), less armor less. What has broken off weighs nothing.
- **Tired**: without stamina a fighter can still block. The block then lets part of the damage through (`tired_block_damage`), though that never kills, and is shoved back further (`tired_block_push`).
- **Gap**: opponents on the ground stop `fighting_gap` pixels apart. Only a roll, a dash or a jump gets past. Whoever strikes from that near takes a small step back in the wind-up, so that the arm can swing all the way out. A kick takes a step forward (`kick_step`).
- **Lock**: a player who faces an opponent nearby is locked on to them (`LockOn`, `locks_at`), which marks at their feet show. Until the two are far apart (`lock_ends_at`) the player keeps facing them and backs off at a walk. A button lets go, or locks on again, and so does striking at someone. A flick, the stick or the free mouse to the other side changes to an opponent near there. The computer turns by itself.
- **Roll**: nothing hits a fighter who rolls, and they pass through others (`FighterBody.is_rolling`).

Whoever is hit loses the blow they were striking and can do nothing for a moment (`flinch_time`).

`FightCues` shows one sign for each blow, where it landed: a red splash for a hit, a wall of pale splinters for a block, a big blue star of ice for a parry, a ring with "Armor", "Guard broken" or "Stunned", and a small "Miss". They are painted strips in `effects/`, made by `tools/paint_effects.py`: thick ink, few big shapes and flat tones. The part that was hit lights up, and so does the weapon or shield that blocked.

`ReachCursor` is the dot. It shows where the blow that the mouse picks would land on the opponent nearby, for a combo the next one. The ring is whole when the blow reaches them from here and broken when it does not. A claw above or below it stands for a heavy. From the first moment of a heavy a dark red band closes in around the ring, for every fighter whose dot is shown. On a phone or a tablet all of this is bigger, and the band starts from further out, than on a computer. `LockMark` is the bracket at the feet of the opponent they are locked on to.

## Seeing why

B shows the shapes that can be hit, the line of each weapon and where a blow is aimed. While someone blocks, what the stance covers is blue and what is open is red. Every blow that lands stops the game for a second and says which part it hit and why it was blocked or not. `HitView` does this.

## The dummy

`Dummy` presses the buttons and `FighterBrain` decides which. It has the same blows, blocks, parries and stamina as the player and aims with a mouse of its own that moves at a limited speed. It sees everything a moment late (`reaction_time`).

- It picks the blow and body part that promise the most, going by armor, what is still there, and what the opponent's block leaves open.
- It remembers how often and in which stance the opponent blocks, and how high they strike. It kicks those who block a lot.
- It punishes blows that missed, and anyone who was parried, kicked open or knocked down. It goes on after a hit and steps out after a blocked blow.
- It answers blows with a block, a parry, a step back, or not at all, and backs off when it is tired. It is no wall: while nothing comes, its guard is up only now and then (`guard_shares`), it reads some blows wrong (`misread_share`), every block in a row makes the next one less likely (`BLOCKS_TIRE`), and it seldom gets out of a combo once the first blow hit (`escape_share`).
- It kicks a guard open (`kick_share`) and follows up, and kicks back in time now and then (`kick_back_share`).
- It goes on with the combos of its weapon after each hit (`combo_share`), up to the finisher. Some combos begin with a block, and now and then it answers one that way (`counter_share`). It reads the next button from `Combo.get_next`, so changed combos need nothing here.
- It runs after an opponent who is far away and follows them onto other platforms. It jumps, drops, climbs ladders and walls and pulls itself up on edges, and does not always take the same way.
- It rolls or jumps past the opponent to strike from behind, more often if they block a lot or if it stands with its back to an edge. It also dodges blows that way, jumps back after an attack, and rolls away while it gets up.
- In defend mode it holds its ground and only strikes back. It does not follow onto other platforms.

It is a `FighterController` like the player, with the same speeds, jump and stamina costs. It holds the buttons of its own `VirtualPad` (see `controls/README.md`). `FighterFootwork` presses them to get somewhere, and `LevelMap` knows the ways. That reads the floors, ladders and walls from the level when it is first needed, so a new map needs nothing extra as long as its floors are `StaticBody2D`s with rectangles that are not rotated.

The numbers on the Brain node of `dummy/dummy.tscn`, and in `EnemyKind` for the waves, are for the level "normal". `Difficulty` (`dummy/difficulty.gd`) turns them down for "easy" and up for "hard": how soon it sees a blow, how often it defends itself and how often wrongly, how long it waits between attacks, and how often it goes on with a combo. Health and damage stay the same. The player picks the level in the settings, on the join screen, in the pause menu or in practice.

## How a fighter falls

`Ragdoll` is ten heavy pieces with the weights of a real body. The joints have strength: the legs hold for a moment, then the knees give in while the arms reach for the ground, and the strength fades until only stiffness is left. A blow topples the body over its feet, more the higher it lands. `HOLD_TIME`, `GIVE_IN_TIME`, `LIMP_TIME` and `STIFFNESS` change how it goes down.

## Blood and gore

`Gore` holds how much the player wants to see: `FULL`, `BLOOD` (blood and wounds, but limbs stay on) or `OFF` (no blood or wounds either, only dust where a blow lands). It is in the settings of the main menu and in the pause menu, works at once, and is kept in `user://settings.cfg`. It never changes the rules. An arm that is lost but stays on hangs down, darker than the rest, and drops what it held. Anything new that bleeds should ask `Gore.has_blood()`, and `Gore.cuts_off_limbs()` before something comes off.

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
- If both fighters strike with the same kind of blow at the same time, such as two overheads, the weapons clash: both bounce off, nobody is hurt, both slide back a little and can act again at the same moment. The later blow has to strike within `clash_window` of the first, or the first one lands.
- If two different blows meet on the way, both bounce.
- A blow that bounced stays where it was stopped while the arm comes back. It does not go on toward the opponent. A ram with something blunt always stops at the body (`body_bounce`).
- Flesh, and armor or a shield that breaks, only slow the weapon down.

None of this knows what swings the weapon. It gets the weapon's place now and a tick ago.

Every number is in `combat_rules.tres` and, with its default, in `combat_rules.gd`.

## Giving it to a fighter

Under the `CharacterBody2D`: a `DamageableCharacter` instead of a `ProceduralCharacter2D`, a `FighterBody` and a `BlowFinder`. `dummy/dummy.tscn` has all three. Put one `Splatter` in the level for blood and sparks.

## For online play

`Vitals` is plain numbers that change only in `take`, `block` and `step`, and `WeaponRecoil` is the same with `strike`, `jolt`, `slow` and `step`, so a rollback can store and restore them. So are `ParryTiming`, and `stance`, `guard_height` and `down` of `FighterBody`. `FighterBrain` uses random numbers, so only one side should run it. Hits depend on the pose, so they need the same pose on both sides. Marks, blood, loose pieces and the falling body are only for show.

`BlowFinder` and `FighterBody` still run in `_physics_process`, so they have to be called from the rollback tick instead.

## When the addon is updated

`damageable_character.gd`, `loose_piece.gd`, `cloth_crew.gd` and everything named `swift_` use private members of the addon's character and part renderers. Check those first. The addon itself is unchanged.

`BlendingCover` keeps black boxes away. Godot's Compatibility renderer stops blending when the last thing it drew in a `CanvasGroup` was solid, so the addon draws something see-through last. That has to be in the picture whenever any part of the character is, also the tip of a long weapon at the edge of the screen.

### Keeping it quick

Moving bones and cloth is most of what a fight costs, so:

- `ClothCrew` lets cloth, sleeves and trousers follow the bones once for every picture, not in every physics tick. Nothing in the rules reads them. Without the compiled library, the steps of hanging cloth run on all processor cores.
- `SwiftCloth` and `SwiftDrape` do the math of the addon's `VerletCloth` and `GarmentDrape` in one method without calls. After an addon update, run `godot --headless --path . -s res://combat/tools/swift_cloth_test.gd`: the cloth of both must be 0 apart. If it is not, copy what changed.
- `SwiftGround` keeps limbs out of the ground like `BodyGround`, and skips what is nowhere near it.
- Marks are painted a few parts per frame, and enemies are painted before they come in, so neither makes the game stop for a moment.
- `QuickMath` finds the compiled library of `native/`, which does the math of `SwiftCloth`, `SwiftDrape` and `SwiftClothRenderer` about ten times faster. There is one for Windows and one for Linux, and the web version has it built in (`web/`). Without it, on a Mac, the scripts do the same work, so change both when the math changes. The test above compares them all.
- `QuickAnimator` lets the compiled library move the bones of a fighter, which is about eight times less work than the layers of the addon. The aim, guard and hit layers run between its steps, only while they have something to do. Without the library the layers of the addon run as before. A change to any layer, or to the order in which `DamageableCharacter` has them, has to be made in `native/src/quick_motion.cpp` too.
- `PoseSmoother` comes after everything that moves the bones, the library as well as the scripts, so it needs no change there. When a bone jumps, because a clip starts, a blow is cut short or the fighter leaves the ground, it flows from where it was to where it is drawn in about a tenth of a second. When the fighter turns around, weapon, arms and legs swing over to the other side. It keeps out of the way while a blow strikes, so blows land where and when they are drawn. Call `appear_at_once` after putting a fighter somewhere else. `DamageableCharacter.is_smooth = false` turns it off to compare.
- `ReachCursor` looks for where a blow would land once for every picture, and only follows the fighter in between. `SwiftGroundProfile` looks for the ground again only after its fighter or the ground moved.
