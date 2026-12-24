extends SceneTree
## Saves a board screenshot with a tower card on a tile and a swapped-in tower. Needs a display (see screenshot_towers.gd).
func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	var s: Dictionary = main.engine.state
	s.towers.w_water2.level = 1
	main.engine.equip_tower("w_water2", 0)
	s.gold = 500
	main.engine.unlock_pad(1, true)
	main.engine.unlock_pad(4, true)
	s.card_tile = 7
	s.card_tower = "w_fire2"
	main.refresh()
	for i in 20:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(out + "/board_card.png")
	print("saved")
	quit()
