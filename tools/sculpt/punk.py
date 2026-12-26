"""Punk-style blocky characters: square heads, flat black-rectangle faces, studs, tape. Same Char/part conventions as
chibi.py (one mesh per colour; name the main body part "skin"; parts starting with "flame" are drawn unshaded)."""
import numpy as np
from sculpt import smin, smax, mesh_of, export
from chibi import Char as _Char, mirror, flat


class Char(_Char):
    def add(self, name, vol, col, faces=6000):
        super().add(name, vol, col, max(300, int(faces * 0.4)))

INK = (20, 20, 26)
SKIN = (232, 180, 138)
PINK = (255, 45, 149)
LIME = (182, 255, 46)
CYAN = (25, 227, 255)
YEL = (255, 212, 0)
RED = (255, 59, 48)
JACKET = (28, 28, 36)
JEANS = (43, 58, 103)
BOOT = (21, 21, 27)
SOLE = (233, 228, 210)
STEEL = (201, 204, 212)
GREY = (138, 144, 155)
DKG = (58, 63, 74)
MID = (74, 81, 96)
LT = (106, 113, 128)
PAPER = (233, 228, 210)
GREEN = (47, 179, 122)


def rbox(g, c, half, rad=0.08, rot=(0, 0, 0)):
    return g.box(c, half, rad, rot)


def legs(c, col, boot=BOOT, sole=SOLE, y0=0.0, w=0.17, sep=0.2, h=0.42, bw=0.2):
    g = c.g
    c.add("legs", mirror(lambda s: rbox(g, (sep * s, y0 + h / 2 + 0.1, 0), (w, h / 2, w), 0.05)), col)
    c.add("boots", mirror(lambda s: rbox(g, (sep * s, y0 + 0.14, 0.05), (bw, 0.13, 0.27), 0.08)), boot)
    c.add("soles", mirror(lambda s: rbox(g, (sep * s, y0 + 0.04, 0.06), (bw + 0.02, 0.05, 0.29), 0.03)), sole)


def studs(g, pts, r=0.035):
    out = None
    for p in pts:
        v = g.sph(p, r)
        out = v if out is None else smin(out, v, 0.005)
    return out


def spikes(g, pts, h=0.13, r=0.05):
    out = None
    for p in pts:
        v = g.cap(p, (p[0], p[1] + h, p[2]), r, 0.0)
        out = v if out is None else smin(out, v, 0.005)
    return out


def face(c, y, z, ex=0.2, ew=0.1, eh=0.065, col=INK, glow=None, mouth=True, brow_dy=0.13):
    g = c.g
    eye = mirror(lambda s: g.box((ex * s, y, z), (ew, eh, 0.03), 0.015))
    c.add("flame_eyes" if glow else "eyes", eye, glow or col, 2500)
    c.add("brows", mirror(lambda s: g.box((ex * s, y + brow_dy, z + 0.005), (ew + 0.03, 0.03, 0.03), 0.012, (0, 0, 12 * s))), INK, 2500)
    if mouth:
        c.add("mouth", g.box((0, y - 0.24, z), (0.13, 0.025, 0.03), 0.01), INK, 1500)


def hero():
    c = Char((-1.0, -0.05, -0.8), (1.0, 2.95, 0.8))
    g = c.g
    legs(c, JEANS, y0=0.0, h=0.4)
    torso = rbox(g, (0, 0.82, 0), (0.42, 0.38, 0.3), 0.12)
    c.add("jacket", torso, JACKET, 7000)
    arms = mirror(lambda s: g.cap((0.5 * s, 0.98, 0), (0.58 * s, 0.6, 0.12), 0.13, 0.12))
    c.add("sleeves", arms, JACKET, 5000)
    c.add("hands", mirror(lambda s: g.sph((0.6 * s, 0.5, 0.14), 0.12)), SKIN, 2500)
    c.add("lining", g.box((0, 0.84, 0.29), (0.1, 0.34, 0.03), 0.02), PINK, 2000)
    c.add("belt", g.box((0, 0.5, 0), (0.43, 0.06, 0.31), 0.03), (42, 42, 52), 3000)
    c.add("buckle", g.box((0, 0.5, 0.31), (0.07, 0.05, 0.02), 0.01), STEEL, 1200)
    c.add("studs", studs(g, [(x, 0.5, 0.325) for x in (-0.3, -0.2, 0.2, 0.3)] + [(x, 1.1, -0.29) for x in np.linspace(-0.36, 0.36, 7)]), STEEL, 3000)
    c.add("spikes", mirror(lambda s: spikes(g, [(0.44 * s, 1.14, 0.0), (0.54 * s, 1.1, 0.0), (0.34 * s, 1.17, 0.0)], 0.16, 0.05)), STEEL, 3000)
    c.add("pickchain", smin(g.cap((-0.2, 1.1, 0.29), (0, 0.9, 0.31), 0.012), g.cap((0.2, 1.1, 0.29), (0, 0.9, 0.31), 0.012), 0.01), STEEL, 1000)
    c.add("pick", g.ell((0, 0.86, 0.33), (0.06, 0.07, 0.015)), YEL, 1200)
    c.add("patch", g.box((0, 0.78, -0.3), (0.16, 0.16, 0.02), 0.04), LIME, 2000)
    c.add("patch_skull", g.ell((0, 0.78, -0.325), (0.09, 0.09, 0.012)), INK, 1500)
    # head: a rounded square block
    head = rbox(g, (0, 1.57, 0.0), (0.52, 0.48, 0.46), 0.22)
    skin = smin(head, g.sph((0, 1.1, 0), 0.01), 0.01)
    skin = smin(skin, rbox(g, (0, 1.14, 0.0), (0.12, 0.1, 0.12), 0.04), 0.03)
    skin = smin(skin, mirror(lambda s: rbox(g, (0.54 * s, 1.52, 0.0), (0.07, 0.12, 0.1), 0.04)), 0.02)
    c.add("skin", skin, SKIN, 9000)
    face(c, 1.5, 0.455, 0.2, 0.1, 0.07)
    # mohawk: a strip front-to-back with 7 cones, tips splaying left and right in turn
    zs = np.linspace(0.36, -0.36, 7)
    hs = np.array([0.36, 0.52, 0.66, 0.72, 0.66, 0.52, 0.36])
    lat = np.array([-0.16, 0.16, -0.22, 0.0, 0.22, -0.16, 0.16])
    cones = None
    for z, h, l in zip(zs, hs, lat):
        v = g.cap((0, 2.0, z), (l, 2.0 + h, z), 0.11, 0.0)
        cones = v if cones is None else smin(cones, v, 0.02)
    strip = g.box((0, 2.03, 0.0), (0.1, 0.05, 0.42), 0.03)
    c.add("mohawk", smin(cones, strip, 0.03), PINK, 9000)
    # goggles on the forehead
    c.add("goggles", mirror(lambda s: rbox(g, (0.3 * s, 1.84, 0.4), (0.15, 0.13, 0.09), 0.06)), LIME, 4000)
    c.add("goggle_lens", mirror(lambda s: rbox(g, (0.3 * s, 1.84, 0.47), (0.09, 0.08, 0.02), 0.03)), (40, 70, 80), 2000)
    c.add("strap", g.box((0, 1.84, 0.0), (0.5, 0.035, 0.45), 0.01), (42, 42, 52), 3000)
    return c


# ------------------------------------------------------------------ riot gear

def riot(name, body=MID, helmet=LT, eye=RED, scale_head=1.0, shield=False, baton=False, belly=False, pads=True, rot=0.0):
    c = Char((-1.2, -0.05, -0.9), (1.2, 2.3, 0.9))
    g = c.g
    legs(c, DKG, boot=(17, 17, 21), sole=(12, 12, 15), h=0.4)
    c.add("skin", rbox(g, (0, 0.83, 0), (0.42, 0.38, 0.3), 0.12), body, 7000)
    c.add("plate", g.box((0, 0.86, 0.3), (0.28, 0.2, 0.03), 0.03), GREY, 2500)
    c.add("plate_studs", studs(g, [(x, y, 0.335) for x in (-0.18, 0.18) for y in (0.78, 0.94)], 0.03), STEEL, 1500)
    c.add("belt", g.box((0, 0.5, 0), (0.43, 0.06, 0.31), 0.03), (20, 22, 28), 3000)
    c.add("buckle", g.box((0, 0.5, 0.31), (0.06, 0.05, 0.02), 0.01), YEL, 1200)
    c.add("arms", mirror(lambda s: g.cap((0.5 * s, 0.98, 0), (0.58 * s, 0.6, 0.12), 0.13, 0.12)), GREY, 4000)
    c.add("hands", mirror(lambda s: g.sph((0.6 * s, 0.5, 0.14), 0.12)), SKIN_C, 2000)
    if pads:
        c.add("pads", mirror(lambda s: rbox(g, (0.48 * s, 1.14, 0), (0.18, 0.1, 0.17), 0.06)), helmet, 3500)
    head = rbox(g, (0, 1.58, 0), (0.5 * scale_head, 0.46 * scale_head, 0.46 * scale_head), 0.2)
    c.add("helmet", head, helmet, 8000)
    c.add("visor", g.box((0, 1.56, 0.4), (0.37, 0.15, 0.1), 0.05), INK, 3000)
    face_glow = g.box((0, 1.56, 0.43), (0.31, 0.09, 0.03), 0.02)
    eyes = mirror(lambda s: g.box((0.15 * s, 1.56, 0.5), (0.1, 0.055, 0.02), 0.012))
    c.add("flame_eyes", eyes, eye, 2000)
    c.add("brows", mirror(lambda s: g.box((0.15 * s, 1.7, 0.5), (0.12, 0.025, 0.02), 0.01, (0, 0, 14 * s))), INK, 1500)
    c.add("guard", g.box((0, 1.33, 0.4), (0.24, 0.07, 0.08), 0.04), GREY, 2000)
    c.add("crown", g.box((0, 2.04, 0), (0.1, 0.04, 0.2), 0.02), DKG, 1500)
    if baton:
        c.add("baton", g.cap((0.62, 0.45, 0.3), (0.62, 1.15, 0.3), 0.05), (30, 30, 36), 2500)
        c.add("baton_tip", g.cap((0.62, 1.0, 0.3), (0.62, 1.15, 0.3), 0.055), YEL, 1500)
    return c


SKIN_C = (202, 168, 138)


def brute():
    c = riot("brute", baton=True)
    return c


def cadet():
    c = riot("cadet", body=DKG, helmet=GREY, pads=False)
    return c


def shielder():
    c = riot("shield", baton=False)
    g = c.g
    c.add("shield", g.box((0.7, 0.9, 0.42), (0.34, 0.62, 0.05), 0.05), (70, 190, 210), 4000)
    c.add("shield_band", g.box((0.7, 0.9, 0.42), (0.35, 0.07, 0.06), 0.01), YEL, 1500)
    c.add("shield_rim", g.box((0.7, 0.9, 0.39), (0.37, 0.65, 0.025), 0.03), STEEL, 3000)
    return c


def medic():
    c = Char((-1.0, -0.05, -0.9), (1.0, 2.3, 0.9))
    g = c.g
    legs(c, PAPER, boot=(42, 47, 56), sole=(20, 20, 26), h=0.4)
    c.add("skin", rbox(g, (0, 0.83, 0), (0.42, 0.38, 0.3), 0.12), PAPER, 7000)
    c.add("cross", g.box((0, 0.88, 0.3), (0.1, 0.1, 0.02), 0.01), GREEN, 1200)
    c.add("cross_w", smin(g.box((0, 0.88, 0.32), (0.07, 0.02, 0.01), 0.005), g.box((0, 0.88, 0.32), (0.02, 0.07, 0.01), 0.005), 0.005), (255, 255, 255), 1000)
    c.add("belt", g.box((0, 0.5, 0), (0.43, 0.06, 0.31), 0.03), (42, 47, 56), 3000)
    c.add("arms", mirror(lambda s: g.cap((0.5 * s, 0.98, 0), (0.58 * s, 0.6, 0.12), 0.13, 0.12)), PAPER, 4000)
    c.add("hands", mirror(lambda s: g.sph((0.6 * s, 0.5, 0.14), 0.12)), SKIN_C, 2000)
    c.add("pack", rbox(g, (0, 0.85, -0.38), (0.3, 0.3, 0.12), 0.07), GREEN, 3500)
    c.add("syringe", g.cap((0.62, 0.42, 0.25), (0.62, 0.98, 0.25), 0.04), (207, 233, 242), 2000)
    c.add("syringe_g", g.cap((0.62, 0.55, 0.25), (0.62, 0.82, 0.25), 0.045), GREEN, 1500)
    head = rbox(g, (0, 1.58, 0), (0.5, 0.46, 0.46), 0.2)
    c.add("helmet", head, PAPER, 8000)
    c.add("visor", g.box((0, 1.56, 0.4), (0.37, 0.15, 0.1), 0.05), INK, 3000)
    c.add("flame_eyes", mirror(lambda s: g.box((0.15 * s, 1.56, 0.5), (0.1, 0.055, 0.02), 0.012)), GREEN, 2000)
    c.add("brows", mirror(lambda s: g.box((0.15 * s, 1.7, 0.5), (0.12, 0.025, 0.02), 0.01, (0, 0, 14 * s))), INK, 1500)
    c.add("guard", g.box((0, 1.33, 0.4), (0.24, 0.07, 0.08), 0.04), GREY, 2000)
    c.add("capcross", g.box((0, 1.98, 0.28), (0.14, 0.1, 0.03), 0.02), GREEN, 1500)
    c.add("capcross_w", smin(g.box((0, 1.98, 0.31), (0.09, 0.02, 0.01), 0.005), g.box((0, 1.98, 0.31), (0.02, 0.07, 0.01), 0.005), 0.005), (255, 255, 255), 1000)
    return c


def bomber():
    c = Char((-1.1, -0.05, -0.95), (1.1, 2.2, 0.95))
    g = c.g
    legs(c, DKG, boot=(17, 17, 21), sole=(12, 12, 15), h=0.3, y0=0.0, sep=0.28)
    c.add("skin", g.ell((0, 0.78, 0), (0.62, 0.52, 0.55)), MID, 9000)
    c.add("band", smax(g.ell((0, 0.78, 0), (0.64, 0.54, 0.57)), np.abs(g.Y - 0.74) - 0.08, 0.01), YEL, 4000)
    c.add("arms", mirror(lambda s: g.cap((0.56 * s, 0.9, 0.05), (0.68 * s, 0.6, 0.25), 0.12, 0.11)), GREY, 3500)
    c.add("hands", mirror(lambda s: g.sph((0.7 * s, 0.55, 0.28), 0.12)), GREY, 2000)
    c.add("bomb", g.sph((0.78, 0.82, 0.38), 0.19), (18, 18, 22), 3500)
    c.add("bomb_fuse", g.cap((0.78, 0.98, 0.38), (0.86, 1.12, 0.38), 0.025), (201, 168, 106), 1000)
    c.add("flame_spark", g.sph((0.88, 1.15, 0.38), 0.06), YEL, 800)
    head = rbox(g, (0, 1.55, 0), (0.5, 0.46, 0.46), 0.2)
    c.add("helmet", head, GREY, 8000)
    c.add("lens", mirror(lambda s: g.ell((0.2 * s, 1.56, 0.42), (0.14, 0.14, 0.08))), INK, 2500)
    c.add("flame_eyes", mirror(lambda s: g.ell((0.2 * s, 1.56, 0.49), (0.075, 0.075, 0.02))), PAPER, 1500)
    c.add("brows", mirror(lambda s: g.box((0.2 * s, 1.74, 0.45), (0.16, 0.03, 0.03), 0.01, (0, 0, 20 * s))), INK, 1500)
    c.add("filter", g.box((0, 1.3, 0.44), (0.17, 0.12, 0.08), 0.05), (42, 47, 56), 2500)
    c.add("strap", g.box((0, 1.64, 0), (0.51, 0.025, 0.47), 0.01), INK, 2500)
    return c


def drone():
    c = Char((-1.2, -0.1, -0.9), (1.2, 2.0, 0.9))
    g = c.g
    body = rbox(g, (0, 0.8, 0), (0.5, 0.46, 0.46), 0.2)
    c.add("skin", body, GREY, 8000)
    c.add("visor", g.box((0, 0.84, 0.42), (0.36, 0.26, 0.08), 0.06), INK, 2500)
    c.add("flame_eye", g.box((0, 0.84, 0.48), (0.2, 0.17, 0.03), 0.03), RED, 1500)
    c.add("eye_dot", g.box((0, 0.84, 0.51), (0.05, 0.05, 0.02), 0.01), (255, 255, 255), 600)
    c.add("brows", mirror(lambda s: g.box((0.15 * s, 1.1, 0.46), (0.17, 0.03, 0.02), 0.01, (0, 0, 22 * s))), INK, 1500)
    c.add("arms", g.cap((-0.9, 0.98, 0), (0.9, 0.98, 0), 0.05), INK, 2500)
    c.add("motors", mirror(lambda s: rbox(g, (0.9 * s, 0.98, 0), (0.15, 0.1, 0.15), 0.05)), DKG, 3000)
    c.add("rotors", mirror(lambda s: g.cap((0.9 * s - 0.55, 1.12, 0), (0.9 * s + 0.55, 1.12, 0), 0.025)), (170, 176, 190), 1800)
    c.add("siren", g.box((0, 0.3, 0), (0.17, 0.07, 0.15), 0.04), YEL, 1500)
    c.add("antenna", g.cap((0, 1.25, 0), (0, 1.55, 0), 0.025), INK, 800)
    c.add("flame_bulb", g.sph((0, 1.58, 0), 0.06), RED, 800)
    return c


def barricade():
    c = Char((-1.1, -0.05, -0.5), (1.1, 2.0, 0.5))
    g = c.g
    c.add("legs", mirror(lambda s: g.box((0.78 * s, 0.35, 0), (0.1, 0.35, 0.1), 0.03)), MID, 2500)
    c.add("skin", smin(g.box((0, 0.55, 0), (0.98, 0.18, 0.1), 0.04), g.box((0, 0.98, 0), (0.98, 0.18, 0.1), 0.04), 0.01), YEL, 5000)
    stripes = None
    for k in range(9):
        x = -0.9 + k * 0.225
        for y in (0.55, 0.98):
            v = g.box((x, y, 0.1), (0.07, 0.19, 0.015), 0.005, (0, 0, 28))
            stripes = v if stripes is None else smin(stripes, v, 0.005)
    c.add("stripes", smax(stripes, np.maximum(np.abs(g.X) - 0.98, np.abs(g.Y - 0.765) - 0.58), 0.005), INK, 6000)
    c.add("sign", rbox(g, (0, 1.5, 0), (0.28, 0.3, 0.1), 0.1), RED, 4000)
    c.add("sign_bar", g.box((0, 1.5, 0.11), (0.18, 0.05, 0.02), 0.01), (255, 255, 255), 1200)
    c.add("flame_eyes", mirror(lambda s: g.box((0.25 * s, 0.98, 0.11), (0.1, 0.07, 0.02), 0.01)), RED, 1200)
    c.add("brows", mirror(lambda s: g.box((0.25 * s, 1.1, 0.11), (0.12, 0.02, 0.02), 0.01, (0, 0, 18 * s))), INK, 1200)
    return c


def warden(stage=1, accent=RED):
    c = Char((-1.5, -0.05, -1.0), (1.5, 2.9, 1.0))
    g = c.g
    legs(c, (30, 33, 41), boot=(17, 17, 21), sole=(12, 12, 15), h=0.44, sep=0.24, w=0.2, bw=0.24)
    c.add("skin", rbox(g, (0, 0.95, 0), (0.5, 0.46, 0.34), 0.14), DKG, 8000)
    c.add("badge", g.box((0, 1.0, 0.34), (0.2, 0.22, 0.03), 0.03), GREY, 2500)
    c.add("badge_y", g.box((0, 1.0, 0.37), (0.11, 0.1, 0.02), 0.02), YEL, 1500)
    c.add("belt", g.box((0, 0.56, 0), (0.51, 0.06, 0.35), 0.03), (20, 22, 28), 3000)
    c.add("studs", studs(g, [(x, 0.56, 0.375) for x in (-0.22, 0, 0.22)], 0.03), STEEL, 1500)
    fist = RED if stage >= 4 else SKIN_C
    c.add("arms", mirror(lambda s: g.cap((0.6 * s, 1.15, 0), (0.7 * s, 0.7, 0.14), 0.15, 0.14)), MID, 4500)
    c.add("hands", mirror(lambda s: g.sph((0.72 * s, 0.6, 0.16), 0.17 if stage >= 4 else 0.13)), fist, 2500)
    c.add("megaphone", g.cap((0.8, 0.62, 0.3), (0.82, 0.62, 0.62), 0.07, 0.22), YEL, 3500)
    if stage >= 2:
        c.add("pads", mirror(lambda s: rbox(g, (0.58 * s, 1.36, 0), (0.22, 0.12, 0.2), 0.07)), LT, 3500)
        c.add("spikes", mirror(lambda s: spikes(g, [(0.5 * s, 1.46, 0.0), (0.62 * s, 1.46, 0.0), (0.42 * s, 1.49, 0)], 0.2, 0.055)), STEEL, 3500)
    if stage >= 3:
        c.add("flame_thrust", g.cap((0, 0.2, 0), (0, -0.04, 0), 0.5, 0.02), CYAN, 2500)
        c.add("jetpack", mirror(lambda s: rbox(g, (0.28 * s, 1.0, -0.42), (0.14, 0.3, 0.1), 0.05)), (42, 47, 56), 3500)
    if stage >= 4:
        c.add("mech", mirror(lambda s: rbox(g, (0.9 * s, 0.9, 0.0), (0.2, 0.46, 0.22), 0.08)), (42, 47, 56), 3500)
        c.add("collar", g.box((0, 1.45, 0), (0.45, 0.06, 0.32), 0.03), accent, 2000)
    head = rbox(g, (0, 1.82, 0), (0.54, 0.5, 0.48), 0.22)
    c.add("helmet", head, LT, 9000)
    c.add("visor", g.box((0, 1.8, 0.42), (0.4, 0.17, 0.1), 0.05), INK, 3000)
    c.add("flame_eyes", mirror(lambda s: g.box((0.17 * s, 1.8, 0.52), (0.11, 0.06, 0.02), 0.012)), accent, 2000)
    c.add("brows", mirror(lambda s: g.box((0.17 * s, 1.95, 0.52), (0.13, 0.025, 0.02), 0.01, (0, 0, 14 * s))), INK, 1500)
    c.add("jaw", g.box((0, 1.56, 0.42), (0.26, 0.06, 0.08), 0.04), DKG, 1500)
    c.add("horn", g.cap((0, 2.28, 0), (0, 2.65, 0), 0.13, 0.0), accent, 2500)
    if stage >= 2:
        c.add("crest", g.box((0, 2.3, 0.0), (0.3, 0.05, 0.1), 0.03), YEL, 1500)
    return c


ACC = {"fire": (255, 84, 24), "water": (42, 140, 255), "shock": (255, 224, 58), "air": (34, 220, 205)}
if __name__ == "__main__":
    import sys
    out = sys.argv[1]
    which = sys.argv[2:] or ["hero"]
    table = {
        "hero": lambda: hero(), "brute": brute, "cadet": cadet, "shield": shielder, "medic": medic, "bomber": bomber,
        "drone": drone, "barricade": barricade,
        "warden_fire": lambda: warden(1, ACC["fire"]), "warden_water": lambda: warden(1, ACC["water"]), "warden_shock": lambda: warden(1, ACC["shock"]),
        "warden_north": lambda: warden(2, CYAN), "warden_east": lambda: warden(3, YEL), "warden_south": lambda: warden(4, LIME), "warden_west": lambda: warden(4, ACC["fire"]),
    }
    for w in which:
        table[w]().save(f"{out}/p_{w}.glb")
