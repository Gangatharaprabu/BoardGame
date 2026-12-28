extends SceneTree
## Probe: plays a few rolls of a level while Godot's movie writer records frames.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --write-movie /out/probe.avi --fixed-fps 30 -s tests/clip_probe.gd -- level_id
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	main._start_level(a[0], {})
	for i in 20:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 99999
	for t in [1, 4, 6]:
		main.engine.unlock_pad(t, true)
	main.refresh()
	for i in 4:
		main.do_roll()
		while main.busy:
			await process_frame
	quit()
