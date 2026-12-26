extends SceneTree
## Every tower shot at pad levels 1 to 5, two frames each. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var ids := ["w_fire", "w_fire2", "w_water", "w_water2", "w_shock", "w_shock2", "w_air", "w_air2", "w_torch", "w_frost", "w_tesla", "w_fan"]
	var from: Vector3 = main.tile_pos(1) + Vector3(0, 1.4, 0)
	var aims: Array = []
	for e in main.enemy_nodes:
		aims.append(e.node.position + Vector3(0, 1.0, 0))
	var only: Array = []
	if OS.get_cmdline_user_args().size() > 1:
		only = OS.get_cmdline_user_args()[1].split(",")
	for id in ids:
		if not only.is_empty() and not only.has(id):
			continue
		var el: String = main.engine.weapon_def(id).element
		for lv in range(1, 6):
			var spec: Dictionary = main.tfx.weapon_spec(id, lv)
			var st := {"done": false}
			main.tfx.deliver(spec, from, aims, el, "", func(): st.done = true)
			await create_timer(0.5).timeout
			root.get_viewport().get_texture().get_image().save_png("%s/t_%s_%d_a.png" % [out, id, lv])
			await create_timer(0.55).timeout
			root.get_viewport().get_texture().get_image().save_png("%s/t_%s_%d_b.png" % [out, id, lv])
			var g := 0
			while not st.done and g < 200:
				g += 1
				await process_frame
			await create_timer(1.2).timeout
	quit()
