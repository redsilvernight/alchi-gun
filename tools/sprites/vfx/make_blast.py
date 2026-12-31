"""Planche de la famille Explosif : charge qui pulse, eclair, debris, fumee qui monte. Usage : python tools/sprites/vfx/make_blast.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, glyph, grid, halo, outline, polygon, stroke, turned, write_sheet

rng = np.random.default_rng(31)
LUMPS = rng.uniform(-1, 1, (60, 3))
CELLS = rng.random((64, 64))


def cloud(img, cx, cy, r, seed, levels, holes=0.0):
    """Volute ronde : paquets de boules eclairees par le haut ; levels va du clair au sombre."""
    h, w = img.shape
    x, y = grid(w, h)
    part = np.zeros_like(img)
    lit = np.full(img.shape, 9.0)
    for k in range(6):
        ox, oy, s = LUMPS[seed + k]
        a = TAU * k / 6 + ox * 0.5
        bx, by, br = cx + np.cos(a) * r * 0.5, cy + np.sin(a) * r * 0.45, r * (0.55 + 0.12 * s)
        d = np.hypot(x - bx, y - by) / br
        shade = np.hypot(x - bx + br * 0.3, y - by + br * 0.45) / br
        better = (d < 1) & ((part == 0) | (shade < lit))
        part[better] = 1
        lit[better] = shade[better]
    index = np.clip((lit * len(levels) * 0.8).astype(int), 0, len(levels) - 1)
    part = np.where(part > 0, np.array(levels)[index], 0)
    part = halo(part) if holes < 0.35 else part
    if holes > 0:
        part[CELLS[(y.astype(int) // 2 + seed) % 64, (x.astype(int) // 2) % 64] < holes] = 0
    img[part > 0] = part[part > 0]
    return img


def column(w, h, frame):
    """Charge au sol, detonation, puis champignon de fumee."""
    img = np.zeros((h, w), int)
    c = w / 2
    x, y = grid(w, h)
    if frame < 2:
        r = w * [0.2, 0.32][frame]
        img[np.hypot(x - c, (y - h + 3) * 1.5) < r + 1.5] = 3
        img[np.hypot(x - c, (y - h + 3) * 1.5) < r] = [4, 6][frame]
        return halo(img)
    if frame == 2:
        for k in range(9):
            a = np.pi + np.pi * (k + 0.5) / 9
            stroke(img, [(c, h - 3), (c + np.cos(a) * w * 0.48, h - 3 + np.sin(a) * h * (0.75 - 0.1 * abs(k - 4)))], 5, 2)
        img[np.hypot(x - c, (y - h + 3) * 0.9) < w * 0.3] = 6
        return halo(img, 3)
    if frame == 3:
        cloud(img, c, h - w * 0.42, w * 0.42, 0, [6, 5, 4, 3])
        return img
    rise = [0.38, 0.52, 0.66, 0.76][frame - 4]
    size = w * [0.44, 0.44, 0.38, 0.28][frame - 4]
    if frame < 6:
        stem = np.abs(x - c - np.sin(y * 0.5)) < w * [0.17, 0.11][frame - 4]
        img[stem & (y > h * (1 - rise))] = [4, 7][frame - 4]
        img = halo(img)
    levels = [[5, 4, 3, 7], [7, 7, 7, 1], [7, 7, 1], [7, 7]][frame - 4]
    return cloud(img, c, max(h * (1 - rise), size), size, 6, levels, [0, 0, 0.2, 0.5][frame - 4])


def puff(frame):
    img = np.zeros((12, 12), int)
    if frame == 0:
        return halo(ball(12, 12, 6, 6, 3.6, [6, 5, 4]), 3)
    return cloud(img, 6, 6, [0, 4.6, 5.2, 5.2, 4.6, 3.6][frame], 12 + frame, [[], [5, 4, 3], [7, 7, 1], [7, 7, 1], [7, 7], [7]][frame], [0, 0, 0, 0.2, 0.4, 0.6][frame])


def star(frame):
    """Eclair rond, rayons courts et reguliers."""
    img = np.zeros((28, 28), int)
    x, y = grid(28, 28)
    r = np.hypot(x - 14, y - 14)
    inner, outer = [(0, 7), (0, 10), (6.5, 9.5), (10.5, 12)][frame]
    img[(r < outer) & (r >= inner)] = [6, 6, 5, 4][frame]
    if frame < 3:
        for k in range(8):
            a = TAU * k / 8 + 0.2
            d = np.array([np.cos(a), np.sin(a)])
            stroke(img, [14 + d * (outer + 1.5), 14 + d * (outer + [2, 3.5, 3][frame])], 5, 2)
    return img


def burst(frame):
    """Eclair, boule de feu, anneau de choc fin, puis couronne de fumee trouee."""
    img = np.zeros((64, 64), int)
    x, y = grid(64, 64)
    r = np.hypot(x - 32, y - 32)
    if frame == 0:
        img[r < 16] = 6
        return halo(img, 5)
    if frame == 1:
        img[r < 27] = 5
        img[r < 24] = 6
        for k in range(12):
            a = TAU * k / 12
            polygon(img, turned([(25, -2.5), (31, 0), (25, 2.5)], a, 31.5, 31.5), 4)
        return halo(img, 3)
    if frame == 2:
        img[(r < 31) & (r > 28.5)] = 6
        cloud(img, 32, 32, 25, 18, [6, 6, 5, 4, 3])
        return img
    if frame == 3:
        ring = (r < 31.5) & (r > 30)
        img[ring & (np.arctan2(y - 32, x - 32) * 3 % 1 < 0.75)] = 5
    count = [0, 0, 0, 7, 8, 8, 8, 8][frame]
    for k in range(count):
        ox, oy, s = LUMPS[24 + k]
        a = TAU * k / count + ox * 0.25
        d = [0, 0, 0, 16, 19.5, 21.5, 23, 24][frame]
        size = [0, 0, 0, 9.5, 8.6, 7.4, 5.8, 4][frame] + s
        levels = [[], [], [], [5, 4, 3, 7], [4, 7, 7, 1], [7, 7, 1], [7, 7, 1], [7, 7]][frame]
        cloud(img, 32 + np.cos(a) * d, 32 + np.sin(a) * d - max(frame - 4, 0) * 1.5, size, 30 + k * 3, levels, [0, 0, 0, 0, 0, 0.15, 0.35, 0.6][frame])
    return img


def body(kind, frame):
    img = np.zeros((22, 22), int)
    t = frame / 4
    x, y = grid(22, 22)
    pulse = frame % 2 == 0

    def fuse(ax, ay, bx, by):
        stroke(img, [(ax, ay), ((ax + bx) / 2, by), (bx, by)], 7)
        img[max(by - 1, 0):by + 2, max(bx - 1, 0):bx + 2] = 5
        img[by, bx] = 6
        if pulse:
            img[by, max(bx - 2, 0)] = img[max(by - 2, 0), bx] = 6

    if kind == 1:  # poudre instable : sac noue qui fuit
        img[np.hypot((x - 12) / 1.05, y - 13) < 7] = 8
        img[(np.hypot(x - 9.5, y - 10.5) < 3.6)] = 9
        polygon(img, [(8, 1), (16, 1), (13, 6), (16, 8), (8, 8), (11, 6)], 9)
        stroke(img, [(9, 7), (15, 7)], 3, 2)
        img[12:15, 11:14] = 4 if pulse else 2
        for k in range(3):
            img[12 + (k * 3 + frame) % 7, 1 + k] = 9
        return halo(img)
    if kind == 2:  # poudre fulminante : fagot de batons meche allumee
        for k in range(3):
            cy = 5 + k * 5
            img[cy:cy + 4, 5:21] = 8
            img[cy, 5:21] = 9
            img[cy:cy + 4, 19:21] = 2
        img[4:20, 11:14] = 7
        fuse(5, 11, 1 + frame % 2, 6)
        return halo(img)
    if kind == 3:  # noyau instable : sphere fendue de lumiere, anneau incline
        img = ball(22, 22, 11, 11, 6.6 + 0.6 * pulse, [9, 8, 8])
        for k in range(4):
            a = TAU * k / 4 + 0.5
            tip = 10.5 + np.array([np.cos(a), np.sin(a)]) * 6
            stroke(img, [(10.5, 10.5), (10.5 + np.cos(a + 0.6) * 3, 10.5 + np.sin(a + 0.6) * 3), tip], 5, 1)
        img[9:13, 9:13] = 6 if pulse else 4
        img = halo(img)
        for k in range(16):
            a = TAU * k / 16 + t * TAU / 8
            px, py = 10.5 + np.cos(a) * 10, 10.5 + np.sin(a) * 4 + np.cos(a) * 3
            if np.sin(a) > -0.2 or abs(np.cos(a)) > 0.75:
                img[int(np.clip(round(py), 0, 21)), int(np.clip(round(px), 0, 21))] = 6 if k % 4 == 0 else 5
        return img
    if kind == 4:  # charge sismique : tambour cercle de metal, pointe de forage
        img[4:18, 3:15] = 8
        img[4:7, 3:15] = 9
        polygon(img, [(15, 4), (21, 11), (15, 17)], 7)
        stroke(img, [(15, 5), (20, 11)], 5)
        for cx in (4, 9, 13):
            img[3:19, cx:cx + 2] = 7
            img[4:7, cx:cx + 2] = 5
        img[9:13, 6:9] = 6 if pulse else 3
        return halo(img)
    if kind == 5:  # shrapnel : boule de lames
        for k in range(7):
            a = TAU * k / 7 + t * TAU / 7
            polygon(img, turned([(-2.4, -3), (0.6, -10.5), (2.6, -3)], a), 8)
            polygon(img, turned([(-2.4, -3), (0.6, -10.5), (0.2, -3)], a), 9)
        part = ball(22, 22, 11, 11, 4.4, [6, 4, 3] if pulse else [5, 3, 2])
        img[part > 0] = part[part > 0]
        return halo(img)
    if kind == 6:  # grenade : ovale quadrille, cuillere et goupille
        d = np.hypot((x - 10.5) / 0.92, y - 13)
        img[d < 7.8] = 8
        img[(d < 7.8) & (x + y < 19)] = 9
        img[(d < 7.8) & ((x.astype(int) % 4 == 2) | (y.astype(int) % 4 == 1))] = 2
        img[2:6, 8:13] = 7
        stroke(img, [(13, 3), (17, 5), (18, 11)], 7, 2)
        for k in range(8):
            a = TAU * k / 8
            img[int(3.5 + np.sin(a) * 2.6), int(5 + np.cos(a) * 2.6)] = 5
        img[11:14, 9:12] = 5 if pulse else 3
        return halo(img)
    if kind == 7:  # baril : tonneau qui roule
        a = [0.35, 0.12, -0.12, 0.12][frame]
        polygon(img, turned([(-8, -5), (-4, -7.5), (4, -7.5), (8, -5), (8, 5), (4, 7.5), (-4, 7.5), (-8, 5)], a), 8)
        for k, off in enumerate((-4.5, -1.5, 1.5, 4.5)):
            stroke(img, turned([(-7, off), (7, off)], a), 9 if k < 2 else 2)
        for cx in (-5, 5):
            stroke(img, turned([(cx, -7), (cx, 7)], a), 7, 2)
        q = turned([(0, 0)], a)[0]
        polygon(img, turned([(0, -4), (3.4, 2.6), (-3.4, 2.6)], a), 5)
        img[int(q[1]) - 1:int(q[1]) + 2, int(q[0])] = 1
        fuse(3, 7, 1, 3 + frame % 2)
        return halo(img)
    if kind == 9:  # meteore : roche facettee, traine de braises
        for k, s in enumerate((-1, 0, 1)):
            reach = [1, 0, 2][(k + frame) % 3]
            polygon(img, [(reach, 11 + s * 4), (13, 5 + k * 4), (13, 10 + k * 4)], [3, 4, 3][k])
        polygon(img, [(4 + frame % 2, 11), (13, 8), (13, 14)], 5)
        rock = turned([(-7, -2), (-3, -7), (4, -6.4), (7, -1), (5, 5.6), (-2, 7), (-6.4, 3)], t * TAU / 14, 13.5, 11)
        polygon(img, rock, 8)
        polygon(img, [rock[0], rock[1], rock[2], (12, 10)], 9)
        stroke(img, [rock[6], (12, 10), rock[3]], 4)
        stroke(img, [(12, 10), rock[2]], 5)
        return halo(img)
    return body(1, frame)


SHAPES = {
    1: [("", "", "...99", "..9988", "..8888", "...88", "......9", ".9"), ("", "", "...99", "...988", "....8", ".......8", "..9"), ("", "", "", "....98", "....8", "..8"), ("", "", "", "", "....9")],
    2: [("", "", "5", ".599999988", ".488888888", "5"), (".......99", "......998", ".....988", "...988", "..988", ".48", "5"), ("", "", "...99", "...98", "..48", "..5"), ("", "", "", "", "...58")],
    4: [("", "..9999", ".999988", "99998888", "99888888", ".8888882", "..88822"), ("", "", "..999", ".999888", ".988882", "..8822"), ("", "", "", "..998", "..9882", "...82"), ("", "", "", "...98", "...82")],
    5: [("........6", "......99", "....998", "..9988", ".9988", "988"), ("", "..6", "..99", "...99", "...998", "....98", ".....8"), ("", "", "", "....6", "...98", "..98"), ("", "", "", "....9", "....8")],
    6: [("", ".9999", ".99988", ".99888", ".9888222", "...88222", ".....22"), ("", "", "..999", "..9988", "..98822", "...822"), ("", "", "", "...99", "...982", "....2"), ("", "", "", "", "....98")],
    7: [("", "", "9999999999", "8888288888", "8828888828", "2222222222"), (".......99", "......998", ".....9982", "...99882", "..9982", ".9982", "..82"), ("", "", "", "..99999", "..88288", "..22222"), ("", "", "", "....99", "....82")],
    9: [("5", ".44", "..4999", "...99988", "..998888", "..988884", "...8844"), ("", ".5", "..499", "..99988", "..98884", "...844"), ("", "", "", "...498", "...984", "....4"), ("", "", "", "...5", "....8")],
}


def particle(kind, frame):
    if kind in SHAPES:
        return halo(glyph(*SHAPES[kind][frame]))
    img = np.zeros((10, 10), int)  # element commun : braise ronde qui devient fumee
    return cloud(img, 5, 5, [3.4, 3.6, 3.4, 2.6][frame], 40, [[6, 5, 4], [5, 4, 3], [7, 7, 1], [7]][frame], [0, 0, 0, 0.4][frame])


def main():
    draw = {
        "tongue_s": lambda f: column(12, 18, f), "tongue_m": lambda f: column(18, 28, f), "tongue_l": lambda f: column(28, 42, f),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = lambda f, k=k: body(k, f)
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("explosif.png", draw, [(58, 52, 66), (34, 22, 26), (122, 44, 24), (216, 90, 32), (255, 160, 60), (255, 224, 160), (255, 255, 255), (138, 128, 132), (90, 95, 60), (130, 138, 90)])


main()
