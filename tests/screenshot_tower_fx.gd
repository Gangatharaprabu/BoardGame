extends SceneTree
## Saves a mid-flight screenshot of a few tower looks. Needs a display:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_tower_fx.gd -- /out/dir

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 0.35
	root.add_child(main)
	for i in 8:
		await process_frame
	var tfx: TowerFx = main.tfx
	var pad: Vector3 = main.tile_pos(4) + Vector3(0, 1.2, 0)
	var targets: Array = []
	for en in main.enemy_nodes:
		targets.append(en.node.position + Vector3(0, 1.0, 0))
	var jobs := [["w2_L2", tfx.specs.weapons.w_water2[1], "water", ""], ["w2_L5", tfx.specs.weapons.w_water2[4], "water", ""],
		["s2_L3", tfx.specs.weapons.w_shock2[2], "shock", ""], ["f2_L4", tfx.specs.weapons.w_fire2[3], "fire", ""],
		["steam1", tfx.specs.combos["fire+water"][0], "fire", "water"], ["frost3", tfx.specs.combos["air+water"][2], "ice", "air"]]
	for j in jobs:
		tfx.deliver(j[1], pad, targets, j[2], j[3], func(): pass)
		for i in int(j[1].get("shot", 7)):
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(out + "/fx_" + j[0] + ".png")
		print("saved ", j[0])
		for i in 20:
			await process_frame
	quit()
