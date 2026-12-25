extends SceneTree
## Balance simulator. Run:
##   godot --headless --path . -s tools/simulate.gd -- 500
## A bot plays every level many times and reports win rate, so numbers in /data can be tuned.

func _init() -> void:
	var n := 300
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		n = int(args[0])
	var data := GameEngine.load_data()
	# `-- 100 plain` strips minions, threats and scaling, to see what a level was like before the variations
	if args.size() > 1 and args[1] == "plain":
		for l in data.enemies.levels:
			for k in ["minions", "threats", "hazardKinds", "lifeScale", "damageScale"]:
				l.erase(k)
	print("Bot simulation, %d games per level" % n)
	for lid in GameEngine.new(data).level_ids().filter(func(x): return not str(x).begins_with("lab_")):
		var wins := 0
		var rolls := 0
		var life := 0.0
		var doubles := 0
		for seed_value in n:
			var engine := GameEngine.new(data)
			var r := Bot.play_level(engine, lid, seed_value + 1)
			if r.status == "won":
				wins += 1
				rolls += r.rolls
				life += float(r.life) / float(r.max_life)
			doubles += r.doubles
		var avg_rolls := float(rolls) / maxf(1.0, float(wins))
		var avg_life := 100.0 * life / maxf(1.0, float(wins))
		print("%-10s win %5.1f%%   avg rolls (wins) %4.1f   avg life left (wins) %4.0f%%   doubles/game %.1f" % [
			lid, 100.0 * wins / n, avg_rolls, avg_life, float(doubles) / n])
	quit()
