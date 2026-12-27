extends SceneTree
func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main.anim_speed = 1.0
	var e = main.engine
	for k in ["swarmer", "biter", "blocker", "shielder", "bomber", "healer", "flyer"]:
		var ev := []
		load("res://src/engine/threats.gd").spawn_minion(e, k, ev)
		for x in ev:
			if x.type == "minion_spawned":
				main._spawn_minion_node(x)
	await create_timer(0.5).timeout
	var en: Dictionary = main.enemy_nodes[0]
	var t0 := Time.get_ticks_usec()
	main._spawn_model_parts(en.node, 2.1)
	print("boss parts ms: ", (Time.get_ticks_usec() - t0) / 1000.0)
	var tot := 0.0
	var n := 0
	for uid in main.minion_nodes.keys():
		var t1 := Time.get_ticks_usec()
		main._spawn_model_parts(main.minion_nodes[uid].node, 1.0)
		tot += (Time.get_ticks_usec() - t1) / 1000.0
		n += 1
	print("minions: ", n, " total ms: ", tot, " pieces alive: ", main.finale_parts.size())
	quit()
