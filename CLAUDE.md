# CLAUDE.md

## What this project is
A solo, narrated, 3D dice-and-board game in a magical land. The hero circles a ring board, earns gold, unlocks and upgrades weapons that auto-fire when landed on, and must defeat enemies in the centre within a fixed number of rounds. Read `/design` before building anything.

## Source of truth
- `/design/*.md` is the source of truth for rules, flow and scope.
- `/data/*.json` holds numbers and content (weapons, gear, enemies, elements, dialogue). Do not hard-code content in code.
- If code and design disagree, or a design item is marked `OPEN`, stop and ask the owner. Never invent rules silently.
- When you change a rule or number, update the matching design doc in the same change.

## Owner
The owner is a product manager and game designer with little coding or art experience. Explain changes in plain language, keep steps small, and say exactly how to run and try the game.

## Engine
**Not decided yet** (design/12-open-questions.md, question 1). Do not scaffold a project until the owner chooses. Recommendation to give them: Unity 6 (URP) for the 3D look, animation and VFX.

## Architecture rules (engine-agnostic)
1. **The rules engine has no graphics code.** It takes `(state, action)` and returns the new state plus a list of events. It owns dice, movement, gold, weapon activation, double activation, enemy attacks, hazards, hero life and win/lose.
2. **A seeded RNG** is passed into the engine, so games are reproducible and testable.
3. **The view layer** only renders state and plays VFX for the engine's events, and sends player actions to the engine.
4. **Everything is data-driven:** elements, weapons, combos, gear, enemies, levels, dialogue. The element list will grow, so never hard-code Water, Air or Shock in logic.
5. **Mini-games** implement a common `MiniGame` interface and are placeholders for now.
6. State is serializable and saved locally.
7. Write a **balance simulator** (bot plays thousands of levels) early to tune gold, damage and round limits.

## Definition of done
Tests pass, the game runs, design docs are updated, and a short plain-language summary is given.

## Do not
- Copy any other game's names, art, characters, text or UI.
- Add backend, ads, IAP or multiplayer until asked.
- Add large dependencies without asking.
