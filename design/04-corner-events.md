# 04 Corner Events

Every corner event implements the same interface in code (`CornerEvent`) so each one can be designed and swapped independently.

## Boon / Bane  `MVP`
When the player lands on this corner, they are given **two options**:

- **Option A: Steady boon.** A mid-range advantage. Safe, no downside.
- **Option B: Risky boon.** A high-level advantage, but the player **loses some other advantage** in exchange.

Rules to define (all OPEN):
- What advantages exist? (Examples: more coins per tile, extra rolls, a better dice modifier, protection from a bane, bonus clues.)
- What can be lost in Option B? Is the loss temporary (for N rolls) or permanent?
- Are options shown with full information, or is the cost hidden until chosen?
- Does the choice have narrative flavor (a spirit offers a bargain)?
- Can the player decline both?

Data lives in `/data/boonbane.json` (pairs of options with effects).

## Magical Scene  `Entry MVP, content LATER`
- Corner diagonally opposite Start.
- Leads to a special scene that is also **played by rolling dice**.
- The scene's mechanics will be designed later. For the MVP, entering this corner shows a placeholder scene that grants a small reward and returns the player to the board.
- Design questions for later: scene format, win/lose, rewards (rare objects, story reveals), entry cost, frequency.

## Social / Co-op Mission  `Placeholder MVP, content LATER`
- Two players complete a **joint mission** synchronously on a **separate board**.
- For now the second player is a **bot** behind a `PartnerProvider` interface.
- Mechanics will be designed later. For the MVP, entering this corner shows a placeholder mission with a bot partner and grants a small reward.
- Design questions for later: mission structure, how players coordinate, what happens if a partner drops, reward sharing, matchmaking (real players).
