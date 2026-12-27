extends SceneTree
## Counts what the finale creates, second by second, with the real UI (headless). Prints nodes, particles, lights, stains.
func _snap(tag: String, main: Node) -> void:
	var parts := 0
	var lights := 0
	var meshes := 0
	var stack := [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CPUParticles3D or n is GPUParticles3D:
			parts += 1
		elif n is OmniLight3D:
			lights += 1
		elif n is MeshInstance3D:
			meshes += 1
		stack.append_array(n.get_children())
	print("%-14s nodes=%d meshes=%d particles=%d lights=%d stains=%d held=%d objs=%d fps=%d" % [tag, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), meshes, parts, lights, main.vfx._stains, get_nodes_in_group("held_stain").size(), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.TIME_FPS))])

func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.anim_speed = 1.0
	var e = main.engine
	for k in ["swarmer", "biter", "blocker"]:
		var ev := []
		load("res://src/engine/threats.gd").spawn_minion(e, k, ev)
		for x in ev:
			if x.type == "minion_spawned":
				main._spawn_minion_node(x)
	await create_timer(0.8).timeout
	e.state.enemies[0].life = 0
	e.state.status = "won"
	main.busy = true
	await main._play([{"type": "enemy_defeated", "enemy": 0, "sundust": 5}])
	main.busy = false
	main.refresh()
	main._check_end()
	_snap("before kill", main)
	main.kill_button.pressed.emit()
	for i in 24:
		await create_timer(0.25).timeout
		_snap("t=%.2f" % ((i + 1) * 0.25), main)
		if main.end_panel.visible and i > 4:
			print("   popup visible, dim=", main.end_dim.modulate.a)
	quit()
