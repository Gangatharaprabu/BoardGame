class_name CratesGame
extends MiniGame
## Corner 15: six crates, tap one. Good ones are yours at once; a bad one ends the game. The things that happen on the
## board (a hazard, a minion bite, a repair) play after the popup closes.


func handles() -> Array:
	return ["crates_offer"]


func play(e: Dictionary) -> void:
	var engine = main.engine
	var world := []
	var infos := []
	var popup_types := ["crates_over", "crates_paid", "crate_opened"]
	if skip_popups():
		var evs := Crates.pick(engine, 0)
		if evs[0].type != "error":
			infos.append(evs[0])
			world.append_array(evs.filter(func(x): return not popup_types.has(x.type)))
		Crates.finish(engine)
	else:
		var pop := CratesPopup.new().setup(int(e.count), int(e.again_cost))
		main.ui_root.add_child(pop)
		var finished := false
		while not finished:
			var act: int = await pop.action
			if act < 0:
				pop.reveal_rest(Crates.finish(engine)[0].items)
				break
			var evs2 := Crates.pick(engine, act)
			if evs2[0].type == "error":
				pop.enable_taps()
				continue
			var info: Dictionary = evs2[0]
			infos.append(info)
			world.append_array(evs2.filter(func(x): return not popup_types.has(x.type)))
			main.refresh()
			await pop.open_crate(act, info)
			var over := evs2.filter(func(x): return x.type == "crates_over")
			if not over.is_empty():
				pop.reveal_rest(over[0].items)
				finished = true
			else:
				pop.ask_again(Crates.can_pick(engine))
		await pop.closed
		pop.queue_free()
	for info in infos:
		if str(info.kind) == "good":
			if int(info.get("gold", 0)) > 0:
				main._gold_add(int(info.gold))
				main._reward_popup(main.hero.position + Vector3(0, 1.6, 0), "res://assets/ui/icon_coin.png", "+%d" % int(info.gold), Color("ffd400"), 0.8)
			else:
				main.vfx.float_text(main.hero.position + Vector3(0, 2.4, 0), str(info.name).to_upper(), Color("b6ff2e"), 44)
		else:
			var word: String = {"freeze": "FROZEN", "burn": "BURNING", "weaken": "WEAKENED"}.get(str(info.id), "")
			if word != "":
				main.vfx.float_text(main.hero.position + Vector3(0, 2.4, 0), word, Color("ff6b6b"), 52)
	main.refresh()
	if not world.is_empty():
		await main._play(world)
		main._in_playback = true
	await main._wait(0.3)
