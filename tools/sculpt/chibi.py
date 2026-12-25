"""Chibi vinyl-toy characters in an ancient-Indian theme: big heads, round bodies, dot eyes, bold moustaches,
chunky gold jewellery, glossy finish. Each character is a set of single-colour meshes (name -> mesh).
Units: metres, +Y up, facing +Z, feet at y=0."""
import numpy as np
import trimesh
from sculpt import Grid, smin, smax, union, mesh_of, export

SKIN = (198, 138, 96)
SKIN_D = (170, 112, 76)
BLACK = (28, 22, 24)
GOLD = (240, 184, 52)
BRONZE = (196, 120, 60)
IVORY = (250, 242, 222)
CREAM = (244, 232, 204)
RED = (200, 50, 40)
PINK = (226, 128, 110)
INDIGO = (52, 70, 140)
WOOD = (130, 86, 50)
STEEL = (200, 208, 214)


def flat(c):
    return lambda p: np.tile(np.array([c[0], c[1], c[2], 255], dtype=np.uint8), (len(p), 1))


class Char:
    def __init__(self, lo, hi, voxel=0.02):
        self.g = Grid(lo, hi, voxel)
        self.parts = {}

    def add(self, name, vol, col, faces=6000):
        f = col if callable(col) else flat(col)
        self.parts[name] = mesh_of(self.g, vol, faces, f)

    def save(self, path):
        export(path, self.parts)


def shell(g, vol, off, y0, w):
    """A band hugging a body: the body grown by `off`, cut to a slab of half-height w around y0."""
    return smax(vol - off, np.abs(g.Y - y0) - w, 0.01)


def eyes(g, y, z, x, r):
    return smin(g.sph((x, y, z), r), g.sph((-x, y, z), r), 0.01)


def mirror(f):
    """Union of f(+1) and f(-1)."""
    return smin(f(1), f(-1), 0.01)


def handlebar(g, cy, cz, k, r, droop=1.0):
    """Two arms from under the nose sweeping out and down, tips curled up. k scales the width; cz is the face surface depth."""
    pts = [(0.03, 0.0, 0.03), (0.14, -0.04, 0.0), (0.24, -0.07, -0.03), (0.31, -0.05, -0.07), (0.36, 0.04, -0.1)]
    out = None
    for s in (-1, 1):
        for a, b in zip(pts[:-1], pts[1:]):
            v = g.cap((a[0] * k * s, cy + a[1] * k * droop, cz + a[2] * k), (b[0] * k * s, cy + b[1] * k * droop, cz + b[2] * k), r, r * 0.85)
            out = v if out is None else smin(out, v, 0.02)
    return out


def hero():
    c = Char((-1.0, -0.05, -0.8), (1.0, 2.15, 0.8))
    g = c.g
    body = smin(g.ell((0, 0.62, 0), (0.5, 0.5, 0.42)), g.ell((0, 0.95, 0), (0.4, 0.3, 0.34)), 0.2)
    c.add("dhoti", smax(body, g.Y - 0.56, 0.02), CREAM)
    c.add("pleat", g.box((0, 0.25, 0.37), (0.075, 0.27, 0.03), 0.03), (200, 60, 40))
    c.add("sash", shell(g, body, 0.035, 0.58, 0.06), RED)
    chest = smax(body, 0.56 - g.Y, 0.02)
    head = g.ell((0, 1.3, 0.02), (0.55, 0.5, 0.5))
    skin = smin(chest, head, 0.12)
    for s in (-1, 1):
        skin = smin(skin, g.cap((0.46 * s, 0.9, 0.0), (0.6 * s, 0.55, 0.12), 0.115, 0.1), 0.06)
        skin = smin(skin, g.sph((0.62 * s, 0.5, 0.14), 0.12), 0.04)
        skin = smin(skin, g.sph((0.55 * s, 1.28, 0.0), 0.11), 0.03)
        skin = smin(skin, g.cap((0.2 * s, 0.3, 0.0), (0.2 * s, 0.08, 0.02), 0.13, 0.12), 0.05)
    c.add("skin", skin, SKIN, 9000)
    c.add("nose", g.sph((0, 1.21, 0.5), 0.075), SKIN_D)
    c.add("blush", mirror(lambda s: g.ell((0.32 * s, 1.18, 0.37), (0.085, 0.06, 0.04))), PINK)
    c.add("sandals", mirror(lambda s: g.ell((0.2 * s, 0.05, 0.1), (0.15, 0.06, 0.22))), WOOD)
    c.add("eyes", eyes(g, 1.3, 0.455, 0.2, 0.068), BLACK)
    c.add("brows", mirror(lambda s: g.cap((0.1 * s, 1.43, 0.47), (0.3 * s, 1.465, 0.39), 0.026)), BLACK)
    tache = handlebar(g, 1.15, 0.48, 0.85, 0.05)
    c.add("moustache", tache, BLACK)
    hair_region = np.minimum(1.5 - g.Y, g.Z + 0.1)
    c.add("hair", smax(g.ell((0, 1.3, 0.0), (0.585, 0.54, 0.54)), hair_region, 0.02), BLACK)
    c.add("knot", g.sph((0, 1.8, -0.02), 0.17), BLACK)
    c.add("headband", smax(g.ell((0, 1.3, 0.0), (0.59, 0.55, 0.55)), np.abs(g.Y - 1.5) - 0.04, 0.01), GOLD)
    c.add("knot_ring", g.torus((0, 1.66, -0.02), 0.11, 0.025), GOLD)
    c.add("earrings", mirror(lambda s: g.sph((0.62 * s, 1.18, 0.0), 0.04)), GOLD)
    nl = shell(g, chest, 0.03, 0.86, 0.035)
    nl2 = shell(g, chest, 0.045, 0.76, 0.03)
    c.add("necklace", smin(nl, nl2, 0.01), GOLD)
    c.add("pendant", g.ell((0, 0.74, 0.4), (0.07, 0.07, 0.03)), (40, 170, 160))
    shawl = smax(body - 0.045, np.abs((g.X * 0.75 + (g.Y - 0.8) * 0.66)) - 0.1, 0.01)
    shawl = smax(shawl, 0.3 - g.Y, 0.01)
    c.add("shawl", shawl, INDIGO)
    c.add("cape", g.ell((0, 0.78, -0.42), (0.42, 0.5, 0.06)), RED)
    c.add("armlets", mirror(lambda s: shell(g, g.cap((0.46 * s, 0.9, 0.0), (0.6 * s, 0.55, 0.12), 0.115, 0.1), 0.02, 0.8, 0.03)), GOLD)
    # spear
    c.add("shaft", g.cap((0.64, 0.0, 0.14), (0.64, 2.05, 0.14), 0.03), WOOD)
    c.add("blade", g.ell((0.64, 2.17, 0.14), (0.065, 0.24, 0.025)), STEEL)
    c.add("tassel", g.sph((0.64, 1.9, 0.14), 0.07), RED)
    return c


def rakshasa(name, col):
    c = Char((-1.45, -0.05, -1.0), (1.45, 2.65, 1.0))
    g = c.g
    dark = tuple(int(v * 0.8) for v in col)
    light = tuple(min(255, int(v * 1.12 + 20)) for v in col)
    body = g.ell((0, 0.72, 0), (0.72, 0.68, 0.6))
    head = g.ell((0, 1.55, 0.05), (0.66, 0.58, 0.56))
    skin = smin(body, head, 0.15)
    for s in (-1, 1):
        skin = smin(skin, g.cap((0.7 * s, 1.0, 0.0), (0.98 * s, 0.68, 0.28), 0.2, 0.17), 0.08)
        skin = smin(skin, g.sph((1.0 * s, 0.6, 0.3), 0.17), 0.04)
        skin = smin(skin, g.sph((0.64 * s, 1.55, 0.0), 0.13), 0.03)
        skin = smin(skin, g.cap((0.35 * s, 0.25, 0.0), (0.38 * s, 0.08, 0.05), 0.21, 0.2), 0.05)
    c.add("skin", skin, col, 9000)
    c.add("belly", g.ell((0, 0.62, 0.38), (0.46, 0.4, 0.28)), light)
    c.add("feet", mirror(lambda s: g.ell((0.38 * s, 0.07, 0.14), (0.23, 0.09, 0.3))), dark)
    c.add("nose", g.sph((0, 1.5, 0.62), 0.1), dark)
    c.add("eyes", eyes(g, 1.64, 0.55, 0.23, 0.08), BLACK)
    c.add("brows", mirror(lambda s: g.cap((0.08 * s, 1.74, 0.56), (0.38 * s, 1.88, 0.45), 0.05)), BLACK)
    tache = handlebar(g, 1.46, 0.6, 1.15, 0.075)
    c.add("moustache", tache, BLACK)
    c.add("tusks", mirror(lambda s: g.cap((0.2 * s, 1.34, 0.6), (0.27 * s, 1.58, 0.6), 0.055, 0.012)), IVORY)
    horns = None
    for s in (-1, 1):
        pts = [(0.3 * s, 2.0, 0.0), (0.5 * s, 2.28, -0.03), (0.78 * s, 2.44, -0.05), (1.0 * s, 2.42, -0.04)]
        rad = [0.13, 0.1, 0.07, 0.025]
        for i in range(3):
            v = g.cap(pts[i], pts[i + 1], rad[i], rad[i + 1])
            horns = v if horns is None else smin(horns, v, 0.03)
    c.add("horns", horns, IVORY)
    crown = smax(g.ell((0, 1.55, 0.05), (0.69, 0.61, 0.59)), np.abs(g.Y - 2.0) - 0.06, 0.01)
    for k in range(7):
        a = -np.pi * 0.5 + k * np.pi / 6.0
        crown = smin(crown, g.cap((np.sin(a) * 0.42, 1.98, np.cos(a) * 0.36 + 0.05), (np.sin(a) * 0.42, 2.22 - abs(k - 3) * 0.03, np.cos(a) * 0.36 + 0.05), 0.06, 0.0), 0.03)
    c.add("crown", crown, GOLD)
    c.add("belt", shell(g, body, 0.05, 0.56, 0.07), BRONZE)
    c.add("buckle", g.ell((0, 0.56, 0.64), (0.13, 0.1, 0.045)), GOLD)
    c.add("loincloth", g.ell((0, 0.33, 0.56), (0.3, 0.3, 0.06)), (178, 112, 60))
    c.add("pauldrons", smin(*[g.sph((0.74 * s, 1.18, 0.0), 0.23) for s in (-1, 1)], 0.01), BRONZE)
    sp = None
    for s in (-1, 1):
        for k in range(3):
            a = np.radians(30 + k * 40)
            v = g.cap((0.74 * s + 0.2 * s * np.sin(a) * 0.9, 1.18 + 0.2 * np.cos(a), 0.0), (0.74 * s + 0.36 * s * np.sin(a), 1.18 + 0.36 * np.cos(a), 0.0), 0.05, 0.0)
            sp = v if sp is None else smin(sp, v, 0.01)
    c.add("spikes", sp, GOLD)
    beads = None
    for k in range(9):
        a = np.radians(-70 + k * 17.5)
        v = g.sph((np.sin(a) * 0.5, 1.12, np.cos(a) * 0.46), 0.065)
        beads = v if beads is None else smin(beads, v, 0.005)
    c.add("beads", beads, GOLD)
    c.add("club", smin(g.cap((1.02, 0.0, 0.32), (1.02, 1.25, 0.3), 0.09, 0.2), g.sph((1.02, 1.3, 0.3), 0.22), 0.05), WOOD)
    studs = None
    for k in range(6):
        a = k * np.pi / 3
        v = g.sph((1.02 + np.cos(a) * 0.2, 1.3 + (k % 2) * 0.1, 0.3 + np.sin(a) * 0.2), 0.04)
        studs = v if studs is None else smin(studs, v, 0.005)
    c.add("studs", studs, STEEL)
    c.add("cuffs", mirror(lambda s: shell(g, g.cap((0.7 * s, 1.0, 0.0), (0.98 * s, 0.68, 0.28), 0.2, 0.17), 0.02, 0.76, 0.04)), GOLD)
    return c


def pot_bomber():
    c = Char((-1.0, -0.05, -0.9), (1.0, 2.1, 0.9))
    g = c.g
    pot = smin(g.ell((0, 0.7, 0), (0.62, 0.58, 0.62)), g.cap((0, 1.1, 0), (0, 1.3, 0), 0.36, 0.32), 0.2)
    pot = smax(pot, -g.cap((0, 1.28, 0), (0, 1.8, 0), 0.26), 0.03)

    def painted(p):
        out = np.zeros((len(p), 4), dtype=np.uint8)
        out[:] = (200, 96, 56, 255)
        y = p[:, 1]
        ang = np.arctan2(p[:, 0], p[:, 2])
        out[y > 1.15] = (170, 70, 42, 255)
        cream = (np.abs(y - 0.5) < 0.03) | (np.abs(y - 0.93) < 0.025)
        out[cream] = CREAM + (255,)
        black = (np.abs(y - 0.97 + 0.0) < 0.0) | (np.abs(y - 0.45) < 0.02) | (np.abs(y - 0.55) < 0.02)
        out[black] = BLACK + (255,)
        wave = np.abs(y - 0.3 - 0.03 * np.sin(ang * 8)) < 0.03
        out[wave] = BLACK + (255,)
        dots = (np.abs(y - 0.37) < 0.025) & (np.sin(ang * 12) > 0.6)
        out[dots] = CREAM + (255,)
        return out
    c.add("pot", pot, painted, 30000)
    c.add("rim", g.torus((0, 1.34, 0), 0.31, 0.06), (170, 70, 42))
    c.add("inside", g.cap((0, 1.2, 0), (0, 1.24, 0), 0.27), (40, 16, 12))
    c.add("wick", g.cap((0, 1.25, 0), (0.04, 1.78, 0), 0.03), CREAM)
    c.add("flame", g.ell((0.04, 1.9, 0), (0.1, 0.17, 0.1)), (255, 150, 30))
    c.add("flame_core", g.ell((0.04, 1.86, 0), (0.05, 0.09, 0.05)), (255, 230, 120))
    c.add("eyes", eyes(g, 0.8, 0.575, 0.2, 0.075), BLACK)
    c.add("brows", mirror(lambda s: g.cap((0.08 * s, 0.93, 0.58), (0.32 * s, 1.02, 0.5), 0.032)), BLACK)
    c.add("mouth", g.ell((0, 0.6, 0.6), (0.17, 0.08, 0.04)), (110, 20, 24))
    c.add("teeth", mirror(lambda s: g.ell((0.05 * s, 0.655, 0.625), (0.035, 0.035, 0.015))), IVORY)
    c.add("blush", mirror(lambda s: g.ell((0.38 * s, 0.7, 0.45), (0.09, 0.06, 0.04))), PINK)
    c.add("lugs", mirror(lambda s: g.torus((0.64 * s, 0.9, 0), 0.14, 0.045, (0, 0, 90))), (170, 70, 42))
    arms = mirror(lambda s: smin(g.cap((0.58 * s, 0.6, 0.1), (0.8 * s, 0.4, 0.28), 0.085, 0.075), g.sph((0.82 * s, 0.38, 0.3), 0.1), 0.03))
    c.add("arms", arms, SKIN_D)
    c.add("feet", mirror(lambda s: g.ell((0.25 * s, 0.07, 0.15), (0.17, 0.09, 0.22))), SKIN_D)
    return c


def sand_naga():
    c = Char((-1.2, -0.05, -1.1), (1.2, 2.5, 1.1))
    g = c.g
    c.add("dune", smax(g.ell((0, 0.0, 0), (1.05, 0.14, 1.05)), -g.Y - 0.02, 0.01), (240, 212, 150))
    body = None
    n = 30
    pts = []
    for i in range(n + 1):
        t = i / n
        a = t * np.pi * 2.6 + 0.4
        R = 0.72 - 0.35 * t
        y = 0.2 + 0.6 * t
        pts.append((np.cos(a) * R, y, np.sin(a) * R, 0.24 - 0.07 * t))
    # neck rises and curls toward the viewer
    pts.append((0.0, 0.95, 0.3, 0.16))
    pts.append((0.0, 1.25, 0.3, 0.16))
    pts.append((0.0, 1.5, 0.22, 0.15))
    for a, b in zip(pts[:-1], pts[1:]):
        v = g.cap(a[:3], b[:3], a[3], b[3])
        body = v if body is None else smin(body, v, 0.08)

    def scales(p):
        out = np.zeros((len(p), 4), dtype=np.uint8)
        k = 0.5 + 0.5 * np.sin(p[:, 1] * 28 + np.arctan2(p[:, 0], p[:, 2]) * 3)
        out[:, 0] = 214 - 60 * k
        out[:, 1] = 158 - 60 * k
        out[:, 2] = 56 - 30 * k
        out[:, 3] = 255
        return out
    c.add("body", body, scales, 9000)
    c.add("hood", g.ell((0, 1.85, -0.1), (0.66, 0.62, 0.14)), (220, 166, 70))
    c.add("hood_mark", g.ell((0, 1.85, -0.235), (0.4, 0.4, 0.04)), CREAM)
    c.add("hood_eye", mirror(lambda s: g.sph((0.2 * s, 1.85, -0.26), 0.07)), BLACK)
    head = g.ell((0, 1.8, 0.2), (0.42, 0.38, 0.4))
    c.add("head", head, (232, 178, 80))
    c.add("belly", g.ell((0, 1.62, 0.34), (0.22, 0.2, 0.2)), CREAM)
    c.add("eyes", eyes(g, 1.86, 0.5, 0.18, 0.075), BLACK)
    c.add("brows", mirror(lambda s: g.cap((0.07 * s, 1.96, 0.52), (0.28 * s, 2.04, 0.44), 0.035)), BLACK)
    c.add("fangs", mirror(lambda s: g.cap((0.1 * s, 1.68, 0.5), (0.1 * s, 1.52, 0.52), 0.035, 0.0)), IVORY)
    c.add("tongue", smin(g.cap((0, 1.66, 0.55), (0, 1.58, 0.75), 0.02), mirror(lambda s: g.cap((0, 1.58, 0.75), (0.05 * s, 1.54, 0.84), 0.014)), 0.01), RED)
    c.add("gem", g.sph((0, 2.04, 0.4), 0.055), RED)
    c.add("blush", mirror(lambda s: g.ell((0.3 * s, 1.73, 0.42), (0.07, 0.05, 0.03))), PINK)
    return c


if __name__ == "__main__":
    import sys
    out = sys.argv[1]
    which = sys.argv[2:] or ["hero", "fire", "bomber", "naga"]
    for w in which:
        if w == "hero":
            hero().save(f"{out}/c_hero.glb")
        elif w == "fire":
            rakshasa("fire", (232, 84, 52)).save(f"{out}/c_rakshasa_fire.glb")
        elif w == "water":
            rakshasa("water", (66, 136, 220)).save(f"{out}/c_rakshasa_water.glb")
        elif w == "shock":
            rakshasa("shock", (240, 170, 30)).save(f"{out}/c_rakshasa_shock.glb")
        elif w == "bomber":
            pot_bomber().save(f"{out}/c_bomber.glb")
        elif w == "naga":
            sand_naga().save(f"{out}/c_naga.glb")
