extends SceneTree
## Saves screenshots of the Map screen: zoomed out, mid zoom, zoomed in, the unlock card (short and ready). Needs a display:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_map.gd -- /path/to/outdir

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp"
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 8:
		await process_frame
	main.engine.state.gold = 1200
	main._show_panel("map")
	var m: MapScreen = main.map_screen
	for i in 12:
		await process_frame
	_shot(out + "/map_far.png")
	m.set_zoom(0.55)
	m.center = m.hero_spot()
	m._apply_camera()
	for i in 6:
		await process_frame
	_shot(out + "/map_mid.png")
	m.set_zoom(1.2)
	m.center = m.hero_spot()
	m._apply_camera()
	for i in 6:
		await process_frame
	_shot(out + "/map_near.png")
	m.set_zoom(0.3)
	m.center = Vector2(1180, 1540)
	m._apply_camera()
	m.show_region_sheet("north")
	for i in 8:
		await process_frame
	_shot(out + "/map_unlock_short.png")
	main.profile.level = 3
	main.profile.keys = 1
	m.show_region_sheet("north")
	for i in 8:
		await process_frame
	_shot(out + "/map_unlock_ready.png")
	m.show_lair_sheet("meadow", 0)
	for i in 8:
		await process_frame
	_shot(out + "/map_lair.png")
	m.close_sheet()
	m._do_open("north")
	for i in 90:
		await process_frame
	_shot(out + "/map_opened.png")
	main._show_panel("shop")
	for i in 8:
		await process_frame
	_shot(out + "/shop.png")
	quit()


func _shot(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
