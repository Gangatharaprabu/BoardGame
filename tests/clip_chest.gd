extends SceneTree
## Records a chest opening (coins) while Godot's movie writer captures frames. Needs a display.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 540x960 --write-movie /out/chest.avi --fixed-fps 30 -s tests/clip_chest.gd
func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	main._start_level("level_02", {})
	for i in 20:
		await process_frame
	main.engine.data.board.chestRewards = [{"kind": "coins", "weight": 1, "gold": 120}]
	main.engine.state.hero.pos = 1
	main.engine.state.chest_ready_at.clear()
	main.hero.position = main.tile_pos(1)
	main.refresh()
	for i in 20:
		await process_frame
	main.do_roll(1)
	while main.busy:
		await process_frame
	for i in 70:
		await process_frame
	quit()
