# 01 Core Loop

## A turn
1. Player taps **Roll**.
2. Dice result is determined by the rules engine (see `02-rules.md`).
3. Token moves that many tiles along the board path.
4. The landed tile resolves (reward, clue, object, event, or corner event).
5. Story progress is checked (did the player just unlock a story beat?).
6. Turn ends. Player can roll again if they have rolls available.

## Loop of the board
- The board is a closed loop with **4 corners**.
- Passing or landing on a corner can trigger its event (exact trigger is OPEN, see `03-board.md`).
- Completing a loop gives a loop reward and may advance the story (OPEN).

## Longer loop
Roll, collect, spend/upgrade, unlock story chapters, new boards or themes (later).

## Win / progress
- No "game over" in the MVP. Progress is measured by story chapters unlocked and collection completed.
- OPEN: is there a failure state (for example losing items from a bane)?
