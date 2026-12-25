extends SceneTree
## One clean board screenshot with a few towers built. Needs a display.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_board.gd -- /out/dir
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 99999
	for pair in [[1, 3], [4, 1], [6, 5], [9, 2], [11, 4], [14, 3]]:
		main.engine.unlock_pad(pair[0], true)
		s.pads[pair[0]].level = pair[1]
	s.chest_ready_at[2] = s.rolls_used + 3
	main._sync_chests()
	main.refresh()
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/chest_cool.png")
	quit()
