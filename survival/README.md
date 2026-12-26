# Wave survival

One to four players fight waves of enemies together. Start it with "Survive the waves" in the main menu, or run `survival.tscn` by itself to play alone with whatever device is used.

## How a run goes

1. Everyone gets ready for two seconds, then the enemies come in, a few at a time.
2. A player who dies stays down until the wave is over. Falling into the pit is death too.
3. Once all enemies are dead, everyone picks one of three buffs with their own device. After 60 seconds the marked one is taken. No enemy comes in until everyone has picked.
4. The dead come back, everyone is healed and has their armor and limbs again, and the next wave starts.

The run ends when all players are down. Players can't hurt each other, and neither can enemies.

## Where things are

- `survival.gd`: the phases of a run, revives, the players.
- `wave_plan.gd`: **the difficulty.** How many enemies come, how many at once, how fast they get stronger, when bosses come (every fifth wave).
- `enemy_kind.gd`: raider, soldier, brute and warlord: their looks, health, damage, speed and how clever they are.
- `buff.gd`: every buff. A new one goes into `all()` and `apply_to()`.
- `player_build.gd`: what a player's buffs add up to. Every player has their own copy of the combat, stamina and movement rules, so a buff never touches the shared files.
- `crowd.gd`: sends enemies in, picks whom each one goes for, and gives turns. Only one enemy (two from wave 4 on) goes for the same player at a time. The others get to where that player stands and wait nearby, blocking.
- `wave_enemy.gd`: an enemy. It is the dummy from `combat/dummy/`, so changes to that AI reach it too.
- `buff_picker.gd`, `buff_card.gd`, `player_panel.gd`, `enemy_health.gd`: what is on the screen.

## Speed

Animating is most of what a fighter costs, so no more than five enemies are on the map at once. They are all built before the first wave and used again, because building one takes long enough to notice. While one is off the map it already dresses up for what the wave still needs (`Crowd._dress_ahead`). `WorkMeter` measures how long a tick takes. If the computer can't keep up, `CrowdCharacter` moves the limbs of enemies that don't strike only every other tick, and if that is not enough, fewer enemies are sent at once. The wave stays as long as it was.

## A new map

`Map` in `survival.tscn` needs `Spawns` and `EnemySpawns` with markers at foot height, and a ReferenceRect called `Area` over all that the camera may show. The enemies find their way over unrotated rectangles and over polygons with slopes.
