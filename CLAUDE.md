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
**Godot 4** (3D, Mobile renderer), exported to Android and iOS. Scripts in GDScript (or C# only if the owner asks). Scenes and scripts are text files, so edit them directly. The owner cannot code, so say exactly how to open and run the project in the Godot editor.

## Architecture rules (engine-agnostic)
1. **The rules engine has no graphics code.** It takes `(state, action)` and returns the new state plus a list of events. It owns dice, movement, gold, weapon activation, double activation, enemy attacks, hazards, hero life and win/lose.
2. **A seeded RNG** is passed into the engine, so games are reproducible and testable.
3. **The view layer** only renders state and plays VFX for the engine's events, and sends player actions to the engine.
4. **Everything is data-driven:** elements, weapons, combos, gear, enemies, levels, dialogue. The element list will grow, so never hard-code Water, Air or Shock in logic.
5. **Mini-games** implement a common `MiniGame` interface and are placeholders for now.
6. State is serializable and saved locally.
7. Write a **balance simulator** (bot plays thousands of levels) early to tune gold, damage and round limits.

## Commands
- Run the game: open `project.godot` in Godot 4.3+ and press F5.
- Rules tests: `godot --headless --path . -s tests/test_engine.gd`
- UI smoke test: `godot --headless --path . -s tests/test_ui_smoke.gd` (ignore "mesh_get_surface_count" noise from the no-graphics mode)
- Balance simulation: `godot --headless --path . -s tools/simulate.gd -- 400`
- Screenshot: `xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 540x960 -s tests/screenshot.gd -- out.png`

## Code layout
- `src/engine/game_engine.gd`: all rules. `src/engine/bot.gd`: test player. `src/ui/main.gd`: grey-box view.
- Prototype assumptions are listed in `design/13-prototype-defaults.md`.

## Definition of done
Tests pass, the game runs, design docs are updated, and a short plain-language summary is given.

## Do not
- Copy any other game's names, art, characters, text or UI.
- Add backend, ads, IAP or multiplayer until asked.
- Add large dependencies without asking.
