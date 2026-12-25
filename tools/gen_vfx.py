#!/usr/bin/env python3
"""Writes data/vfx.json: which look each tower attack uses at each pad level (1 to 5) and for each combo.
Edit the tables below and run:  python3 tools/gen_vfx.py
The kinds and their numbers are explained in src/ui/tower_fx.gd."""
import json, os
V = lambda **k: dict(kind="volley", **k)
T = lambda obj, **k: dict(kind="throw", obj=obj, **k)
W = {
 "w_fire":   [T("fireball", scale=.8), T("fireball"), T("bomb"), T("bomb", scale=1.2), T("meteor")],
 "w_fire2":  [T("bomb", scale=1.2), T("bomb", scale=1.4), T("meteor", scale=.9), T("meteor"), T("meteor", scale=1.2)],
 "w_water":  [T("flask", scale=.9), T("flask"), T("barrel"), T("barrel", scale=1.2), T("cannonball")],
 "w_water2": [T("barrel", scale=1.1), T("barrel", scale=1.3), T("cannonball"), T("cannonball", scale=1.2), T("cannonball", scale=1.4)],
 "w_shock":  [T("bolt"), T("bolt", n=3), T("javelin"), T("javelin", n=2), T("thunderbolt")],
 "w_shock2": [T("javelin", scale=1.2), T("javelin", n=3), T("thunderbolt", scale=.9), T("thunderbolt"), T("thunderbolt", scale=1.2)],
 "w_air":    [T("arrow"), T("arrow", n=3), T("axe"), T("axe", scale=1.2), T("windlance")],
 "w_air2":   [T("axe", scale=1.2), T("axe", n=2), T("windlance", scale=.9), T("windlance"), T("windlance", scale=1.2)],
}
C = {
 "shock+water": [dict(kind="corkscrew", els=["water", "shock"], dual=True, amp=.5, turns=2.0, size=.22, secs=.6),
                 dict(kind="wave", els=["water", "shock"], zap=True, h=1.0, w=1.8, secs=.7),
                 dict(kind="drop", els=["water", "shock"], shape="ball", size=.6, then_bolt=True, height=9.0, dx=0.5, dz=0.5, secs=.4, delay=.2)],
 "air+fire": [dict(kind="tornado", els=["fire", "air"], area=True),
              dict(kind="rain", els=["fire", "air"], area=True, n=16, gap=.05, size=.14, shape="ball"),
              dict(kind="wave", els=["fire", "air"], area=True, h=1.1, w=2.2, secs=.8)],
 "air+water": [dict(kind="wave", els=["ice", "air"], area=True, h=1.3, w=2.6, alpha=.4, secs=.8),
               V(els=["ice", "water"], area=False, n=8, spear=.7, secs=.35, arc=1.2, jit=.4, gap=.04),
               dict(kind="erupt", els=["ice", "air"], n=6, line=True, gap=.08, shape="spike")],
 "fire+water": [dict(kind="collide", els=["fire", "water"], area=True),
                dict(kind="erupt", els=["steam", "water"], area=True, at_each=True, n=1, shape="jet", height=3.2, burst=1.6),
                dict(kind="swell", els=["fire", "water"], area=True)],
 "air+shock": [dict(kind="chain", els=["shock", "air"], area=True),
               dict(kind="chain", els=["shock", "air"], area=True, ball=True),
               dict(kind="web", els=["shock", "air"], area=True)],
 "fire+shock": [dict(kind="beam", els=["plasma", "shock"]),
                dict(kind="corkscrew", els=["fire", "shock"], dual=True, core="plasma", amp=.35, turns=3.0, size=.14, core_size=.3, secs=.7),
                dict(kind="orbit_launch", els=["fire", "shock"], n=2, disc=False, orbit=.5)],
}
out = {"_note": "Level 1 to 5 of a pad picks entry 1 to 5. Combos use comboLevels to pick the variant.", "comboLevels": [1, 3, 5], "weapons": W, "combos": C}
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "vfx.json")
json.dump(out, open(path, "w"), indent=1)
print("wrote", os.path.normpath(path))
