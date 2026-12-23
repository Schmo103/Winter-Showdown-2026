# Stamina

`demo_stamina.tres` holds every cost, the refill and what being out of breath does. Change it in the Inspector. Clear Stamina Rules on the Player to play without stamina.

A move can start as long as any stamina is left, even if it costs more than that. At zero the fighter is out of breath until `breath` is back: runs ease down to a slow walk (`tired_walk`), climbing gets slower, a guard is lowered, and attacks, rolls, slides and dashes wait. A move that has started always finishes, and nobody falls off a ladder or wall.

`Stamina` is a few plain numbers stepped once per physics tick by `FighterController`, so online play can store and restore them. `StaminaBar` shows it: a blade of ice that gets shorter, and turns violet while the fighter is out of breath.
