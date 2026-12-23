# 13 Prototype Defaults (what the first playable assumes)

These are working assumptions so the game could be built and played. Every one is changeable in `/data` or in `src/engine/game_engine.gd`. Anything you change here should be reflected in the matching design doc.

## Board
- 20 tiles: 4 corners + 16 step tiles (4 per side). Tile 0 is Start; tiles 5, 10, 15 are mini-game corners (placeholder: +25 gold).
- Hero moves clockwise. Every step tile crossed or landed on pays 10 gold. Corners pay nothing (mini-game placeholder aside).
- One six-sided die, unlimited rolls.

## Pads and weapons
- Every step tile has one weapon pad outside the ring (16 pads). Element per pad is in `data/board.json` (`padWeapons`).
- Unlock 50 gold. Upgrade cost 40 x 1.6^(level-1). Max level 5. Damage 20 + 10 per level.
- A weapon fires only when the hero **lands** on its tile. Passing over does nothing.
- Target: the first living enemy. (OPEN: player choice.)

## Double activation
- Landing on a weapon tile on two rolls in a row triggers it. Any landing on a non-weapon tile breaks the chain. After a double, the chain resets (no stacking).
- Combo is chosen by the pair of elements (`data/weapons.json`). Unknown pair = Double Strike x1.5.
- Combos in the prototype: Thunder Surge (water+shock x2), Firestorm (fire+air x1.5, hits all), Frost Mist (water+air x1.5, stuns 1), Steam Blast (fire+water x1.75, hits all), Chain Lightning (shock+air x1.5, hits all), Plasma Bolt (fire+shock x2).

## Elements
- Four elements: water, air, shock, fire. Cycle: water > fire > air > shock > water. Strong x1.5, weak x0.75.
- Storm Demon is treated as shock.

## Enemies
- Each roll, every living enemy throws hazards onto random free step tiles (2 per roll). A hazard lasts 4 rolls.
- **A hazard only affects the hero when the hero LANDS on its tile.** Crossing it does nothing and it stays on the board. When it triggers it disappears.
- Damage hazard (fire 16, water 12, storm 14): hero loses that minus the defence of worn gear of that element. Slow hazard: the next roll moves 2 fewer tiles (minimum 1, max stack 3).
- A "round" is one dice roll. Level 1: 14 rolls, level 2: 18, level 3: 22.

## Hero
- Four gear slots with an element each (helmet water, gloves shock, shoes air, armor fire). Upgrade with gold, max level 5.
- Gear attack adds flat damage to weapons of the same element. Gear defence reduces damage from hazards of the same element. Gear life raises max life (and heals the gained amount).

## Between levels
- Gold and gear levels carry over. Pads reset (locked again).

## Balance check (bot, 400 games each)
Win rate about 70% / 58% / 43% for levels 1 to 3 (after hazards were changed to landing-only and retuned). The bot is simple, so a thoughtful player should do better. Re-run with `godot --headless --path . -s tools/simulate.gd -- 400`.
