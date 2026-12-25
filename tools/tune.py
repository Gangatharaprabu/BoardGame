"""Sets per-level numbers in data/enemies.json: python tools/tune.py   (edit TABLE, then run the simulator)"""
import json
TABLE = {
 # id: (lifeScale, damageScale, roundLimit)
 "level_01": (1.0, 1.0, None), "level_02": (1.0, 1.0, 24), "level_03": (1.0, 1.0, 34), "level_04": (1.0, 1.0, 52),
 "north_1": (1.2, 1.1, None), "north_2": (1.25, 1.1, None), "north_3": (1.3, 1.15, None), "north_4": (1.45, 1.2, 52),
 "east_1": (1.6, 1.1, None), "east_2": (1.65, 1.1, None), "east_3": (1.1, 1.05, 52), "east_4": (1.25, 1.1, 56),
 "south_1": (2.3, 1.2, None), "south_2": (2.3, 1.2, None), "south_3": (2.3, 1.25, None), "south_4": (1.3, 1.2, 60),
 "west_1": (2.6, 1.3, None), "west_2": (2.5, 1.35, 54), "west_3": (2.4, 1.4, 56), "west_4": (2.2, 1.5, 62),
}
d = json.load(open('data/enemies.json'))
for l in d['levels']:
    life, dmg, lim = TABLE[l['id']]
    l.pop('lifeScale', None); l.pop('damageScale', None)
    if life != 1.0: l['lifeScale'] = life
    if dmg != 1.0: l['damageScale'] = dmg
    if lim: l['roundLimit'] = lim
for l in d['levels']:
    if l['id'] in ('level_03', 'level_04'): l['boulderChance'] = 0.15
d['minions']['swarmer']['chipChance'] = 0.12
for l in d['levels']:
    for m in l.get('minions', []):
        if m.get('kind') == 'swarmer': m['count'] = [2, 3]; m['maxAlive'] = 4
for e in d['enemies']:
    if e['id'] == 'e_vetala': e['life'] = 100; e['powers']['airborne']['altitude'] = 30; e['powers']['airborne']['groundRolls'] = 5
json.dump(d, open('data/enemies.json', 'w'), indent=2)
b = json.load(open('data/board.json')); b['padHp'] = 4; json.dump(b, open('data/board.json', 'w'), indent=2)
