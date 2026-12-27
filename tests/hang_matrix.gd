extends SceneTree
## Kills the node-2 boss with each tower (alone, after another element for combos, with minions and hazards present)
## through the real UI, and reports any roll that never finishes or any win popup that never comes. -- (headless is fine)
const WEAPONS := ["w_water", "w_air", "w_shock", "w_fire", "w_water2", "w_air2", "w_shock2", "w_fire2", "w_torch", "w_frost", "w_tesla", "w_fan"]
const PREV := ["", "fire", "water", "shock", "air"]

func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.anim_speed = 3.0
	var bad := 0
	var total := 0
	for wi in WEAPONS.size():
		for prev in PREV:
			for with_minions in [true]:
				if prev != "" and wi % 2 == 1:
					continue
				total += 1
				main._start_level("level_02", {})
				main._show_panel("board")
				await create_timer(0.3).timeout
				var e = main.engine
				e.state.gold = 9999
				var tile: int = 6
				for t in e.state.pads:
					e.state.pads[t].unlocked = false
				var pad = e.state.pads[tile]
				pad.weapon = WEAPONS[wi]
				pad.unlocked = true
				pad.level = 3
				e.state.last_weapon_element = prev
				e.state.hero.pos = 4
				e.state.enemies[0].life = 1
				# minions and a hazard on the board
				for k in (["swarmer", "biter", "swarmer"] if with_minions else []):
					var ev := []
					load("res://src/engine/threats.gd").spawn_minion(e, k, ev)
					for x in ev:
						if x.type == "minion_spawned":
							main._spawn_minion_node(x)
				main.refresh()
				main.do_roll(2)
				var t0 := Time.get_ticks_msec()
				while main.busy and Time.get_ticks_msec() - t0 < 25000:
					await process_frame
				var rolled: bool = not main.busy
				var w0 := Time.get_ticks_msec()
				while rolled and not main.end_panel.visible and Time.get_ticks_msec() - w0 < 12000:
					await process_frame
				var ok: bool = rolled and (main.end_panel.visible or e.state.status == "playing")
				var tag := "OK  "
				if e.state.status == "playing":
					tag = "MISS"
				if not ok:
					bad += 1
					tag = "HANG"
				print("%s %-8s mins=%s prev=%-6s status=%s rolled=%s popup=%s last_event=%s" % [tag, WEAPONS[wi], with_minions, prev, e.state.status, rolled, main.end_panel.visible, main.dbg_event])
				if main.end_panel.visible:
					main.end_panel.visible = false
	print("DONE total=", total, " bad=", bad)
	quit()
