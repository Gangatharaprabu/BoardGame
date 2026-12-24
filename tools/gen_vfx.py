#!/usr/bin/env python3
"""Writes data/vfx.json: which look each tower attack uses at each pad level (1 to 5) and for each combo.
Edit the tables below and run:  python3 tools/gen_vfx.py
The kinds and their numbers are explained in src/ui/tower_fx.gd."""
import json, os
V = lambda **k: dict(kind="volley", **k)
W = {
 "w_water": [V(n=6, gap=.05, size=.13, secs=.42, arc=1.8),
             V(n=18, gap=.03, size=.09, secs=.38, arc=.9, jit=.12),
             V(n=3, gap=.12, size=.3, secs=.8, arc=3.0, jit=.3),
             dict(kind="erupt", n=3, gap=.18, shape="jet", height=3.0, burst=1.4),
             dict(kind="rain", n=9, gap=.07, shape="ball", cloud=True, size=.16)],
 "w_water2": [dict(kind="orb", size=.55, secs=.6, arc=2.8),
              dict(kind="wave", h=1.0, w=1.8, secs=.7),
              dict(kind="orb", size=.4, swirl=True, secs=.5, arc=1.6),
              dict(kind="boomerang", size=.4, bend=2.2, secs=.5),
              dict(kind="drop", shape="column", height=9.0, delay=.25)],
 "w_air": [V(n=3, fan=.45, spear=.95, secs=.3, arc=.7, gap=.09),
           V(n=3, fan=.6, size=.22, secs=.35, arc=.3, gap=.1, jit=.1),
           V(n=6, gap=.05, size=.1, secs=.6, arc=1.0, jit=.5),
           V(n=3, fan=.5, spear=.95, secs=.8, arc=6.5, gap=.1),
           dict(kind="corkscrew", amp=.6, turns=3.0, size=.2, secs=.6)],
 "w_air2": [dict(kind="tornado"),
            dict(kind="disc", size=.75, secs=.55),
            dict(kind="wave", h=.8, w=2.2, alpha=.45, secs=.6),
            dict(kind="erupt", n=1, shape="updraft"),
            dict(kind="orbit_launch", n=4, disc=True)],
 "w_shock": [V(n=1, spear=1.5, secs=.3, arc=.5, jit=0.0),
             dict(kind="bolt", flickers=4, width=.16),
             V(n=3, gap=.12, size=.2, secs=.5, arc=1.6, jit=.4),
             dict(kind="ground_bolt"),
             dict(kind="bounce", hops=3, size=.24, secs=.7)],
 "w_shock2": [dict(kind="drop", shape="bolt", delay=.3, width=.26),
              dict(kind="bolt", forks=4, flickers=2, width=.26),
              dict(kind="rain", shape="bolt", n=3, gap=.28, cloud=True, aim=True),
              dict(kind="rain", shape="bolt", n=5, gap=.08),
              dict(kind="beam_sweep", secs=.6)],
 "w_fire": [dict(kind="orb", size=.42, arc=2.4, core=True, secs=.55),
            V(n=18, gap=.03, size=.1, secs=.4, arc=.6, jit=.15),
            V(n=9, gap=.045, size=.09, secs=.55, arc=2.5, jit=.5),
            dict(kind="ground_run", size=.38, secs=.8, hops=5),
            V(n=1, size=.35, secs=.75, arc=5.5, jit=0.0)],
 "w_fire2": [dict(kind="drop", shape="ball", size=.75, height=11.0, dx=3.0, dz=3.0, secs=.38, delay=.3),
             dict(kind="wave", h=1.1, w=1.8, secs=.7),
             dict(kind="corkscrew", snake=True, amp=.7, turns=2.2, size=.3, secs=.75),
             dict(kind="erupt", n=6, line=True, gap=.08, shape="jet", height=4.0, burst=1.8),
             V(n=1, size=.5, secs=.8, arc=7.0, jit=0.0)],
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
