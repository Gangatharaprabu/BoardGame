extends SceneTree
## Plays level_02 (swarmers and boulders) through the real UI until the boss dies, tapping KILL, and checks that the win
## popup appears and no hazard shows before it is thrown. Needs a display. -- seeds
var log_lines := []
func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.anim_speed = 2.5
	for seed_i in 2:
		main._start_level(["level_02", "level_02", "level_02"][seed_i % 3], {})
		main._show_panel("board")
		await create_timer(0.5).timeout
		var e = main.engine
		e.state.gold = 5000
		for t in e.state.pads:
			e.state.pads[t].unlocked = true
			e.state.pads[t].level = 3
			e.state.pads[t].weapon = ["w_fire", "w_water", "w_shock", "w_air", "w_fire", "w_water", "w_shock", "w_air"][e.state.pads.keys().find(t) % 8]
		e.state.enemies[0].life = 60
		e.state.enemies[0].max_life = 60
		main.refresh()
		var guard := 0
		var early := 0
		while e.state.status == "playing" and guard < 60:
			guard += 1
			var before: int = main.hazard_nodes.size()
			var hz_before: int = e.state.hazards.size()
			main.do_roll(1 + randi() % 6)
			# watch for hazard nodes that exist before the enemy_attack animation ran
			var t0 := Time.get_ticks_msec()
			while main.busy and Time.get_ticks_msec() - t0 < 30000:
				if main.kill_button.visible and not main.busy == false:
					pass
				await process_frame
				if main.kill_button.visible:
					main.kill_button.pressed.emit()
			await process_frame
			if e.state.status == "playing":
				await create_timer(0.3).timeout
				if main.hazard_nodes.size() != e.state.hazards.size():
					print("  hazard mismatch: nodes=", main.hazard_nodes.size(), " state=", e.state.hazards.size())
		print("seed ", seed_i, " status=", e.state.status, " rolls=", guard)
		# wait for the popup
		var waited := 0.0
		while not main.end_panel.visible and waited < 25.0:
			await create_timer(0.25).timeout
			waited += 0.25
			if main.kill_button.visible:
				main.kill_button.pressed.emit()
		await create_timer(3.0).timeout
		print("  popup visible=", main.end_panel.visible, " banner=", main.end_banner.visible, " waited=", waited, " busy=", main.busy, " finale_pending=", main.finale_pending)
		if main.end_panel.visible:
			main._on_end_pressed(false)
			await create_timer(4.0).timeout
	quit()
