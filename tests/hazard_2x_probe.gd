extends SceneTree
## Plays many random games and checks that landing on a 2X tile that holds a hazard never arms the 2X bonus.
## Run:  godot --headless --path . -s tests/hazard_2x_probe.gd
func _init() -> void:
	var data := GameEngine.load_data()
	var landings := 0
	var bad := 0
	var armed_total := 0
	for lv in data.enemies.levels:
		for seed_v in 12:
			var e := GameEngine.new(data)
			e.new_game(lv.id, seed_v + 1)
			e.state.hero.life = 100000
			e.state.gold = 100000
			for t in GameEngine.pad_tiles():
				e.unlock_pad(t)
			var guard := 0
			while e.state.status == "playing" and guard < 60:
				guard += 1
				var before: Array = e.state.hazards.keys()
				e.state.hero.life = 100000
				var ev: Array = e.roll()
				var pos: int = e.state.hero.pos
				if e.multiplier_tiles().has(pos) and before.has(pos):
					landings += 1
					if ev.any(func(x): return x.type == "multiplier_armed"):
						bad += 1
						print("BAD: level ", lv.id, " seed ", seed_v + 1, " roll ", guard, " tile ", pos)
				armed_total += ev.filter(func(x): return x.type == "multiplier_armed").size()
	print("H2X landings on hazard 2X tiles: ", landings, " armed wrongly: ", bad, " (2X armed overall: ", armed_total, ")")
	quit()
