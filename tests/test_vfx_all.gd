extends SceneTree
## Plays every tower look and every combo look once and checks that each one finishes. Run:
##   godot --headless --path . -s tests/test_vfx_all.gd

func _init() -> void:
	var main: Node3D = load("res://src/ui/main.tscn").instantiate()
	main.anim_speed = 60.0
	root.add_child(main)
	for i in 6:
		await process_frame
	var tfx: TowerFx = main.tfx
	var from := Vector3(-5, 1.2, 0)
	var one: Array = [Vector3(1, 1, 0)]
	var three: Array = [Vector3(0, 1, -1.5), Vector3(1, 1, 0), Vector3(0, 1, 1.5)]
	var jobs: Array = []
	for w in tfx.specs.weapons:
		var el: String = main.engine.weapon_def(w).element
		for lvl in 5:
			jobs.append({"name": "%s L%d" % [w, lvl + 1], "spec": tfx.specs.weapons[w][lvl], "el": el, "el2": "", "targets": one})
			if lvl == 0:
				jobs.append({"name": "%s L1 x3" % w, "spec": tfx.specs.weapons[w][lvl], "el": el, "el2": "", "targets": three})
	for k in tfx.specs.combos:
		var pr: PackedStringArray = k.split("+")
		for v in 3:
			var sp: Dictionary = tfx.specs.combos[k][v]
			jobs.append({"name": "combo %s #%d" % [k, v + 1], "spec": sp, "el": pr[0], "el2": pr[1], "targets": three if sp.get("area", false) else one})
	var bad := 0
	for j in jobs:
		var st := {"done": false}
		tfx.deliver(j.spec, from, j.targets, j.el, j.el2, func(): st.done = true)
		var guard := 0
		while not st.done and guard < 400:
			guard += 1
			await process_frame
		if not st.done:
			bad += 1
			print("DID NOT FINISH: ", j.name)
	print("tower looks played: %d, unfinished: %d" % [jobs.size(), bad])
	quit()
