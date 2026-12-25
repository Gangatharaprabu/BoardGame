"""The rakshasa brute: a pot-bellied, big-handed demon with a heavy brow, tusks, horns, a leather vest,
a loincloth and a tree-trunk club. One body mesh (tinted per element in the game) plus separate parts."""
import numpy as np
from sculpt import Grid, smin, smax, union, mesh_of, rgba, export

LO = (-2.2, -0.05, -1.2)
HI = (2.2, 3.5, 1.5)


def build(seed=3, voxel=0.024):
    g = Grid(LO, HI, voxel)
    n_big = g.noise(0.35, seed)
    n_mid = g.noise(0.14, seed + 1)
    n_small = g.noise(0.07, seed + 2)
    ridged = 1.0 - np.abs(g.noise(0.22, seed + 3))

    parts = []
    # ---- torso: belly + chest + shoulders
    belly = g.ell((0, 1.05, 0.05), (1.0, 0.84, 0.92))
    chest = g.ell((0, 1.78, -0.05), (1.02, 0.62, 0.72))
    d = smin(belly, chest, 0.4)
    for s in (-1, 1):
        d = smin(d, g.ell((1.08 * s, 1.9, -0.05), (0.5, 0.42, 0.48)), 0.25)
        # pecs hang low over the belly
        d = smin(d, g.ell((0.38 * s, 1.55, 0.55), (0.42, 0.3, 0.3)), 0.2)
    # belly button
    d = smax(d, -g.sph((0, 0.98, 0.99), 0.055), 0.05)
    # ---- arms and hands
    for s in (-1, 1):
        d = smin(d, g.cap((1.1 * s, 1.85, 0.0), (1.5 * s, 1.25, 0.2), 0.36, 0.3), 0.2)
        d = smin(d, g.ell((1.46 * s, 1.18, 0.2), (0.3, 0.28, 0.3)), 0.2)
        d = smin(d, g.cap((1.5 * s, 1.2, 0.2), (1.45 * s, 0.72, 0.55), 0.29, 0.22), 0.15)
        d = smin(d, g.ell((1.44 * s, 0.6, 0.62), (0.27, 0.25, 0.3)), 0.12)
        for k in range(4):
            fx = 1.44 * s + (k - 1.5) * 0.11 * s * (-1)
            if s > 0:  # right hand open and clawed
                d = smin(d, g.cap((fx, 0.6, 0.78), (fx + 0.02 * s, 0.38 - 0.02 * k, 0.98), 0.075, 0.055), 0.07)
            else:      # left hand wraps the club
                d = smin(d, g.cap((fx, 0.62, 0.82), (fx + 0.12, 0.64, 0.5), 0.075, 0.06), 0.07)
        d = smin(d, g.cap((1.3 * s, 0.62, 0.72), (1.18 * s, 0.5, 0.95), 0.08, 0.06), 0.07)
    # ---- legs and feet, planted wide
    for s in (-1, 1):
        d = smin(d, g.ell((0.5 * s, 0.9, 0.0), (0.58, 0.5, 0.56)), 0.3)
        d = smin(d, g.cap((0.5 * s, 0.95, 0.05), (0.8 * s, 0.5, 0.32), 0.44, 0.34), 0.25)
        d = smin(d, g.cap((0.8 * s, 0.5, 0.32), (0.82 * s, 0.14, 0.2), 0.32, 0.22), 0.2)
        d = smin(d, g.ell((0.82 * s, 0.12, 0.42), (0.28, 0.13, 0.46)), 0.15)
        for k in range(3):
            tx = 0.82 * s + (k - 1) * 0.15
            d = smin(d, g.cap((tx, 0.1, 0.62), (tx + (k - 1) * 0.03, 0.07, 0.88), 0.09, 0.07), 0.07)
    # ---- head
    d = smin(d, g.ell((0, 2.2, 0.32), (0.66, 0.58, 0.6)), 0.3)
    d = smin(d, g.ell((0, 1.95, 0.45), (0.5, 0.35, 0.45)), 0.25)       # neck and chin
    for s in (-1, 1):
        d = smin(d, g.ell((0.42 * s, 2.02, 0.58), (0.3, 0.28, 0.28)), 0.15)  # jowls
        d = smin(d, g.ell((0.38 * s, 2.34, 0.66), (0.22, 0.12, 0.18), (0, 0, 0)), 0.1)  # cheek bones
        # long pointed ears
        d = smin(d, g.ell((0.92 * s, 2.5, -0.02), (0.46, 0.17, 0.06), (0, 0, 28 * s)), 0.08)
        d = smin(d, g.ell((0.62 * s, 2.34, 0.08), (0.18, 0.18, 0.1)), 0.1)
        # eye sockets and heavy lids
        d = smax(d, -g.sph((0.27 * s, 2.28, 0.9), 0.17), 0.05)
        d = smin(d, g.ell((0.27 * s, 2.42, 0.84), (0.2, 0.07, 0.15), (0, 0, -12 * s)), 0.05)
        d = smin(d, g.ell((0.27 * s, 2.14, 0.84), (0.17, 0.05, 0.12)), 0.05)
    d = smin(d, g.cap((-0.55, 2.42, 0.68), (0.55, 2.42, 0.68), 0.09), 0.14)  # brow ridge
    d = smin(d, g.ell((0, 2.14, 0.9), (0.3, 0.22, 0.26)), 0.14)            # snout
    d = smin(d, g.ell((0, 2.12, 1.1), (0.15, 0.1, 0.09)), 0.08)            # nose tip
    for s in (-1, 1):
        d = smax(d, -g.sph((0.07 * s, 2.09, 1.17), 0.034), 0.03)            # nostrils
    mouth = g.ell((0, 1.98, 0.78), (0.4, 0.075, 0.34), (-8, 0, 0))
    d = smax(d, -mouth, 0.03)
    # ---- skin detail: lumps, creases and fine bumps
    d = d + 0.014 * n_big + 0.007 * n_mid + 0.004 * n_small
    belly_zone = np.clip(1.0 - np.abs(g.Y - 1.1) / 0.8, 0, 1) * np.clip(g.Z, 0, 1)
    d = d - 0.014 * ridged * belly_zone
    skin = d
    # ---- eyes
    
    def skin_colour(pts):
        nb = g.sample(n_mid, pts)
        ns = g.sample(n_big, pts)
        base = np.full((len(pts), 4), 255.0, dtype=np.float32)
        # soft mottling, lighter belly and chin, darker back and limbs' outer edge
        light = 1.0 - 0.1 * ns
        belly_l = np.clip((pts[:, 2] - 0.3) / 0.7, 0, 1) * np.clip(1.0 - np.abs(pts[:, 1] - 1.1) / 0.9, 0, 1)
        light += 0.16 * belly_l
        light -= 0.18 * np.clip(-pts[:, 2] / 0.8, 0, 1)
        col = np.stack([light, light, light], axis=1)
        # dark blotches
        blot = np.clip((nb - 0.55) * 4.0, 0, 1)
        col *= (1.0 - 0.34 * blot)[:, None]
        # scars: thin dark pink lines
        scars = [((-0.4, 1.35, 0.9), (0.1, 1.05, 0.98)), ((0.55, 1.55, 0.7), (0.9, 1.0, 0.6)), ((-0.9, 1.95, 0.4), (-0.6, 1.4, 0.65)),
                 ((1.35, 1.45, 0.3), (1.5, 1.0, 0.45)), ((0.5, 0.85, 0.5), (0.75, 0.45, 0.45)), ((-0.8, 0.7, 0.35), (-0.7, 0.4, 0.4))]
        for a, b in scars:
            a = np.array(a); b = np.array(b)
            ba = b - a
            t = np.clip(((pts - a) @ ba) / float(ba @ ba), 0, 1)
            dist = np.linalg.norm(pts - (a + t[:, None] * ba), axis=1)
            k = np.clip(1.0 - dist / 0.022, 0, 1) * np.clip(1.0 - np.abs(t - 0.5) * 1.6, 0, 1)
            col *= (1.0 - 0.55 * k)[:, None]
            col[:, 0] += 0.35 * k * 0.35
        # inside of the mouth and nostrils
        mouth_d = (((pts[:, 0] / 0.43) ** 2 + ((pts[:, 1] - 1.98) / 0.12) ** 2 + ((pts[:, 2] - 0.78) / 0.37) ** 2) ** 0.5)
        inside = np.clip((1.18 - mouth_d) * 6, 0, 1)
        col = col * (1 - inside[:, None]) + inside[:, None] * np.array([0.32, 0.1, 0.12])
        base[:, :3] = np.clip(col, 0, 1.2) * 255.0 / 1.2
        return base.clip(0, 255).astype(np.uint8)

    parts_out = {}
    parts_out["skin"] = mesh_of(g, skin, 30000, skin_colour)

    # ---- eyeballs: white, golden iris, black pupil, painted by direction
    def eye_colour_for(cx, cz_tilt):
        def f(pts):
            c = np.array([cx, 2.28, 0.86])
            v = pts - c
            v /= np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-6)
            fwd = np.array([cz_tilt, -0.05, 1.0]); fwd /= np.linalg.norm(fwd)
            ang = np.arccos(np.clip(v @ fwd, -1, 1))
            col = np.zeros((len(pts), 4), dtype=np.uint8)
            col[:] = (250, 244, 214, 255)
            iris = ang < 0.75
            col[iris] = (240, 170, 30, 255)
            ring = (ang < 0.75) & (ang > 0.62)
            col[ring] = (150, 60, 10, 255)
            col[ang < 0.36] = (12, 6, 8, 255)
            return col
        return f
    eyes_mesh = None
    import trimesh
    em = []
    for s in (-1, 1):
        ge = Grid((0.27 * s - 0.16, 2.12, 0.7), (0.27 * s + 0.16, 2.44, 1.04), 0.008)
        v = ge.sph((0.27 * s, 2.28, 0.86), 0.125)
        em.append(mesh_of(ge, v, 3000, eye_colour_for(0.27 * s, -0.25 * s)))
    parts_out["eye"] = trimesh.util.concatenate(em)

    # ---- horns and tusks (ivory)
    iv = []
    for s in (-1, 1):
        pts = [(0.3 * s, 2.7, 0.2), (0.5 * s, 3.02, 0.14), (0.78 * s, 3.2, 0.0), (1.02 * s, 3.28, -0.18)]
        rad = [0.13, 0.1, 0.07, 0.035]
        h = None
        for i in range(3):
            c = g.cap(pts[i], pts[i + 1], rad[i], rad[i + 1])
            h = c if h is None else smin(h, c, 0.03)
        # ridges along the horn
        ridges = 0.012 * np.sin(g.Y * 70.0)
        iv.append(h + ridges)
        t = g.cap((0.24 * s, 1.93, 0.9), (0.3 * s, 2.2, 1.04), 0.07, 0.025)
        t = smin(t, g.cap((0.3 * s, 2.2, 1.04), (0.28 * s, 2.34, 1.0), 0.03, 0.012), 0.02)
        iv.append(t)
    # little lower teeth
    for k in range(7):
        x = (k - 3) * 0.075
        iv.append(g.cap((x, 1.935, 0.98), (x, 2.0, 1.0), 0.022, 0.012))
    ivd = union(iv, 0.01)
    parts_out["ivory"] = mesh_of(g, ivd + 0.003 * n_mid, 9000, lambda p: np.tile(np.array([255, 248, 230, 255], dtype=np.uint8), (len(p), 1)))
    # nails on fingers and toes
    nails = []
    for s in (-1, 1):
        for k in range(4):
            fx = 1.44 * s + (k - 1.5) * 0.11 * s * (-1)
            if s > 0:
                nails.append(g.cap((fx + 0.02 * s, 0.38 - 0.02 * k, 0.98), (fx + 0.02 * s, 0.32 - 0.02 * k, 1.04), 0.05, 0.02))
        for k in range(3):
            tx = 0.82 * s + (k - 1) * 0.15
            nails.append(g.cap((tx + (k - 1) * 0.03, 0.07, 0.88), (tx + (k - 1) * 0.03, 0.06, 0.95), 0.06, 0.025))
    parts_out["nails"] = mesh_of(g, union(nails, 0.01), 2500, lambda p: np.tile(np.array([230, 215, 170, 255], dtype=np.uint8), (len(p), 1)))

    # ---- leather vest: a shell round the chest and belly top, open down the front, with arm holes and a ragged hem
    shell = smin(g.ell((0, 1.78, -0.05), (1.13, 0.7, 0.82)), g.ell((0, 1.2, 0.05), (1.08, 0.55, 1.0)), 0.5)
    vest = np.abs(shell) - 0.04
    vest = smax(vest, -(g.Y - 1.3 + 0.1 * n_big), 0.03)                          # ragged lower hem
    vest = smax(vest, -(g.Y - 2.35), 0.03)                                        # open collar
    front_gap = np.minimum(0.34 - np.abs(g.X) * 1.0, g.Z - 0.2)                   # inside when x small AND z forward
    vest = smax(vest, front_gap, 0.03)
    for s_ in (-1, 1):
        vest = smax(vest, -g.ell((1.2 * s_, 1.9, 0.0), (0.5, 0.42, 0.5)), 0.04)  # arm holes
    vest += 0.004 * n_small
    parts_out["leather"] = mesh_of(g, vest, 9000, lambda p: np.concatenate([np.clip(np.array([150, 95, 60]) * (0.8 + 0.3 * g.sample(n_mid, p))[:, None], 0, 255), np.full((len(p), 1), 255.0)], axis=1).astype(np.uint8))

    # ---- loincloth: front and back flaps with ragged edges
    lo = []
    for zc, sgn in ((0.8, 1), (-0.8, -1)):
        flap = g.box((0, 0.62, zc), (0.42, 0.4, 0.03), 0.02, (0, 0, 0))
        flap = smax(flap, -(g.Y - 0.3 - 0.07 * g.noise(0.09, 7)), 0.02)
        lo.append(flap)
    cloth = union(lo, 0.02) + 0.004 * n_mid
    parts_out["cloth"] = mesh_of(g, cloth, 5000, lambda p: np.tile(np.array([168, 98, 70, 255], dtype=np.uint8), (len(p), 1)))

    # ---- club: a gnarled tree trunk held in the left hand, thick end down
    trunk = g.cap((-1.5, 0.05, 0.52), (-1.55, 2.55, 0.46), 0.22, 0.3)
    trunk = smin(trunk, g.cap((-1.55, 2.5, 0.46), (-1.5, 3.05, 0.4), 0.3, 0.22), 0.1)
    for a, b, r in [((-1.5, 0.05, 0.52), (-1.9, -0.0, 0.42), 0.12), ((-1.5, 0.05, 0.52), (-1.3, -0.02, 0.28), 0.1), ((-1.55, 2.2, 0.5), (-1.95, 2.6, 0.55), 0.1)]:
        trunk = smin(trunk, g.cap(a, b, r, r * 0.4), 0.08)
    bark = 1.0 - np.abs(g.noise(0.1, 11))
    trunk = trunk - 0.03 * bark - 0.012 * g.noise(0.05, 12)

    def wood_colour(pts):
        nm = g.sample(g.noise(0.18, 13), pts)
        top = np.clip((pts[:, 1] - 0.6) / 2.0, 0, 1)
        col = np.zeros((len(pts), 4), dtype=np.float32)
        col[:] = (96, 66, 40, 255)
        moss = np.clip((nm - 0.1 + 0.4 * (0.5 - top)) * 4, 0, 1)
        col[:, :3] = col[:, :3] * (1 - moss[:, None]) + moss[:, None] * np.array([88, 120, 44])
        return col.clip(0, 255).astype(np.uint8)
    parts_out["wood"] = mesh_of(g, trunk, 9000, wood_colour)
    return parts_out


if __name__ == "__main__":
    import sys
    out = build()
    export(sys.argv[1] if len(sys.argv) > 1 else "brute.glb", out)
