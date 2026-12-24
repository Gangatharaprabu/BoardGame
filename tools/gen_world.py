#!/usr/bin/env python3
"""Generates data/world.json: the world map's geometry (five regions, gates, routes, decoration, ghost islands)
plus its rules (gate levels, key cost, XP). Run:  python3 tools/gen_world.py
The game only reads the JSON; edit the RULES block below to tune the rules, re-run to change the shapes."""
import json, math, random, os

W, H = 2360, 3080
COLS, ROWS = 3, 3
X0, X1, Y0, Y1 = 400, 1960, 400, 2680
cw = (X1 - X0) / COLS
rh = (Y1 - Y0) / ROWS
R = random.Random(11)

RULES = {"xpPerStart": 25, "levelBase": 100, "levelGrowth": 1.5, "keyCost": 1, "keyOffers": [{"keys": 1, "gold": 500, "level": 1}, {"keys": 3, "gold": 1300, "level": 4}, {"keys": 5, "gold": 2000, "level": 8}], "startRegion": "meadow"}
# id -> (cell, name, biome, gate level to open, blurb)
REGIONS = {
    "meadow": ((1, 1), "Meadow Vale", "meadow", 0, "Where your journey starts"),
    "north": ((1, 0), "Frostpeak", "snow", 3, "Snowy peaks, north of Meadow Vale"),
    "east": ((2, 1), "Sunscorch Dunes", "desert", 5, "Sandy desert, east of Meadow Vale"),
    "south": ((1, 2), "Whispering Woods", "forest", 8, "Deep forest, south of Meadow Vale"),
    "west": ((0, 1), "Iron Peaks", "rock", 12, "Rocky highlands, west of Meadow Vale"),
}
GHOSTS = [(250, 500, 230), (2150, 520, 240), (230, 2520, 250), (2130, 2560, 230), (1180, 150, 200), (1180, 2950, 200), (120, 1540, 180), (2250, 1540, 190)]

corner = {}
for j in range(ROWS + 1):
    for i in range(COLS + 1):
        jx = R.uniform(-46, 46); jy = R.uniform(-50, 50)
        if i in (0, COLS): jx *= 1.6
        if j in (0, ROWS): jy *= 1.2
        corner[(i, j)] = (X0 + i * cw + jx, Y0 + j * rh + jy)
edges = {}
def edge(a, b):
    if (a, b) in edges: return edges[(a, b)]
    if (b, a) in edges: return edges[(b, a)][::-1]
    (x1, y1), (x2, y2) = corner[a], corner[b]
    outer = (a[0] == b[0] and a[0] in (0, COLS)) or (a[1] == b[1] and a[1] in (0, ROWS))
    amp = 60 if outer else 36
    dx, dy = x2 - x1, y2 - y1; L = math.hypot(dx, dy); nx, ny = -dy / L, dx / L
    pts = [(x1, y1)]
    n = 9
    for k in range(1, n):
        t = k / n; o = R.uniform(-amp, amp) + amp * .5 * math.sin(t * 9 + R.random() * 6)
        pts.append((x1 + dx * t + nx * o, y1 + dy * t + ny * o))
    pts.append((x2, y2)); edges[(a, b)] = pts; return pts
def cellpoly(c, r):
    a = edge((c, r), (c + 1, r)); b = edge((c + 1, r), (c + 1, r + 1)); d = edge((c + 1, r + 1), (c, r + 1)); e = edge((c, r + 1), (c, r))
    return a + b[1:] + d[1:] + e[1:-1]
def inside(p, x, y):
    n = len(p); ins = False; j = n - 1
    for i in range(n):
        xi, yi = p[i]; xj, yj = p[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi: ins = not ins
        j = i
    return ins
def rnd_in(p, rr, margin=0):
    xs = [q[0] for q in p]; ys = [q[1] for q in p]
    for _ in range(300):
        x = rr.uniform(min(xs), max(xs)); y = rr.uniform(min(ys), max(ys))
        if inside(p, x, y) and all(inside(p, x + dx, y + dy) for dx, dy in ((margin, 0), (-margin, 0), (0, margin), (0, -margin))): return x, y
    return (sum(xs) / len(xs), sum(ys) / len(ys))
def blob(x, y, rx, ry, rr, n=16, j=.28, samples=6):
    pts = []
    for i in range(n):
        a = i / n * 6.283; f = 1 + rr.uniform(-j, j); pts.append((x + math.cos(a) * rx * f, y + math.sin(a) * ry * f))
    out = []
    for i in range(n):
        p0 = ((pts[i - 1][0] + pts[i][0]) / 2, (pts[i - 1][1] + pts[i][1]) / 2); c = pts[i]; p1 = ((pts[i][0] + pts[(i + 1) % n][0]) / 2, (pts[i][1] + pts[(i + 1) % n][1]) / 2)
        for s in range(samples):
            t = s / samples
            out.append(((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p1[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p1[1]))
    return out
def smooth(pts, per=10):
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[max(i - 1, 0)]; p1 = pts[i]; p2 = pts[i + 1]; p3 = pts[min(i + 2, len(pts) - 1)]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6); c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        for s in range(per):
            t = s / per; mt = 1 - t
            out.append((mt ** 3 * p1[0] + 3 * mt * mt * t * c1[0] + 3 * mt * t * t * c2[0] + t ** 3 * p2[0], mt ** 3 * p1[1] + 3 * mt * mt * t * c1[1] + 3 * mt * t * t * c2[1] + t ** 3 * p2[1]))
    out.append(pts[-1]); return out
def wob(a, b, rd, amt=.16):
    mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2; dx, dy = b[0] - a[0], b[1] - a[1]; L = math.hypot(dx, dy) + 1e-6
    o = rd.uniform(-amt, amt) * L; return (mx - dy / L * o, my + dx / L * o)
def rd2(pts): return [[round(x, 1), round(y, 1)] for x, y in pts]

regions = []
by_cell = {}
for rid, (cell, name, biome, glv, blurb) in REGIONS.items():
    c, r = cell
    poly = cellpoly(c, r)
    rb = random.Random(c * 13 + r * 5 + 2)
    cx = sum(q[0] for q in poly) / len(poly); cy = sum(q[1] for q in poly) / len(poly)
    # pois: a town, four lairs, a chest and (mostly) a mini-game flag; lairs are ordered into a route
    rr = random.Random(c * 31 + r * 7 + 5)
    town = (cx + rr.uniform(-20, 20), cy + rr.uniform(-10, 20))
    taken = [town]
    lairs = []
    for _ in range(4):
        for _t in range(80):
            x, y = rnd_in(poly, rr, 34)
            if all(math.hypot(x - a, y - b) > 90 for a, b in taken): break
        lairs.append((x, y)); taken.append((x, y))
    extras = {}
    for kind in ("chest", "mini"):
        for _t in range(80):
            x, y = rnd_in(poly, rr, 30)
            if all(math.hypot(x - a, y - b) > 70 for a, b in taken): break
        extras[kind] = (x, y); taken.append((x, y))
    order = []; cur = town; rest = lairs[:]
    while rest:
        nx = min(rest, key=lambda q: math.hypot(q[0] - cur[0], q[1] - cur[1])); rest.remove(nx); order.append(nx); cur = nx
    chain = [town] + order
    rd = random.Random(c * 7 + r * 3 + 9)
    route = []
    for i in range(len(chain) - 1):
        a, b = chain[i], chain[i + 1]
        route.append(rd2(smooth([a, wob(a, b, rd), b])))
    sides = []
    for kind, q in extras.items():
        near = min(chain, key=lambda t: math.hypot(t[0] - q[0], t[1] - q[1]))
        sides.append(rd2(smooth([near, wob(near, q, rd, .2), q])))
    plateaus = []
    for _ in range(4):
        x, y = rnd_in(poly, rb, 60); rx = rb.uniform(90, 170); ry = rx * rb.uniform(.55, .8)
        rings = [rd2(blob(x + q * 4, y - q * 2, rx * (1 - q * .16), ry * (1 - q * .16), rb, 14, .2, 4)) for q in range(1, 6)]
        plateaus.append({"poly": rd2(blob(x, y, rx, ry, rb)), "rings": rings})
    lakes = []
    if biome != "desert":
        x, y = rnd_in(poly, rb, 60); lakes.append(rd2(blob(x, y, rb.uniform(40, 70), rb.uniform(25, 40), rb)))
    specks = []
    for _ in range(140):
        x, y = rnd_in(poly, rb, 6); specks.append([round(x), round(y), round(rb.uniform(3, 8), 1)])
    reg = {"id": rid, "name": name, "biome": biome, "blurb": blurb, "gateLevel": glv, "cell": [c, r], "poly": rd2(poly), "center": [round(cx), round(cy)],
           "town": rd2([town])[0], "lairs": rd2(order), "chest": rd2([extras["chest"]])[0], "mini": rd2([extras["mini"]])[0],
           "route": route, "sides": sides, "plateaus": plateaus, "lakes": lakes, "speckles": specks, "neighbours": []}
    regions.append(reg); by_cell[(c, r)] = reg

gates = []
mead = by_cell[(1, 1)]
for reg in regions:
    if reg["id"] == "meadow": continue
    reg["neighbours"] = ["meadow"]; mead["neighbours"].append(reg["id"])
    shared = [p for p in mead["poly"] if any(abs(p[0] - q[0]) < 1 and abs(p[1] - q[1]) < 1 for q in reg["poly"])]
    g = (sum(p[0] for p in shared) / len(shared), sum(p[1] for p in shared) / len(shared)) if shared else ((mead["center"][0] + reg["center"][0]) / 2, (mead["center"][1] + reg["center"][1]) / 2)
    t1 = mead["town"]; t2 = reg["town"]
    rr_ = random.Random(reg["cell"][0] * 5 + reg["cell"][1])
    road = rd2(smooth([t1, wob(t1, g, rr_, .1), g, wob(g, t2, rr_, .1), t2]))
    gates.append({"region": reg["id"], "pos": [round(g[0]), round(g[1])], "road": road})

ghosts = []
for (gx, gy, gr) in GHOSTS:
    g = random.Random(int(gx + gy))
    ghosts.append({"pos": [gx, gy], "poly": rd2(blob(gx, gy, gr * 1.15, gr * .85, g, 18, .22, 4))})

out = {"size": [W, H], "rules": RULES, "regions": regions, "gates": gates, "ghosts": ghosts}
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "world.json")
json.dump(out, open(path, "w"), separators=(",", ":"))
print("wrote", os.path.normpath(path), os.path.getsize(path) // 1024, "KB")
