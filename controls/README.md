# Controls

A fighter reads its buttons and its aim from a `VirtualPad` and from nothing else. Whoever plays the fighter fills it in once per physics tick:

- `PlayerDevice`, under the fighter, for someone at this computer. `kind` is mouse and keyboard, one gamepad, or any of them (the one used last), as in practice mode.
- `Dummy` for itself.
- Later, for an online opponent, whatever came over the network. The pad holds only the strength of each action and one place to aim at.

Every key and button is in `control_layout.gd`. An action added to the Input Map in the Project Settings wins over it.

## Gamepad

The right thumb aims, so what is needed while aiming is on the triggers and bumpers.

| | |
|---|---|
| Left stick | move, up climbs, down drops through a platform or climbs down |
| Left stick clicked | run, until the stick is let go |
| Right stick | aim: up the head, middle the torso, down the legs; sideways turns around |
| RT, RB, LB | thrust, overhead, underhand |
| LT | block, high, mid or low with the right stick |
| X | kick |
| A, B, Y | jump, roll, dash |
| Down, a direction and A | roll, or slide in a run |
| Right stick clicked | crouch |
| D-pad up | throw |
| Start | pause |

`StickAim` turns the right stick into a place in the level. A stick left alone aims at the torso of the nearest opponent, and the fighter keeps facing them while walking backward. While running, the fighter faces the way they go. Heights are measured on the opponent for blows and on the fighter for blocks.
