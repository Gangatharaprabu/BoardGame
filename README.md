# BoardGame (working title)

A solo, narrated, 3D board game in a magical land. Roll a dice around the board, earn gold, unlock and upgrade weapons that auto-fire when you land on them, and defeat the enemies in the middle before they defeat your hero.

- Design docs: [`/design`](design/)
- Game content as data: [`/data`](data/)
- AI-assistant instructions: [`CLAUDE.md`](CLAUDE.md)

## Play the prototype
1. Install **Godot 4.3 or newer** (standard version, not .NET) from godotengine.org.
2. Get this project onto your computer (clone it, or download the ZIP of this branch from GitHub).
3. Open Godot, click **Import**, pick the `project.godot` file in this folder, then press **F5** (or the play button).
4. Tap the round pads beside the board to unlock weapons, tap the gear buttons to upgrade your hero, then press **ROLL**.

Grey-box art on purpose: this prototype is for testing gameplay. See [`design/13-prototype-defaults.md`](design/13-prototype-defaults.md) for the rules it uses.

## Web build
`python3 tools/build_web.py /path/to/godot build/web` exports the web version (needs Godot 4.3 and its Web export templates). Web uses Godot's Compatibility renderer and a portrait frame.

## Tests and balance
```
godot --headless --path . -s tests/test_engine.gd        # rules tests
godot --headless --path . -s tests/test_ui_smoke.gd      # plays the scene through the UI code
godot --headless --path . -s tools/simulate.gd -- 400    # bot balance simulation
```

## Status
First playable prototype (grey-box). See [`design/11-scope.md`](design/11-scope.md) for the MVP and [`design/12-open-questions.md`](design/12-open-questions.md) for what is undecided. Engine: Godot 4, targeting Android and iOS.
