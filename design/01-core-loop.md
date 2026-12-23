# 01 Core Loop

## A level
A level = one set of enemies in the middle of the board, a **round limit**, and a narration beat before and after.
- **Win:** all enemies are defeated within the round limit while hero life is above 0.
- **Lose:** hero life reaches 0, or the round limit runs out with enemies alive. (OPEN: what a "round" is, see `12-open-questions.md`.)
- Enemies can only be killed by **weapon activation**. Nothing else damages them.

## A turn (one dice roll)
1. **Prepare (free):** player may unlock a weapon or upgrade a weapon with gold, and may change hero gear.
2. **Roll** the dice.
3. **Move** the hero along the ring by the result. Every step tile crossed or landed on pays gold.
4. **Land:** the landed tile resolves.
   - Weapon tile with an unlocked weapon: the weapon **auto-shoots** at the enemies.
   - If the previous roll also landed on a weapon tile, **double activation** triggers (combined effect and VFX).
   - Corner: start, or a mini-game (corners 2 to 4).
   - Hazard tile (placed by an enemy): applies its effect to the hero. Hazards only trigger on landing, never while crossing.
5. **Enemy phase:** every enemy attacks the board. Attacks differ by enemy type.
6. **Check:** win, lose, or next turn.

## Why it works
Gold comes from moving, kills come from landing. The player is always choosing what to build so that the dice are more likely to land on strong weapons.
