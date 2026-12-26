extends SceneTree
## Screenshots every tab: board, shop, towers, map, a map sheet. Needs a display. -- outdir
func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	main.engine.state.gold = 1200
	for i in 20:
		await process_frame
	_shot(out + "/tab_board.png")
	main._show_panel("shop")
	for i in 10:
		await process_frame
	_shot(out + "/tab_shop.png")
	main._show_panel("towers")
	for i in 14:
		await process_frame
	_shot(out + "/tab_towers.png")
	main._show_panel("map")
	for i in 14:
		await process_frame
	_shot(out + "/tab_map.png")
	var m: MapScreen = main.map_screen
	m.show_region_sheet("north")
	for i in 10:
		await process_frame
	_shot(out + "/tab_map_sheet.png")
	m.close_sheet()
	m.show_lair_sheet("meadow", 1)
	for i in 10:
		await process_frame
	_shot(out + "/tab_map_lair.png")
	quit()


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
