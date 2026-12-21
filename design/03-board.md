# 03 Board

## Shape
A closed loop, drawn as a rectangle with **4 corners**. Tiles run along the edges between corners.

```
 [Boon/Bane] ----------- [Social / Co-op]
     |                         |
     |                         |
 [Start] ---------------- [Magical Scene]   <- Magical Scene is diagonally opposite Start
```

Note: the layout above is illustrative. What matters is that **Magical Scene is the corner diagonally opposite Start**, and Boon/Bane and Social are the other two corners. OPEN: which of those two sits next to Start.

## Corners
| Corner | Role | Status |
|---|---|---|
| Start | Start of the loop. Loop reward when completed. | MVP |
| Magical Scene | Opposite Start. Leads to a special scene played by rolling dice. | Entry point MVP, scene design LATER |
| Boon / Bane | Player picks between two options (see `04-corner-events.md`). | MVP |
| Social | Joint mission with another player on a separate board. Bot plays the partner for now. | Placeholder MVP, design LATER |

## Edge tiles (between corners)
Proposed starting set, all numbers in `/data/board.json`. OPEN: confirm.
| Tile type | Effect |
|---|---|
| Coin | Gain coins |
| Clue | Gain a clue (story currency) |
| Object | Gain a collectible object |
| Story | Short narrative moment, possibly a choice |
| Empty / rest | Nothing, or a small flavor line |

- OPEN: number of tiles per edge, and total tiles in the loop.
- OPEN: are tile types fixed per board, or randomized each loop?
