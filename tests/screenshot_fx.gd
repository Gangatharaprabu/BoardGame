extends SceneTree
## Plays each weapon's attack and saves a strip of frames per weapon.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_fx.gd -- /out/dir [weapon_id ...] [hazard:fire ...]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp"
	var items: Array = []
	for i in range(1, args.size()):
		items.append(args[i])
	if items.is_empty():
		items = ["w_water", "w_water2", "w_shock", "w_shock2", "w_air", "w_air2", "w_fire", "w_fire2"]
	for item in items:
		var main: Node3D = load("res://src/ui/main.tscn").instantiate()
		root.add_child(main)
		for i in 4:
			await process_frame
		main.engine.state.gold = 1000
		var eng = main.engine
		for e in eng.state.enemies:
			e.life = 9999
			e.max_life = 9999
		if item.begins_with("hazard:"):
			var parts: PackedStringArray = item.substr(7).split(":")  # element[:tier|weaken]
			var wk: bool = parts.size() > 1 and parts[1] == "weaken"
			eng.state.hazards[3] = {"kind": "weaken" if wk else "damage", "element": parts[0], "damage": 20, "weaken": 0.5,
				"tier": int(parts[1]) if parts.size() > 1 and not wk else 0, "remaining": 3}
			for h in [1, 2]:
				eng.state.hazards[h + 6] = {"kind": "damage", "element": parts[0], "damage": 20, "tier": h, "remaining": 3}
			eng.state.hazards[9] = {"kind": "weaken", "element": parts[0], "damage": 0, "weaken": 0.5, "tier": 0, "remaining": 3}
			eng.state.hero.pos = 0
			main.refresh()
		else:
			eng.state.pads[4].weapon = item
			eng.state.pads[4].unlocked = true
			eng.state.pads[4].level = 1
			eng.state.hero.pos = 0
			main.refresh()
		Engine.time_scale = 0.12  # slow motion: the software renderer is slow, this gives one frame per ~0.05s of game time
		main.do_roll(3 if item.begins_with("hazard:") else 4)
		var shots: Array = []
		var t := 0.0
		while main.busy and t < 400.0:
			await process_frame
			t += 1.0
			shots.append(root.get_viewport().get_texture().get_image())
		var n := 0
		for im in shots:
			im.save_png("%s/%s_%03d.png" % [out, item.replace(":", "_"), n])
			n += 1
		print(item, " frames ", n, " enemy life ", eng.state.enemies[0].life, " pos ", eng.state.hero.pos, " last_fire ", main.last_fire)
		Engine.time_scale = 1.0
		main.queue_free()
		await process_frame
	quit()
