extends SceneTree
## Frames of a tower firing in the real scene. Needs a display:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_throw.gd -- /out/dir tile level [tile level ...]
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 1.0
	root.add_child(main)
	for i in 8:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 99999
	var k := 1
	while k + 1 < args.size():
		var tile := int(args[k])
		var lv := int(args[k + 1])
		k += 2
		main.engine.unlock_pad(tile, true)
		s.pads[tile].level = lv
		main.refresh()
		main.rig.position = main.tile_pos(tile) * 0.55
		for i in 12:
			await process_frame
		var w: String = s.pads[tile].weapon
		var el: String = main.engine.weapon_def(w).element
		var ev := {"type": "weapon_fire", "tile": tile, "weapon": w, "element": el, "level": lv, "multiplier": 1.0, "double": false, "weakened": false,
			"prev_element": "", "combo": "", "targets": [0]}
		main._play_fire(ev)
		for f in [0.7, 1.1, 1.5, 1.9, 2.4]:
			await create_timer(0.4 if f > 0.8 else f).timeout
			root.get_viewport().get_texture().get_image().save_png("%s/throw_%d_%d_%.1f.png" % [out, tile, lv, f])
		print("done ", tile, " ", lv)
		await create_timer(2.0).timeout
	quit()
