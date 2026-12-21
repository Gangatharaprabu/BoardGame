# CLAUDE.md

## What this project is
A solo, narrative, role-playing dice-and-board game with a fantasy theme (Coin Master "Board Adventure" style format, but original theme, art, characters and mechanics). Read `/design` before building anything.

## Source of truth
- `/design/*.md` is the source of truth for rules, flow and scope.
- `/data/*.json` holds game content and numbers (tiles, items, boon/bane cards, dialogue). Do not hard-code content in code.
- If code and design disagree, or a design item is marked `OPEN`, stop and ask the owner. Never invent rules silently.
- When you change a rule or number, update the matching design doc in the same change.

## Owner
The owner is a product manager and game designer with little coding experience. Explain changes in plain language, keep steps small, and tell them exactly how to run and try the game.

## Architecture rules
1. **Rules engine is pure TypeScript with no Phaser imports** (`src/engine/`). It takes `(state, action)` and returns the new state plus events. Randomness comes from a seeded RNG that is passed in, so games are reproducible and testable.
2. **UI layer** (`src/ui/`, Phaser scenes) only renders state and sends player actions to the engine.
3. **Content is data-driven** (`/data`). Adding a tile, item or card must not need code changes.
4. **Corner events are plug-ins.** Each corner (magical scene, boon/bane, social mission) implements a common `CornerEvent` interface so mini-games can be designed and added later.
5. **Social corner is bot-driven for now.** Put the bot behind an interface (`PartnerProvider`) so a real second player can replace it later.
6. Save state locally (JSON in localStorage) for now. Keep state serializable.

## Commands (once scaffolded)
- `npm install`
- `npm run dev` start the game in the browser
- `npm test` run engine unit tests
- `npm run lint`

## Definition of done
Tests pass, the game runs in the browser, design docs are updated, and a short plain-language summary of the change is given.

## Do not
- Copy Coin Master (or any other game's) names, art, characters, text or UI.
- Add backend, ads, IAP or real multiplayer until the owner asks.
- Add large dependencies without asking.
