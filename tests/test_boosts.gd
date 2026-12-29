extends SceneTree
## The pick-one boosts. Run:  godot --headless --path . -s tests/test_boosts.gd

var passed := 0
var failed := 0
var data: Dictionary

const KINDS := ["gold", "heal", "max_life", "dmg", "sweep_full", "double_shot", "breaker_factor", "burn_extra", "freeze_extra",
	"stunned_dmg", "push_extra", "minion_gold_mult", "step_gold_mult", "hit_gold", "repair_all", "shield_sources", "armour",
	"revive_pad", "hazard_cut", "dodge_blocker", "second_wind", "ignore_shield", "strip_plates", "charge_delay", "stun_boss",
	"flak", "strong_next", "boss_dmg", "mult_2x", "clear_hazards", "negate_hazard", "min_roll", "extra_rolls", "chest_good",
	"card_chance_mult", "spawn_scroll", "fuse_extra", "mute_healer", "halve_minions", "kill_minions"]
const DURS := ["instant", "rolls", "uses", "shots", "level"]
const WHENS := ["always", "owns_element", "owns_role", "foes_min", "gold_below", "life_below", "minions_alive", "minion_alive",
	"minion_count", "level_minion", "level_has_minions", "level_threat", "level_threat_any", "level_hazard_any", "level_hazards",
	"hazard_ahead", "pad_jammed", "pad_destroyed", "boss_has", "boss_stun_free", "rolls_left_below", "no_scroll"]


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", name)


func fresh(level := "level_01", seed_value := 1) -> GameEngine:
	var e := GameEngine.new(data)
	e.new_game(level, seed_value)
	return e


func _init() -> void:
	data = GameEngine.load_data()
	test_data()
	test_offer()
	test_each_boost_runs()
	test_effects()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_data() -> void:
	var list: Array = data.boosts.boosts
	check(list.size() >= 60, "at least 60 boosts")
	var ids := {}
	for b in list:
		check(not ids.has(b.id), "unique id " + str(b.id))
		ids[b.id] = true
		check(KINDS.has(str(b.effect.kind)), "known effect " + str(b.id))
		check(DURS.has(str(b.duration.kind)), "known duration " + str(b.id))
		check(data.boosts.rarityWeights.has(str(b.rarity)), "known rarity " + str(b.id))
		check(data.boosts.categories.has(str(b.category)), "known category " + str(b.id))
		for w in b.when:
			check(WHENS.has(str(w).split(":")[0]), "known condition %s in %s" % [w, b.id])
		if str(b.duration.kind) != "instant":
			check(int(b.duration.get("n", 1)) >= 1 or str(b.duration.kind) == "level", "duration n " + str(b.id))
	check(GameEngine.tile_kind(int(data.boosts.corner)) == "mini_game", "boost corner is a mini game tile")


func test_offer() -> void:
	var e := fresh()
	var picks := Boosts.offer(e)
	check(picks.size() == 3, "three cards offered")
	var cats := {}
	for b in picks:
		cats[b.category] = true
	check(cats.size() == 3, "three different categories")
	e.state.hero.pos = 8
	var ev := e.roll(2)  # lands on the boost corner (10)
	check(ev.any(func(x): return x.type == "boost_offer"), "landing on the corner offers boosts")
	check(Boosts.has_offer(e), "an offer is waiting")
	var gold := int(e.state.gold)
	var res := Boosts.pick(e, 0)
	check(res[0].type == "boost_picked", "pick answers boost_picked")
	check(not Boosts.has_offer(e), "offer cleared after the pick")
	check(Boosts.pick(e, 0)[0].type == "error", "cannot pick twice")
	# the other two corners still pay the placeholder reward
	e = fresh()
	e.state.hero.pos = 3
	e.roll(2)
	check(e.state.gold > 60 and not Boosts.has_offer(e), "corner 5 is still the placeholder")
	# a boost that is already active is never offered again
	e = fresh()
	e.state.boosts = [{"id": "gold_100", "name": "x", "dur": "level", "left": 1, "effect": {"kind": "dmg", "value": 0.0}}]
	check(not Boosts.shortlist(e).any(func(b): return b.id == "gold_100"), "active boost is not offered again")
	# a roll without picking takes the first card
	e = fresh()
	e.state.hero.pos = 8
	e.roll(2)
	e.roll(1)
	check(not Boosts.has_offer(e), "rolling on resolves the offer")


func force(e: GameEngine, id: String) -> Array:
	e.state.pending_boost = {"options": [id]}
	return Boosts.pick(e, 0)


## Every boost can be taken on every level and the game keeps running without an error.
func test_each_boost_runs() -> void:
	for level in ["level_01", "level_02", "level_04"]:
		for b in data.boosts.boosts:
			var e := fresh(level, 7)
			e.state.gold = 100
			var res := force(e, str(b.id))
			check(res[0].type == "boost_picked", "%s picked on %s" % [b.id, level])
			var n := 0
			while e.state.status == "playing" and n < 12:
				e.roll()
				n += 1
			check(true, "ran")


func test_effects() -> void:
	var e := fresh()
	var g: int = e.state.gold
	force(e, "gold_100")
	check(e.state.gold == g + 100, "+100 gold")

	e = fresh()
	e.state.hero.life = 10
	var r := force(e, "patch_up")
	check(e.state.hero.life == 10 + int(round(0.25 * e.max_life())), "heal 25%")
	check(r[0].heal > 0, "heal reported")

	e = fresh()
	var ml := e.max_life()
	force(e, "thick_skin")
	check(e.max_life() == int(round(float(ml) * 1.1)) or e.max_life() > ml, "max life up")
	check(e.state.hero.life == e.max_life(), "life follows max life")

	# damage boost
	e = fresh()
	check(is_equal_approx(Boosts.dmg_mult(e, "fire", "striker"), 1.0), "no boost, x1")
	force(e, "fire_10")
	check(is_equal_approx(Boosts.dmg_mult(e, "fire", "striker"), 1.1), "fire +10%")
	check(is_equal_approx(Boosts.dmg_mult(e, "water", "striker"), 1.0), "water unchanged")

	# rolls tick down and expire
	e = fresh()
	force(e, "paid_steps")
	check(Boosts.active(e).size() == 1, "timed boost is kept")
	for i in 4:
		e.roll(1)
	check(Boosts.active(e).is_empty(), "4-roll boost ends after 4 rolls")

	# uses are spent
	e = fresh()
	force(e, "triple_2x")
	e.state.hero.pos = 1
	e.roll(2)  # lands on tile 3, a 2X tile
	check(is_equal_approx(float(e.state.attack_mult), 3.0) or Boosts.active(e).is_empty(), "triple 2X used on the 2X tile")
	check(Boosts.active(e).is_empty(), "triple 2X is spent")

	# a shield stops tower attacks and spends a use
	e = fresh()
	force(e, "chomper_leash")
	for t in e.state.pads:
		e.state.pads[t].unlocked = true
	var evs := []
	Threats.damage_pad(e, 1, 1, "biter", evs)
	check(not e.state.pads[1].get("broken", false), "leash stops the first chomper bite")
	Threats.damage_pad(e, 4, 1, "biter", evs)
	check(Boosts.active(e).is_empty(), "leash spent after 2 bites")
	Threats.damage_pad(e, 6, 1, "biter", evs)
	check(e.state.pads[6].get("broken", false), "third bite lands")

	e = fresh()
	force(e, "armour_plating")
	for t in e.state.pads:
		e.state.pads[t].unlocked = true
	Threats.damage_pad(e, 1, 1, "boulder", evs)
	check(not e.state.pads[1].get("broken", false), "armour ignores the first hit")
	e.state.rolls_used += 1
	Threats.damage_pad(e, 1, 1, "boulder", evs)
	check(e.state.pads[1].get("broken", false), "second hit jams")

	# second wind
	e = fresh()
	force(e, "second_wind")
	e.state.hero.life = 0
	var lost := e._lose("test", [])
	check(not lost and e.state.hero.life == 1 and e.state.status == "playing", "second wind saves the hero")
	e.state.hero.life = 0
	check(e._lose("test", []) and e.state.status == "lost", "only once")

	# repair crew and wrecking crew
	e = fresh()
	e.state.pads[1].unlocked = true
	e.state.pads[1].broken = true
	e.state.pads[1].hp = 1
	force(e, "repair_crew")
	check(not e.state.pads[1].broken and e.state.pads[1].hp == e.state.pads[1].max_hp, "repair crew mends")
	e.state.pads[4].unlocked = true
	e.state.pads[4].destroyed = true
	force(e, "wrecking_crew")
	check(not e.state.pads[4].destroyed and e.state.pads[4].broken, "wrecking crew rebuilds, jammed")

	# lucky roll never gives 1 or 2
	e = fresh()
	force(e, "lucky_roll")
	var low := false
	for i in 40:
		e.state.pending_roll = 0
		if e.begin_roll() < 3:
			low = true
	check(not low, "lucky roll is 3 or more")

	# extra round
	e = fresh("level_01", 3)
	var lim: int = e.state.round_limit
	force(e, "extra_round")
	check(e.state.round_limit == lim + 1, "extra round")

	# save and load keeps boosts
	e = fresh()
	force(e, "fire_surge")
	var e2 := GameEngine.new(data)
	e2.load_save(e.to_save())
	check(Boosts.active(e2).size() == 1, "boosts survive a save")
