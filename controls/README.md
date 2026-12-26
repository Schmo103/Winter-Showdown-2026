# Controls

A fighter reads its buttons and its aim from a `VirtualPad` and from nothing else. Whoever plays the fighter fills it in once per physics tick:

- `PlayerDevice`, under the fighter, for someone at this computer. `kind` is mouse and keyboard, one gamepad, touch, or any of them (the one used last), as in practice mode.
- `Dummy` for itself.
- Later, for an online opponent, whatever came over the network. The pad holds only the strength of each action and one place to aim at.

Every key and button is in `control_layout.gd`. An action added to the Input Map in the Project Settings wins over it.

## Mouse

In a fight the mouse is captured and moves a dot in the same zone as the right stick (`MouseAim`): up to the head, down to the legs of the nearest opponent, and it stays where it was left. A flick to the other side turns around; otherwise the fighter turns to the nearest opponent, or the way they go. M changes to a cursor that goes anywhere on the screen, and back. That is kept in `user://controls.cfg`.

A menu that shows while the game goes on belongs in the group `PlayerDevice.MENU_GROUP`, so that it gets the mouse.

On the keyboard a quick tap of the run key (Shift) with a direction dashes, and holding it runs, see `PlayerDevice.DASH_TAP`.

## Touch

On a phone or a tablet (`TouchScreen.is_main()`: the browser says that a finger is its main pointer) the menus have buttons to tap, and a fighter with the kind `TOUCH` gets the buttons in `touch/`:

| | |
|---|---|
| Stick, anywhere on the left | move, past its ring run, up climbs, down drops through a platform or crouches, or slides in a run |
| Sword | tap stabs the body, a flick up the head, down the legs |
| Heavy | upper half or a flick up is the overhead, lower half or down the underhand |
| Shield | hold it to block, slide up for high, down for low |
| Kick, jump, roll, dash, lock | as they say |
| Pause, upper right | the bars of the fighters leave room for it |

A blow waits up to 0.13 seconds for the thumb to slide (`TouchControls.PATIENCE`), or until it lifts.

`TouchControls` puts them where the thumbs are, about as big on every screen, `TouchButton` and `TouchStick` draw them. `TouchAim` turns the fighter: toward the nearest opponent, or toward one on the side they steer to. They go away while a menu is open, or in practice while a controller or keyboard is used.

To try it on a computer, open the browser version, press F12 and turn on the phone view, then load the page again.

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
| Back | let go of the opponent the fighter is locked on to, or lock on (X on a keyboard) |
| Start | pause |

`StickAim` turns the right stick into a place in the level. A stick left alone aims at the torso of the nearest opponent, and the fighter keeps facing them while walking backward. While running, the fighter faces the way they go. Heights are measured on the opponent for blows and on the fighter for blocks. While locked on, the fighter faces that opponent whatever the stick or the mouse does, unless another one is near on the other side.
