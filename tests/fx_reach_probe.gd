extends SceneTree
## Fires every tower at every pad level (and every combo) at the boss and reports how close the effect gets to the enemy.
## Run:  godot --headless --path . -s tests/fx_reach_probe.gd

func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 4.0
	root.add_child(main)
	await process_frame
	await process_frame
	main.engine.state.gold = 999999
	for t in GameEngine.pad_tiles():
		main.press_pad(t)
	var weapons: Array = main.data.weapons.weapons.map(func(w): return w.id)
	var elems := ["fire", "water", "air", "shock"]
	var jobs: Array = []
	for tile in GameEngine.pad_tiles():
		for w in weapons:
			for lv in [1, 3, 5]:
				jobs.append({"w": w, "lv": lv, "prev": "", "tile": tile})
	for a in elems:
		for b in elems:
			if a < b:
				for lv in [1, 5]:
					for tile in GameEngine.pad_tiles():
						jobs.append({"w": main.data.weapons.weapons.filter(func(x): return x.element == a)[0].id, "lv": lv, "prev": b, "tile": tile})
	for j in jobs:
		var w: String = j.w
		var tile: int = j.tile
		main.hero.position = main.tile_pos(tile)
		var el: String = main.engine.weapon_def(w).element
		main.pads[tile].weapon = main.pads[tile].weapon
		var base := {}
		for c in main.get_children():
			base[c] = true
		var aim: Vector3 = main.enemy_nodes[0].node.position + Vector3(0, 1.0, 0)
		var hero_p: Vector3 = main.hero.position + Vector3(0, 1.0, 0)
		var ev := {"type": "weapon_fire", "tile": tile, "weapon": w, "element": el, "level": j.lv, "multiplier": 1.0, "double": j.prev != "",
			"weakened": false, "prev_element": j.prev, "combo": "x", "role": "ground", "targets": [0], "minion_targets": []}
		var st := {"min_t": 1e9, "min_h": 1e9, "done": false}
		main._play_fire(ev).connect(func(): pass) if false else null
		var run := func():
			await main._play_fire(ev)
			st.done = true
		run.call()
		var frames := 0
		while not st.done and frames < 1500:
			frames += 1
			await process_frame
			for c in main.get_children():
				if base.has(c) or not (c is Node3D):
					continue
				var p: Vector3 = (c as Node3D).global_position
				st.min_t = minf(st.min_t, p.distance_to(aim))
				st.min_h = minf(st.min_h, p.distance_to(hero_p))
		print("PROBE t%02d %-9s L%d %-6s min_to_enemy=%.2f min_to_hero=%.2f frames=%d%s" % [tile, w, j.lv, j.prev, st.min_t, st.min_h, frames, "  <<< FAR" if st.min_t > 1.8 else ""])
		await create_timer(0.3).timeout
	print("PROBE done")
	quit()
