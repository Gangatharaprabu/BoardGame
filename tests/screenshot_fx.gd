extends SceneTree
## Frames from the middle of the new effects: tower activation, the demon's throw, a summon, a hit reaction.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility -s tests/screenshot_fx.gd -- /out/dir level_id
var out := ""


func shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("%s/fx_%s.png" % [out, name])


func wait(sec: float) -> void:
	await create_timer(sec).timeout


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 1.0
	root.add_child(main)
	for i in 6:
		await process_frame
	main._start_level(a[1], {})
	for i in 4:
		await process_frame
	var s: Dictionary = main.engine.state
	s.gold = 99999
	for pair in [[1, 3], [4, 1], [6, 5], [9, 2]]:
		main.engine.unlock_pad(pair[0], true)
		s.pads[pair[0]].level = pair[1]
	main.refresh()
	for i in 20:
		await process_frame
	# 1. the hero stands on tile 4 and the tower there activates
	s.hero.pos = 4
	main.hero.position = main.tile_pos(4)
	main._play_fire({"tile": 4, "element": "fire", "double": false, "weapon": s.pads[4].weapon, "prev_element": "", "multiplier": 1.0, "damage": 5, "targets": []})
	await wait(0.35)
	shot("1_tower")
	await wait(2.5)
	# 2. the demon winds up and throws
	main._play_enemy_attack({"enemy": 0, "hazards": [{"tile": 7, "element": "fire", "kind": "damage", "tier": 0}, {"tile": 8, "element": "fire", "kind": "scorch", "tier": 0}]})
	await wait(0.35)
	shot("2_windup")
	await wait(0.45)
	shot("3_throw")
	await wait(2.5)
	# 3. a summon
	for u in 3:
		main._spawn_minion_node({"kind": "swarmer", "tile": -1, "pad": -1, "uid": 900 + u, "life": 3})
		await wait(0.5)
	shot("4_summon")
	await wait(1.5)
	main._spawn_minion_node({"kind": "swarmer", "tile": -1, "pad": -1, "uid": 910, "life": 3})
	await wait(1.6)
	shot("5_cluster")
	# 4. a damaged and a broken tower
	Threats.damage_pad(main.engine, 4, 1, "test", [])
	Threats.damage_pad(main.engine, 6, 9, "test", [])
	main.refresh()
	await wait(2.0)
	shot("6_damaged")
	quit()
