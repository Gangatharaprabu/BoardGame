class_name PlayerProfile
extends RefCounted
## The player across levels: level and XP (earned every time the hero passes Start), keys (spent to open
## map regions) and which regions are open. Pure rules, no UI, so it can be tested on its own.

var level := 1
var player_name := "Hero"
var claimed: Array = []  # levels whose gift has been collected
var xp := 0
var keys := 0
var unlocked: Array = []
var rules: Dictionary
var regions: Dictionary = {}  # id -> region definition from data/world.json


func _init(world: Dictionary) -> void:
	rules = world.rules
	for r in world.regions:
		regions[r.id] = r
	unlocked = [rules.startRegion]


## XP needed to go from `lv` to the next level: base, then growing by a fixed factor.
func xp_needed(lv: int = level) -> int:
	return int(round(float(rules.levelBase) * pow(float(rules.levelGrowth), lv - 1)))


## Hero bonus earned from the player level: a fraction (0.09 = +9%) added to hero attack and life.
func bonus(lv: int = level) -> float:
	return float(rules.get("bonusPerLevel", 0.0)) * float(lv - 1)


## The gift for reaching level `lv`: {"gold", "scrolls", "sundust", "cards": {tower id: n}}; empty when there is none.
func reward_for(lv: int) -> Dictionary:
	return rules.get("levelRewards", {}).get(str(lv), {})


## A level's gift can be collected once you have reached the level and not yet taken it.
func can_claim(lv: int) -> bool:
	return lv >= 2 and lv <= level and not claimed.has(lv) and not reward_for(lv).is_empty()


## Marks the gift as collected and returns it (empty when it cannot be collected). The caller pays it out.
func claim(lv: int) -> Dictionary:
	if not can_claim(lv):
		return {}
	claimed.append(lv)
	return reward_for(lv)


func unclaimed_count() -> int:
	var n := 0
	for lv in range(2, level + 1):
		if can_claim(lv):
			n += 1
	return n


## The region this level opens (its gate level), or "" when it opens none.
func region_at(lv: int) -> String:
	for id in regions:
		if int(regions[id].gateLevel) == lv and lv > 0:
			return String(regions[id].name)
	return ""


## Sets the name: trimmed, cut to the allowed length; an empty name is refused (returns false).
func set_name(n: String) -> bool:
	var t := n.strip_edges().left(int(rules.get("maxNameLength", 14)))
	if t == "":
		return false
	player_name = t
	return true


## Adds XP and returns how many levels were gained.
func add_xp(amount: int) -> int:
	xp += amount
	var gained := 0
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		gained += 1
	return gained


func is_open(id: String) -> bool:
	return unlocked.has(id)


## A region can be opened when it touches an open region, the player is high enough and has the key(s).
func can_open(id: String) -> bool:
	return open_problem(id) == ""


## Why a region can't be opened yet ("" when it can).
func open_problem(id: String) -> String:
	if is_open(id):
		return "Already open"
	var r: Dictionary = regions[id]
	var touches := false
	for n in r.neighbours:
		if is_open(n):
			touches = true
	if not touches:
		return "Open a neighbouring region first"
	var need_lv := int(r.gateLevel)
	var need_keys := int(rules.keyCost)
	if level < need_lv and keys < need_keys:
		return "Reach level %d and get a key to open this region" % need_lv
	if level < need_lv:
		return "Reach level %d to open this region" % need_lv
	if keys < need_keys:
		return "You need a key to open this region"
	return ""


func open_region(id: String) -> bool:
	if not can_open(id):
		return false
	keys -= int(rules.keyCost)
	unlocked.append(id)
	return true


## Key offers in the Shop: each needs a minimum player level and costs gold.
func offers() -> Array:
	return rules.keyOffers


func offer_problem(i: int, gold: int) -> String:
	var o: Dictionary = rules.keyOffers[i]
	if level < int(o.level):
		return "Reach level %d" % int(o.level)
	if gold < int(o.gold):
		return "Not enough gold"
	return ""


## Buys offer `i`; returns the gold spent (0 when it can't be bought).
func buy_keys(i: int, gold: int) -> int:
	if offer_problem(i, gold) != "":
		return 0
	var o: Dictionary = rules.keyOffers[i]
	keys += int(o.keys)
	return int(o.gold)
