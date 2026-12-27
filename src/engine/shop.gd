class_name Shop
extends RefCounted
## The store's rules, with no UI so they can be tested on their own. Every call changes a GameEngine's wallet
## (gold, scrolls, spray = "sundust", tower cards) and returns {"ok", "error", "spent", "gain"}.
## Real-money packs are a test purchase for now: they grant the contents without charging.

var cfg: Dictionary
var weapons: Array
var starter_bought := false
var offers_bought := {}  # tower id -> true, for today's card offers
var offers_day := -1


func _init(data: Dictionary) -> void:
	cfg = data.shop
	weapons = data.weapons.weapons


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "error": msg, "spent": {}, "gain": {}}


static func _done(spent: Dictionary, gain: Dictionary) -> Dictionary:
	return {"ok": true, "error": "", "spent": spent, "gain": gain}


## Pays out a gift (gold, scrolls, sundust, cards of towers) straight into the wallet, e.g. a level-up reward.
static func grant(e: GameEngine, gift: Dictionary) -> Dictionary:
	var gain := {}
	for k in ["gold", "scrolls", "sundust"]:
		if int(gift.get(k, 0)) > 0:
			e.state[k] = int(e.state[k]) + int(gift[k])
			gain[k] = int(gift[k])
	var cards := []
	for id in gift.get("cards", {}):
		var found := add_cards_to(e.state.towers, id, int(gift.cards[id]))
		cards.append({"id": id, "n": int(gift.cards[id]), "found": found})
	if not cards.is_empty():
		gain["cards"] = cards
	return _done({}, gain)


func weapon(id: String) -> Dictionary:
	for w in weapons:
		if w.id == id:
			return w
	return {}


## Adds `n` cards to a towers dictionary (the engine's, or a saved carry). A tower that is not found yet is found
## by its first card. Returns true when this found it.
static func add_cards_to(towers: Dictionary, id: String, n: int, max_level := 99) -> bool:
	if not towers.has(id) or n <= 0:
		return false
	var t: Dictionary = towers[id]
	var found := false
	if int(t.level) <= 0:
		t.level = 1
		found = true
		n -= 1
	t.cards = int(t.cards) + n
	return found


func _pay(e: GameEngine, gold: int, spray: int) -> String:
	if e.state.gold < gold:
		return "Not enough gold"
	if e.state.sundust < spray:
		return "Not enough spray"
	e.state.gold -= gold
	e.state.sundust -= spray
	return ""


# ------------------------------------------------------------------ packs (real money, test purchase)

func pack(id: String) -> Dictionary:
	for p in cfg.packs:
		if p.id == id:
			return p
	return {}


func buy_pack(e: GameEngine, id: String) -> Dictionary:
	var p := pack(id)
	if p.is_empty():
		return _fail("Unknown pack")
	if bool(p.get("once", false)) and starter_bought:
		return _fail("Already bought")
	var cards := []
	for tid in p.cards:
		var found := add_cards_to(e.state.towers, tid, int(p.cards[tid]))
		cards.append({"id": tid, "n": int(p.cards[tid]), "found": found})
	e.state.gold += int(p.gold)
	e.state.sundust += int(p.sundust)
	e.state.scrolls += int(p.scrolls)
	if bool(p.get("once", false)):
		starter_bought = true
	return _done({}, {"gold": int(p.gold), "sundust": int(p.sundust), "scrolls": int(p.scrolls), "cards": cards})


func buy_currency_pack(e: GameEngine, kind: String, id: String) -> Dictionary:
	for s in cfg.spraySizes if kind == "sundust" else cfg.scrollSizes:
		if s.id == id:
			e.state[kind] += int(s.amount)
			return _done({}, {kind: int(s.amount), "cards": []})
	return _fail("Unknown pack")


# ------------------------------------------------------------------ exchanges (spray for gold or scrolls)

func exchange_gold(e: GameEngine, id: String) -> Dictionary:
	for x in cfg.goldForSpray:
		if x.id == id:
			var err := _pay(e, 0, int(x.spray))
			if err != "":
				return _fail(err)
			e.state.gold += int(x.gold)
			return _done({"sundust": int(x.spray)}, {"gold": int(x.gold), "cards": []})
	return _fail("Unknown exchange")


func exchange_scrolls(e: GameEngine, id: String) -> Dictionary:
	for x in cfg.scrollsForSpray:
		if x.id == id:
			var err := _pay(e, 0, int(x.spray))
			if err != "":
				return _fail(err)
			e.state.scrolls += int(x.scrolls)
			return _done({"sundust": int(x.spray)}, {"scrolls": int(x.scrolls), "cards": []})
	return _fail("Unknown exchange")


# ------------------------------------------------------------------ tower card offers (gold or spray)

## Today's card offers: one tower per element, rotating with the day. `day` is days since 1970.
func card_offers(day: int) -> Array:
	if day != offers_day:
		offers_day = day
		offers_bought = {}
	var out := []
	var els := ["water", "air", "shock", "fire"]
	for i in els.size():
		var of: Array = weapons.filter(func(w): return w.element == els[i])
		var w: Dictionary = of[(day + i) % of.size()]
		var t2 := int(w.get("tier", 1)) > 1
		var o: Dictionary = cfg.cardOffer
		out.append({"id": w.id, "element": els[i], "amount": int(o.amount),
			"gold": int(o.tier2Gold) if t2 else int(o.gold), "spray": int(o.tier2Spray) if t2 else int(o.spray),
			"bought": offers_bought.has(w.id)})
	return out


func buy_offer(e: GameEngine, day: int, id: String, with_spray: bool) -> Dictionary:
	for o in card_offers(day):
		if o.id == id:
			if o.bought:
				return _fail("Sold out today")
			var err := _pay(e, 0 if with_spray else int(o.gold), int(o.spray) if with_spray else 0)
			if err != "":
				return _fail(err)
			offers_bought[id] = true
			var found := add_cards_to(e.state.towers, id, int(o.amount))
			var spent := {"sundust": int(o.spray)} if with_spray else {"gold": int(o.gold)}
			return _done(spent, {"cards": [{"id": id, "n": int(o.amount), "found": found}]})
	return _fail("Not on offer today")


# ------------------------------------------------------------------ bags (gold or spray)

## Weights per tower of an element: tier 2 towers are rarer.
## The fixed cards of an element bag: every base tower of the element gets bag.base, every tier-2 tower bag.tier2.
func bag_cards(element: String) -> Dictionary:
	var out := {}
	for tier2 in [false, true]:
		for w in weapons:
			if w.element == element and (int(w.get("tier", 1)) > 1) == tier2:
				out[w.id] = int(cfg.bag.tier2) if tier2 else int(cfg.bag.base)
	return out


func open_bag(e: GameEngine, element: String, with_spray: bool) -> Dictionary:
	var counts := bag_cards(element)
	if counts.is_empty():
		return _fail("Unknown bag")
	var gold := 0 if with_spray else int(cfg.bag.gold)
	var spray := int(cfg.bag.spray) if with_spray else 0
	var err := _pay(e, gold, spray)
	if err != "":
		return _fail(err)
	var cards := []
	for id in counts:
		var found := add_cards_to(e.state.towers, id, int(counts[id]))
		cards.append({"id": id, "n": int(counts[id]), "found": found})
	var spent := {"sundust": spray} if with_spray else {"gold": gold}
	return _done(spent, {"cards": cards})
