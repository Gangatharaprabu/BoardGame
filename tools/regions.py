"""One demon per region, evolving over its four nodes. Rewrites the region levels in data/enemies.json.
   python tools/regions.py    (then run the balance simulator; tune LIFE_BASE / DAMAGE / LIMIT below)"""
import json, copy

LADDER = [1.0, 1.4, 1.9, 2.6]           # life multiplier by node inside a region
STAGE_SCALE = [0.9, 1.0, 1.12, 1.3]     # model size by node

DEMONS = {
 "meadow": dict(id="d_meadow", name="Meghnad", element="shock", dmg=14, kinds=["damage", "weaken"]),
 "north":  dict(id="d_north",  name="Hima",    element="water", dmg=12, kinds=["damage", "weaken"]),
 "east":   dict(id="d_east",   name="Sand Naga", element="fire", dmg=15, kinds=["damage"]),
 "south":  dict(id="d_south",  name="Vetala",  element="air",   dmg=13, kinds=["damage", "weaken"]),
 "west":   dict(id="d_west",   name="Lohasura", element="shock", dmg=15, kinds=["damage", "weaken"]),
}
# effective life of node 1 (the ladder multiplies it); demon definitions all start at 60
LIFE_BASE = {"meadow": 60, "north": 70, "east": 70, "south": 70, "west": 135}
# per-node nudges after the ladder, found with the balance simulator
ADJ = {"north_4": 0.9}
LADDERS = {"east": [1.0, 1.3, 1.6, 1.9], "south": [1.0, 1.25, 1.5, 1.75]}
DAMAGE = {"meadow": [1.0, 1.0, 1.0, 1.0], "north": [1.1, 1.1, 1.15, 1.2], "east": [1.1, 1.1, 1.0, 0.7],
          "south": [1.1, 1.1, 1.15, 1.1], "west": [1.3, 1.35, 1.4, 1.5]}
LIMIT = {"meadow": [20, 24, 34, 52], "north": [34, 38, 40, 52], "east": [38, 40, 52, 56],
         "south": [42, 60, 70, 80], "west": [44, 54, 56, 62]}

SW = {"kind": "swarmer", "first": 2, "every": 5, "count": [2, 3], "maxAlive": 4}
SH = lambda first, every: {"kind": "shielder", "first": first, "every": every, "count": [1, 1], "maxAlive": 1}
# per node: title, threats (for the briefing), minions, hazardKinds, powers, boulderChance, narrative
NODES = {
 "meadow": [
  ("Pup", [], [], [], {}, None, "A small storm-imp wakes in the meadow. It throws sparks at the path ahead."),
  ("Horned", ["swarmers", "boulders"], [SW], [], {}, 0.15, "Horns have grown. It hurls boulders at your towers and calls imps that nibble them."),
  ("Armoured", ["swarmers", "boulders", "shields"], [SW, SH(3, 10)], [], {}, 0.15, "A stone breastplate and a shield bearer protect it. Break the guard first."),
  ("Storm Lord", ["swarmers", "boulders", "shields", "biters"], [SW, SH(3, 10), {"kind": "biter", "first": 3, "every": 7, "count": [1, 1], "maxAlive": 1}], [], {}, 0.15, "The storm lord is full grown. A makara gnaws your towers while imps swarm.")],
 "north": [
  ("Cold", ["frost"], [], ["freeze"], {}, None, "Hima's breath freezes the path. A frozen tile means no gold on your next step."),
  ("Furred", ["frost", "shields"], [SH(2, 8)], ["freeze"], {}, None, "A fur mantle and a yeti guard. Nothing hurts Hima while the guard stands."),
  ("Plated", ["frost", "shields", "plates"], [SH(3, 9)], ["freeze"], {"plates": {"water": 40}}, None, "An ice plate grows on its chest. Water towers do nothing until it cracks."),
  ("Ice Titan", ["frost", "shields", "plates"], [SH(3, 10)], ["freeze"], {"plates": {"fire": 45, "water": 45, "shock": 45}}, None, "Hima is a titan now, in three plates of ice. Crack them all.")],
 "east": [
  ("Hatchling", ["scorch"], [], ["scorch"], {}, None, "The naga hatchling spits embers. Land in one and you burn for two rolls."),
  ("Burrower", ["scorch", "burrow"], [], ["scorch"], {"burrow": True}, None, "It dives under the sand every other roll and cannot be hurt there."),
  ("Charger", ["scorch", "burrow", "charge"], [], ["scorch"], {"burrow": True, "charge": {"damage": 2}}, None, "It surfaces with a red ring on one tower, and slams it the roll after."),
  ("Naga King", ["scorch", "burrow", "charge", "bombers", "blockers"], [{"kind": "bomber", "first": 3, "every": 6, "count": [1, 1], "maxAlive": 1}, {"kind": "blocker", "first": 1, "every": 10, "count": [1, 1], "maxAlive": 1}], ["scorch"], {"burrow": True, "charge": {"damage": 2}}, None, "The king has bombers and a stone guardian on the path.")],
 "south": [
  ("Haunt", ["flyers"], [{"kind": "flyer", "first": 2, "every": 6, "count": [1, 2], "maxAlive": 2}], [], {}, None, "Hawks circle the haunted wood and dive at your towers. Only Air and Shock towers hit them."),
  ("Floating", ["flyers", "airborne"], [{"kind": "flyer", "first": 2, "every": 7, "count": [1, 1], "maxAlive": 1}], [], {"airborne": {"altitude": 14, "groundRolls": 5}}, None, "The Vetala floats. Ground towers cannot reach it until Air and Shock towers bring it down."),
  ("Mender", ["flyers", "airborne", "healers"], [{"kind": "flyer", "first": 2, "every": 7, "count": [1, 1], "maxAlive": 1}, {"kind": "healer", "first": 2, "every": 9, "count": [1, 1], "maxAlive": 1}], [], {"airborne": {"altitude": 18, "groundRolls": 5}}, None, "A lotus healer mends it every roll. Silence the healer."),
  ("Wind Wraith", ["flyers", "airborne", "healers", "poison"], [{"kind": "flyer", "first": 3, "every": 8, "count": [1, 1], "maxAlive": 1}, {"kind": "healer", "first": 3, "every": 10, "count": [1, 1], "maxAlive": 1}], ["poison"], {"airborne": {"altitude": 22, "groundRolls": 5}}, None, "Poison clouds drift onto your towers. When it crashes, hit it with everything.")],
 "west": [
  ("Rusted", ["rust"], [], ["rust"], {}, None, "Lohasura's breath rusts towers. Land beside a rusting tower to scrape it off."),
  ("Forge", ["rust", "waves"], [{"pool": ["swarmer", "bomber", "biter"], "first": 2, "every": 6, "count": [2, 3], "maxAlive": 3}], ["rust"], {}, None, "The forge spits waves of minions."),
  ("Cycling", ["rust", "waves", "cycle"], [{"pool": ["swarmer", "bomber", "biter"], "first": 2, "every": 7, "count": [2, 2], "maxAlive": 3}], ["rust"], {"cycle": True, "cycleEvery": 3}, None, "Its element changes every few rolls. Bring two."),
  ("Colossus", ["rust", "waves", "phases"], [{"pool": ["swarmer", "bomber", "biter"], "first": 3, "every": 8, "count": [2, 2], "maxAlive": 3}], ["rust"], {"phases": True, "armour": 0.6, "cycleEvery": 3}, None, "Three phases: armour, a cycling element, then an enraged double attack.")],
}

d = json.load(open('data/enemies.json'))
ids = {l['id'] for l in d['levels']}
# the old multi-demon test levels stay available to the engine tests
if 'lab_two' not in ids:
    for old, new in (('level_02', 'lab_two'), ('level_03', 'lab_three')):
        l = copy.deepcopy(next(x for x in d['levels'] if x['id'] == old))
        l['id'] = new; l['region'] = 'lab'; l['index'] = 0
        d['levels'].append(l)
d['enemies'] = [e for e in d['enemies'] if not e['id'].startswith('d_')]
for rid, m in DEMONS.items():
    d['enemies'].append({"id": m['id'], "name": m['name'], "element": m['element'], "life": 60,
        "attack": {"tilesPerRoll": 2, "kinds": m['kinds'], "damage": m['dmg'], "durationRolls": 1, "weakenFactor": 0.5}})
for l in d['levels']:
    rid = l['region']
    if rid not in DEMONS:
        continue
    i = int(l['index'])
    title, threats, minions, hz, powers, boulder, narrative = NODES[rid][i]
    l['enemies'] = [DEMONS[rid]['id']]
    l['threats'] = threats
    l['minions'] = copy.deepcopy(minions)
    l['hazardKinds'] = list(hz)
    l['narrative'] = narrative
    l['demon'] = {"stage": i + 1, "title": title, "scale": STAGE_SCALE[i], "powers": powers, "boss": bool(powers) or i == 3}
    l.pop('boulderChance', None)
    if boulder:
        l['boulderChance'] = boulder
    scale = LIFE_BASE[rid] / 60.0 * LADDERS.get(rid, LADDER)[i]
    l['lifeScale'] = round(scale * ADJ.get(l['id'], 1.0), 3)
    l['damageScale'] = DAMAGE[rid][i]
    l['roundLimit'] = LIMIT[rid][i]
    l['threatsNew'] = [t for t in threats if i == 0 or t not in NODES[rid][i - 1][1]]
    for k in ('lifeScale', 'damageScale'):
        if l[k] == 1.0:
            l.pop(k)
d['minions']['healer']['healPct'] = 0.03
d['minions']['swarmer'].update({"chipChance": 0.12, "lifespan": 6})
json.dump(d, open('data/enemies.json', 'w'), indent=2)
print("ok", len(d['levels']), "levels")
