"""Draws the punk UI icon set (flat fills, thick black outlines) into assets/ui, using the same file names the game already loads.
Run: python3 tools/punk_icons.py   (needs Pillow)"""
import math, os
from PIL import Image, ImageDraw

SS = 4
K = 100 * SS / 100.0
BLK = (14, 14, 18, 255)
PINK, LIME, CYAN, YEL, RED, ORG, BLU, TEAL = (255, 45, 149), (182, 255, 46), (25, 227, 255), (255, 212, 0), (255, 59, 48), (255, 84, 24), (42, 140, 255), (34, 220, 205)
STEEL, PAPER, DK = (201, 204, 212), (233, 228, 210), (42, 47, 56)


def A(c):
    return c if len(c) == 4 else c + (255,)


class C:
    def __init__(self):
        self.im = Image.new("RGBA", (100 * SS, 100 * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def p(self, pts):
        return [(x * K, y * K) for x, y in pts]

    def poly(self, pts, fill, ow=5):
        pp = self.p(pts)
        self.d.polygon(pp, fill=A(fill))
        if ow:
            self.d.line(pp + [pp[0], pp[1]], fill=BLK, width=int(ow * K), joint="curve")
            for x, y in pp:
                r = ow * K / 2
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=BLK)

    def rr(self, x0, y0, x1, y1, r, fill, ow=5):
        self.d.rounded_rectangle([x0 * K, y0 * K, x1 * K, y1 * K], r * K, fill=A(fill), outline=BLK if ow else None, width=int(ow * K))

    def circ(self, cx, cy, r, fill, ow=5):
        self.d.ellipse([(cx - r) * K, (cy - r) * K, (cx + r) * K, (cy + r) * K], fill=A(fill), outline=BLK if ow else None, width=int(ow * K))

    def line(self, pts, col, w=5):
        pp = self.p(pts)
        self.d.line(pp, fill=A(col), width=int(w * K), joint="curve")
        r = w * K / 2
        for x, y in (pp[0], pp[-1]):
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=A(col))

    def out(self, path, w, h):
        bb = self.im.getbbox()
        im = self.im.crop(bb) if bb else self.im
        s = min((w - 4) / im.width, (h - 4) / im.height)
        im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)
        o = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        o.paste(im, ((w - im.width) // 2, (h - im.height) // 2), im)
        o.save(path)


def bez(p0, p1, p2, n=10):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]) for t in [i / n for i in range(n + 1)]]


def rot(pts, ang, cx=50, cy=50):
    a = math.radians(ang)
    return [(cx + (x - cx) * math.cos(a) - (y - cy) * math.sin(a), cy + (x - cx) * math.sin(a) + (y - cy) * math.cos(a)) for x, y in pts]


def stud(c, x, y, r=2.6, col=(216, 218, 224)):
    c.circ(x, y, r, col, 1.6)


# ---------------------------------------------------------------- currencies
def pick():
    # a guitar pick: a fat rounded triangle, tip down, tilted, with a dark rim
    c = C()
    tri = rot([(26, 30), (74, 30), (50, 78)], -18)
    closed = tri + [tri[0], tri[1]]
    c.line(closed, BLK, 40)
    c.line(closed, YEL, 26)
    c.poly(tri, YEL, 0)
    h = rot([(36, 40), (46, 34)], -18)
    c.line(h, (255, 255, 255, 200), 4)
    return c


def ticket():
    c = C()
    c.poly(rot([(10, 28), (90, 28), (90, 72), (10, 72)], -10), PINK, 6)
    c.circ(*rot([(10, 50)], -10)[0], 6, (30, 30, 38), 3)
    c.circ(*rot([(90, 50)], -10)[0], 6, (30, 30, 38), 3)
    for pts in ([(30, 42), (70, 42)], [(30, 56), (58, 56)]):
        c.line(rot(pts, -10), (255, 255, 255), 5)
    return c


def spray():
    c = C()
    c.rr(30, 36, 70, 92, 8, CYAN, 6)
    c.rr(38, 14, 62, 38, 5, PAPER, 5)
    c.rr(30, 56, 70, 70, 0, (255, 255, 255), 0)
    c.line([(30, 63), (70, 63)], BLK, 4)
    for x, y in ((74, 18), (82, 26), (82, 12), (90, 20)):
        c.circ(x, y, 3.2, CYAN, 0)
    return c


# ---------------------------------------------------------------- nav
def shop(col=YEL):
    c = C()
    c.rr(18, 46, 82, 90, 4, DK, 5)
    c.rr(26, 58, 50, 90, 2, (20, 20, 24), 3)
    c.rr(58, 56, 74, 72, 2, col, 3)
    c.poly([(10, 46), (18, 18), (82, 18), (90, 46)], col, 5)
    for x in (30, 50, 70):
        c.line([(x, 18), (x - 4, 46)], BLK, 3)
    return c


def hero_i(col=PINK):
    c = C()
    c.rr(22, 30, 78, 86, 14, (232, 180, 138), 5)
    c.poly([(40, 30), (44, 10), (50, 24), (56, 6), (60, 30)], col, 4)
    c.rr(26, 40, 44, 52, 4, LIME, 3)
    c.rr(56, 40, 74, 52, 4, LIME, 3)
    c.rr(33, 58, 43, 66, 1, BLK, 0)
    c.rr(57, 58, 67, 66, 1, BLK, 0)
    c.line([(40, 76), (60, 76)], BLK, 4)
    return c


def towers_i(col=CYAN):
    c = C()
    c.rr(14, 54, 86, 92, 5, (36, 38, 46), 5)
    c.rr(26, 22, 74, 56, 5, (46, 48, 58), 5)
    for cx, cy, r in ((34, 73, 11), (66, 73, 11), (50, 39, 9)):
        c.circ(cx, cy, r, (14, 14, 18), 3)
        c.circ(cx, cy, r * 0.4, col, 2)
    c.rr(16, 86, 84, 92, 1, col, 0)
    return c


def map_i(col=LIME):
    c = C()
    c.line([(14, 78), (36, 26), (60, 66), (86, 22)], BLK, 14)
    c.line([(14, 78), (36, 26), (60, 66), (86, 22)], col, 8)
    c.circ(14, 78, 7, (255, 255, 255), 4)
    c.circ(86, 22, 8, RED, 4)
    return c


def battle():
    c = C()
    c.rr(24, 28, 70, 76, 14, YEL, 6)
    for x in (36, 47, 58):
        c.line([(x, 28), (x, 44)], BLK, 3)
    c.rr(30, 76, 66, 90, 2, STEEL, 5)
    return c


# ---------------------------------------------------------------- gear
def beanie(col=PINK):
    c = C()
    c.poly(bez((12, 60), (14, 8), (50, 8)) + bez((50, 8), (86, 8), (88, 60))[1:], col, 6)
    c.rr(8, 56, 92, 82, 8, (26, 26, 34), 6)
    for x in (30, 50, 70):
        c.line([(x, 24), (x, 56)], (0, 0, 0, 90), 4)
    stud(c, 22, 69)
    stud(c, 50, 69)
    stud(c, 78, 69)
    return c


def jacket(col=PINK):
    c = C()
    c.poly([(30, 12), (8, 36), (8, 88), (30, 88), (30, 52), (70, 52), (70, 88), (92, 88), (92, 36), (70, 12), (58, 24), (42, 24)], (28, 28, 36), 6)
    c.poly([(42, 24), (50, 88), (58, 24)], col, 4)
    for x, y in ((18, 46), (82, 46), (18, 62), (82, 62)):
        stud(c, x, y, 3, LIME)
    for x in (16, 24):
        c.poly([(x - 3, 40), (x, 28), (x + 3, 40)], STEEL, 2)
    return c


def gloves(col=CYAN):
    c = C()
    c.poly([(28, 90), (28, 58), (16, 40), (16, 24), (26, 24), (28, 40), (34, 40), (34, 12), (46, 12), (46, 38), (52, 38), (52, 14), (64, 14), (64, 40), (70, 40), (70, 24), (82, 24), (82, 62), (78, 90)], (28, 28, 36), 6)
    c.rr(26, 72, 80, 88, 3, col, 4)
    stud(c, 40, 52)
    stud(c, 58, 52)
    return c


def shoes(col=LIME):
    c = C()
    c.poly([(18, 10), (52, 10), (54, 46), (88, 60), (88, 82), (14, 82), (14, 10)], (21, 21, 27), 6)
    c.rr(10, 76, 92, 92, 6, PAPER, 5)
    for y in (24, 36, 48):
        c.line([(24, y), (42, y)], col, 4)
    return c


# ---------------------------------------------------------------- elements / stats
def el(kind):
    c = C()
    if kind == "fire":
        c.poly(bez((50, 6), (96, 46), (76, 92))[:] + bez((76, 92), (66, 80), (58, 70))[1:] + [(54, 52), (40, 70), (44, 92)] + bez((44, 92), (6, 80), (24, 34))[1:], ORG, 6)
        c.poly(bez((50, 46), (72, 66), (62, 90)) + bez((62, 90), (40, 92), (36, 72))[1:] + bez((36, 72), (36, 60), (50, 46))[1:], (255, 214, 64), 0)
    elif kind == "water":
        c.poly(bez((50, 6), (96, 56), (80, 84)) + bez((80, 84), (60, 98), (40, 98))[1:] + bez((40, 98), (10, 90), (18, 60))[1:] + bez((18, 60), (22, 44), (50, 6))[1:], BLU, 6)
        c.line(bez((34, 70), (36, 80), (46, 84)), (255, 255, 255, 200), 5)
    elif kind == "shock":
        c.poly([(56, 4), (18, 56), (44, 56), (34, 96), (82, 38), (54, 38), (66, 4)], (255, 224, 58), 6)
    else:
        for y, x0, x1 in ((28, 12, 70), (50, 22, 86), (72, 12, 62)):
            c.line([(x0, y), (x1, y)], BLK, 14)
            c.line([(x0, y), (x1, y)], TEAL, 8)
    return c


def shield(col):
    c = C()
    c.poly([(50, 6), (90, 18), (86, 58), (50, 94), (14, 58), (10, 18)], col, 6)
    c.line([(50, 18), (50, 80)], (255, 255, 255, 120), 4)
    return c


def swords(col):
    c = C()
    for a in (-35, 35):
        c.poly(rot([(44, 6), (56, 6), (56, 70), (44, 70)], a), col, 5)
        c.poly(rot([(36, 66), (64, 66), (64, 76), (36, 76)], a), STEEL, 4)
    return c


def fist():
    c = C()
    c.rr(22, 18, 78, 66, 14, YEL, 6)
    for x in (36, 50, 64):
        c.line([(x, 18), (x, 40)], BLK, 4)
    c.rr(30, 66, 70, 90, 4, STEEL, 5)
    return c


def heart():
    c = C()
    pts = bez((50, 90), (6, 56), (14, 20)) + bez((14, 20), (28, 4), (50, 28))[1:] + bez((50, 28), (72, 4), (86, 20))[1:] + bez((86, 20), (94, 56), (50, 90))[1:]
    c.poly(pts, PINK, 6)
    c.line(bez((24, 30), (30, 22), (40, 26)), (255, 255, 255, 190), 4)
    return c


ACC = {"fire": ORG, "water": BLU, "shock": (255, 224, 58), "air": TEAL}
if __name__ == "__main__":
    ui = "assets/ui"
    pick().out(f"{ui}/icon_coin.png", 256, 256)
    ticket().out(f"{ui}/icon_scroll.png", 256, 256)
    spray().out(f"{ui}/icon_sundust.png", 256, 256)
    shop().out(f"{ui}/icon_shop.png", 256, 256)
    shop().out(f"{ui}/icon_shop_line.png", 256, 256)
    hero_i().out(f"{ui}/icon_hero.png", 256, 256)
    hero_i().out(f"{ui}/icon_hero_line.png", 264, 264)
    towers_i().out(f"{ui}/icon_towers_line.png", 160, 160)
    map_i().out(f"{ui}/icon_map.png", 256, 256)
    map_i().out(f"{ui}/icon_map_line.png", 256, 256)
    battle().out(f"{ui}/icon_battle_line.png", 256, 256)
    g = f"{ui}/gear"
    for n, f in (("g_helmet", beanie), ("tab_crown", beanie), ("g_armor", jacket), ("tab_armor", jacket), ("g_bracelet", gloves), ("tab_bracelet", gloves), ("g_anklet", shoes), ("tab_anklet", shoes)):
        f().out(f"{g}/{n}.png", 256, 256)
    for e, col in ACC.items():
        el(e).out(f"{g}/el_{e}.png", 128, 128)
        shield(col).out(f"{g}/shield_{e}.png", 120, 105)
        swords(col).out(f"{g}/swords_{e}.png", 100, 105)
    fist().out(f"{g}/i_attack.png", 160, 160)
    heart().out(f"{g}/i_life.png", 160, 160)
    print("ok")
