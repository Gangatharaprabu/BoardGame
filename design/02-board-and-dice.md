# 02 Board and Dice

## Shape (working assumption, see OPEN below)
A square ring seen in 3D. Four corners and four sides. Each side has **4 step tiles** between its two corners.

```
 C3 [s][s][s][s] C2
 [s]               [s]
 [s]    ENEMIES    [s]
 [s]   (centre)    [s]
 [s]               [s]
 C4 [s][s][s][s] C1(start)
```
Total ring: 4 corners + 16 step tiles = **20 tiles**. The hero moves one direction around the ring.

OPEN: the original brief says "8 tiles on each side" and also "each side will have 4 tiles". The 4-step-tile layout above is assumed until confirmed.

## Corners
| Corner | Role |
|---|---|
| 1 | Start |
| 2 | Mini-game (designed later) |
| 3 | Mini-game (designed later) |
| 4 | Mini-game (designed later) |

Mini-games are placeholders for now. See `06-mini-games.md`.

## Step tiles
- Every step tile **pays gold** when the hero crosses or lands on it.
- Every step tile has a **weapon pad** adjacent to it, outside the ring (see `03-weapons-and-combat.md`).
- A step tile can carry a **hazard** thrown by an enemy (see `05-enemies.md`).

## Centre of the board
Enemies spawn in the middle. They do not move onto the ring. They attack the ring.

## Dice
- Placeholder: one six-sided die, result 1 to 6.
- Hero moves that many tiles. Rolls come from a **seeded RNG** so games are reproducible and testable.
- Slowed hero (from a hazard): movement reduced for the next roll (amount OPEN).
- OPEN: one or two dice, any way to influence a roll (reroll, choose, bonus), and whether rolls are unlimited.

## Worked example
Hero on corner 1 rolls a 5. Crosses 4 step tiles (4 x gold per tile), lands on the 5th tile counted from the start (a step tile) and earns its gold. The weapon on that tile's pad is unlocked, so it fires at the enemies. Then the enemy phase runs.
