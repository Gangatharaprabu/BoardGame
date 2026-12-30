class_name Gifts
extends RefCounted
## Pass the parcel, the corner mini game for the sender, and the gift inbox for everyone else.
## All of it lives in `state.gifts`, which carries over from level to level. There is no server yet, so the friends
## are bots that answer after a few of your rolls; the rules below do not change when real friends replace them.
##
## state.gifts = {friends, inbox, out, pending, seq}
##   pending: the parcel you are deciding about right now (or empty)
##   out:     parcels you sent that wait for a friend to answer
##   inbox:   things waiting for you to tap (parcels from friends, cuts, thank-yous)


static func cfg(e: GameEngine) -> Dictionary:
	return e.data.get("gifts", {})


static func fresh(data: Dictionary) -> Dictionary:
	var friends := []
	for f in data.gifts.friends:
		friends.append({"id": f.id, "name": f.name, "color": f.color, "level": int(f.level), "swaps": 0})
	return {"friends": friends, "inbox": [], "out": [], "pending": {}, "seq": 0}


static func g(e: GameEngine) -> Dictionary:
	return e.state.gifts


static func active(e: GameEngine) -> bool:
	return not (g(e).pending as Dictionary).is_empty()


static func inbox_count(e: GameEngine) -> int:
	return (g(e).inbox as Array).size()


static func friend(e: GameEngine, id: String) -> Dictionary:
	for f in g(e).friends:
		if f.id == id:
			return f
	return {}


## A friend who is holding a parcel from you cannot take another.
static func blocked(e: GameEngine, id: String) -> bool:
	for o in g(e).out:
		if o.to == id:
			return true
	return false


## What a parcel is worth after one more pass to this friend.
static func passed_value(e: GameEngine, prize: int, f: Dictionary) -> int:
	var c := cfg(e)
	var up := float(c.growth) + float(c.levelBonus) * float(int(f.level) - 1)
	return int(round(float(prize) * (1.0 + up)))


## The prizes of a parcel as it grows, for the ladder shown on screen (without friendship bonuses).
static func ladder(e: GameEngine, prize: int) -> Array:
	var out := [prize]
	var v := prize
	for i in int(cfg(e).maxPasses):
		v = int(round(float(v) * (1.0 + float(cfg(e).growth))))
		out.append(v)
	return out


static func _new_id(e: GameEngine) -> int:
	g(e).seq = int(g(e).seq) + 1
	return int(g(e).seq)


static func _draw_prize(e: GameEngine) -> int:
	var list: Array = cfg(e).prizes
	var total := 0.0
	for p in list:
		total += float(p.weight)
	var pick := e.rng.randf() * total
	for p in list:
		pick -= float(p.weight)
		if pick <= 0.0:
			return int(p.gold)
	return int(list[0].gold)


static func _swap(e: GameEngine, f: Dictionary) -> void:
	f.swaps = int(f.swaps) + 1
	f.level = maxi(int(f.level), 1 + int(f.swaps) / int(cfg(e).levelEvery))


# ---------------------------------------------------------------- the corner (sender)

static func start(e: GameEngine, tile: int, ev: Array) -> void:
	var prize := _draw_prize(e)
	g(e).pending = {"prize": prize, "passes": 0, "chain": []}
	ev.append({"type": "gifts_offer", "tile": tile, "prize": prize, "ladder": ladder(e, prize)})


static func keep(e: GameEngine) -> Array:
	if not active(e):
		return [e._err("No parcel to keep")]
	var prize := int(g(e).pending.prize)
	e.state.gold += prize
	g(e).pending = {}
	return [{"type": "gift_collected", "kind": "parcel", "gold": prize}]


static func pass_to(e: GameEngine, friend_id: String) -> Array:
	if not active(e):
		return [e._err("No parcel to pass")]
	var p: Dictionary = g(e).pending
	var res := _send(e, p, friend_id)
	if res[0].type != "error":
		g(e).pending = {}
	return res


## Sends a parcel (the corner one, or one from the inbox) to a friend; the friend answers after a few rolls.
static func _send(e: GameEngine, p: Dictionary, friend_id: String) -> Array:
	var f := friend(e, friend_id)
	if f.is_empty():
		return [e._err("Unknown friend")]
	if int(p.passes) >= int(cfg(e).maxPasses):
		return [e._err("This parcel cannot be passed again")]
	if blocked(e, friend_id):
		return [e._err("%s already holds a parcel from you" % f.name)]
	var value := passed_value(e, int(p.prize), f)
	var chain: Array = (p.chain as Array).duplicate()
	chain.append("you")
	var wait: Array = cfg(e).replyRolls
	g(e).out.append({"to": friend_id, "prize": value, "passes": int(p.passes) + 1, "chain": chain,
		"age": 0, "delay": e.rng.randi_range(int(wait[0]), int(wait[1]))})
	_swap(e, f)
	return [{"type": "parcel_sent", "to": f.name, "color": f.color, "prize": value, "passes": int(p.passes) + 1}]


# ---------------------------------------------------------------- the inbox

static func _add(e: GameEngine, item: Dictionary, ev: Array) -> bool:
	if inbox_count(e) >= int(cfg(e).inboxCap):
		return false
	item.id = _new_id(e)
	item.left = int(cfg(e).expireRolls[item.kind])
	g(e).inbox.append(item)
	ev.append({"type": "gift_arrived", "kind": item.kind, "from": item.from})
	return true


static func item(e: GameEngine, id: int) -> Dictionary:
	for it in g(e).inbox:
		if int(it.id) == id:
			return it
	return {}


static func _remove(e: GameEngine, id: int) -> void:
	var inbox: Array = g(e).inbox
	for i in inbox.size():
		if int(inbox[i].id) == id:
			inbox.remove_at(i)
			return


## Cuts and thank-yous: one tap.
static func collect(e: GameEngine, id: int) -> Array:
	var it := item(e, id)
	if it.is_empty() or it.kind == "parcel":
		return [e._err("Nothing to collect")]
	e.state.gold += int(it.amount)
	_remove(e, id)
	return [{"type": "gift_collected", "kind": it.kind, "gold": int(it.amount), "from": it.from}]


static func keep_item(e: GameEngine, id: int) -> Array:
	var it := item(e, id)
	if it.is_empty() or it.kind != "parcel":
		return [e._err("No such parcel")]
	e.state.gold += int(it.prize)
	_remove(e, id)
	return [{"type": "gift_collected", "kind": "parcel", "gold": int(it.prize), "from": it.from}]


static func pass_item(e: GameEngine, id: int, friend_id: String) -> Array:
	var it := item(e, id)
	if it.is_empty() or it.kind != "parcel":
		return [e._err("No such parcel")]
	var res := _send(e, it, friend_id)
	if res[0].type != "error":
		_remove(e, id)
	return res


# ---------------------------------------------------------------- time passes (called after every roll)

static func tick(e: GameEngine, ev: Array) -> void:
	var gs := g(e)
	var c := cfg(e)
	# friends answer the parcels you sent
	for o in (gs.out as Array).duplicate():
		o.age = int(o.age) + 1
		if int(o.age) >= int(o.delay):
			(gs.out as Array).erase(o)
			_answer(e, o, ev)
	# a friend sometimes starts a parcel to you
	if e.rng.randf() < float(c.spawnChance):
		var fs: Array = gs.friends
		var f: Dictionary = fs[e.rng.randi_range(0, fs.size() - 1)]
		var prize := passed_value(e, _draw_prize(e), f)
		_add(e, {"kind": "parcel", "from": f.name, "color": f.color, "prize": prize, "passes": 1, "chain": [f.name]}, ev)
	# nothing is lost: what you never open is collected for you
	for it in (gs.inbox as Array).duplicate():
		it.left = int(it.left) - 1
		if int(it.left) <= 0:
			var gold := int(it.prize) if it.kind == "parcel" else int(it.amount)
			e.state.gold += gold
			_remove(e, int(it.id))
			ev.append({"type": "gift_expired", "kind": it.kind, "from": it.from, "gold": gold})


static func _answer(e: GameEngine, o: Dictionary, ev: Array) -> void:
	var c := cfg(e)
	var f := friend(e, str(o.to))
	var passes := int(o.passes)
	var keep_p := 1.0 if passes >= int(c.maxPasses) else float((c.keepChance as Array)[mini(passes - 1, (c.keepChance as Array).size() - 1)])
	if e.rng.randf() < keep_p:
		# kept: whoever passed it on earns a cut, and the friend may say thanks
		var cut := int(round(float(o.prize) * float(c.cutPct)))
		_add(e, {"kind": "cut", "from": f.name, "color": f.color, "amount": cut, "prize": int(o.prize)}, ev)
		if e.rng.randf() < float(c.thanksChance):
			_add(e, {"kind": "thanks", "from": f.name, "color": f.color, "amount": int(c.thanksGold)}, ev)
		return
	var chain: Array = (o.chain as Array).duplicate()
	chain.append(f.name)
	if e.rng.randf() < float(c.toYouChance):
		var value := passed_value(e, int(o.prize), {"level": 1})
		_add(e, {"kind": "parcel", "from": f.name, "color": f.color, "prize": value, "passes": passes + 1, "chain": chain}, ev)
	else:
		# on to another friend, who will answer in turn
		var others := (g(e).friends as Array).filter(func(x): return x.id != f.id)
		var nxt: Dictionary = others[e.rng.randi_range(0, others.size() - 1)]
		var wait: Array = c.replyRolls
		g(e).out.append({"to": nxt.id, "prize": passed_value(e, int(o.prize), {"level": 1}), "passes": passes + 1, "chain": chain,
			"age": 0, "delay": e.rng.randi_range(int(wait[0]), int(wait[1]))})
