extends SceneTree
func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	main._cheat_node2()
	for i in 5:
		await process_frame
	print("CHEAT level=", main.level_id, " gold=", main.engine.state.gold, " label=", main.gold_label.text, " panel=", main.panel)
	quit()
