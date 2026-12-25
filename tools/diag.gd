extends SceneTree
## Why do games on a level end? godot --headless --path . -s tools/diag.gd -- level_02 60
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var data := GameEngine.load_data()
	var reasons := {}
	var broken := 0.0
	var gold_spent_repair := 0.0
	for s in int(a[1]):
		var e := GameEngine.new(data)
		e.new_game(a[0], s + 1)
		while e.state.status == "playing":
			Bot.spend(e)
			for ev in e.roll():
				if ev.type == "pad_broken":
					broken += 1
				if ev.type == "game_lost":
					reasons[ev.reason] = int(reasons.get(ev.reason, 0)) + 1
				if ev.type == "game_won":
					reasons["won"] = int(reasons.get("won", 0)) + 1
	print(a[0], " ", reasons, " pads broken per game ", broken / float(a[1]))
	quit()
