# 05 Enemies

## Basics
- Enemies spawn in the **middle of the board**.
- Each enemy has a **type** and an **element**, and has life.
- **For every dice roll, enemies attack the board.** Attacks differ per enemy type.
- Reference image of enemies goes in `design/refs/`.

## Attacks
Enemies **throw elements onto random tiles**, to either:
- **Slow** the hero (reduces the next movement), or
- **Reduce life** (damage when the hero **lands** on the tile).

A hazard only triggers when the hero **lands** on its tile. Crossing it has no effect.

Hazards on a tile are shown with the element's VFX and last for a number of rolls (OPEN).

## Enemy data (each enemy)
- Name, type, element, life
- Attack pattern: number of tiles hit per roll, hazard type (slow or damage), amount, duration
- Special behaviour (OPEN)
- Values live in `/data/enemies.json`.

## One attack per turn
In each of its turns a boss either **attacks a tower** or **throws hazards**, never both. Tower attacks (a boulder, a charged strike landing, a rust or poison throw) take the whole turn. Minions act on their own every turn, as before.

## Round limit
Each level has a **fixed number of rounds** to kill all enemies while keeping the hero alive. See `01-core-loop.md`.

## Interaction with weapons
Enemies can only be hurt by weapon activation. Enemy element vs weapon element and hero gear modifies the damage (see `03` and `04`).

## OPEN
- Can hazards disable a weapon tile for a while?
- Do enemies have phases or bosses?
- Does an enemy get stronger over rounds?
