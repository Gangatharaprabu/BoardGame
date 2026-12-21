# 02 Rules (dice, movement, resolution)

Status key: `MVP` = build first, `OPEN` = needs owner decision, `LATER` = not now.

## Dice
- Player rolls dice to move. `MVP`
- OPEN: one die or two? Number of faces? Can the player modify a roll (re-roll, pick a number)?
- Rolls come from a **seeded RNG** so results are testable.

## Roll supply
- OPEN: does the player have a limited number of rolls (like energy) that refill over time, or unlimited rolls?
  This decides the economy and the monetization later.

## Movement
- Board is a loop; the token moves forward only. `MVP`
- Landing exactly on a corner triggers that corner's event. `MVP`
- OPEN: does *passing over* a corner trigger anything?
- OPEN: can the player stop early on a corner (a "choose to enter" rule)?

## Tile resolution
Each tile has a type (see `03-board.md`). Landing resolves the tile immediately.

## Worked example (to be filled in once dice are decided)
> Player on tile 4 rolls a 5 and moves to tile 9. Tile 9 is a coin tile worth X coins. Player gets X coins. Turn ends.

## Edge cases to define
- Landing on a corner that is currently locked or on cooldown.
- A roll that would pass the Start corner (loop completion).
- Inventory full (if there is an inventory cap).
- Closing the app mid-event (save/resume).
