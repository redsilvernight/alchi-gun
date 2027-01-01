"""Planche de la famille Poison : bulles qui gonflent et crevent, coulures, vapeur lente. Usage : python tools/sprites/vfx/make_poison.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, glyph, grid, halo, polygon, stroke, write_sheet

rng = np.random.default_rng(23)
DROPS = rng.uniform(-1, 1, (40, 3))


def bubble(img, cx, cy, r, fill=8):
    """Bulle : peau claire, coeur en matiere, reflet en haut a gauche."""
    h, w = img.shape
    x, y = grid(w, h)
    d = np.hypot(x - cx, y - cy)
    part = np.zeros_like(img)
    part[d < r] = 4
    part[d < r - 1.1] = fill
    part[(d < r - 1.1) & (x + y > cx + cy + r * 0.75)] = 3
    part[(d < r) & (d > r - 1.1) & (x + y < cx + cy - r * 0.3)] = 5
    if r > 2.2:
        part[np.hypot(x - cx + r * 0.42, y - cy + r * 0.42) < max(0.8, r * 0.24)] = 6
    part = halo(part)
    img[part > 0] = part[part > 0]
    return img


def drop(img, x, y, r, level=4):
    h, w = img.shape
    gx, gy = grid(w, h)
    img[(np.hypot(gx - x, gy - y) < r) | ((np.abs(gx - x) < r * (1 - (y - gy) / (r * 2.4))) & (gy < y) & (gy > y - r * 2.4))] = level
    return img


def pool(img, width, height):
    h, w = img.shape
    x, y = grid(w, h)
    d = np.hypot((x - w / 2) / (w * width / 2), (y - h + 0.5) / height)
    part = np.where(d < 1, np.where(d < 0.7, 3, 4), 0)
    return np.where(part > 0, part, img)


def vapour(img, cx, cy, r, seed, level=7):
    h, w = img.shape
    x, y = grid(w, h)
    for k in range(3):
        ox, oy, s = DROPS[seed + k]
        mask = np.hypot(x - cx - ox * r, y - cy - oy * r * 0.7) < r * (0.75 + 0.2 * s)
        img[mask] = level
    img[(img == level) & (y < cy - r * 0.25 + np.sin(x * 0.7) * r * 0.2)] = 9
    checker = (x.astype(int) + y.astype(int)) % 2 == 0
    img[checker & (y > cy + r * 0.25)] = 0
    return img


def blister(w, h, frame, domes):
    img = np.zeros((h, w), int)
    img = pool(img, [0.5, 0.65, 0.8, 0.9, 0.95, 1.0, 0.9, 0.6][frame], [2, 2, 2.5, 3, 3, 3.2, 2.5, 1.6][frame] * h / 18)
    for k, (cx, cy, r) in enumerate(domes):
        grow = np.clip([0.3, 0.5, 0.75, 0.95, 1.05, 0, 0, 0][frame] + 0.05 * k, 0, 1.05)
        if frame < 5:
            size = max(1.2, w * r * grow)
            wobble = [0, 0, 0.4, -0.4, 0.4][frame]
            bubble(img, w * cx + wobble, h - 1 - max(size, h * cy * grow), size)
    big = max(domes, key=lambda d: d[2])
    cx, cy, r = w * big[0], h - 1 - h * big[1], w * big[2]
    if frame == 5:  # la peau creve : couronne ouverte et gouttes
        for k in range(8):
            a = TAU * k / 8 + 0.3
            stroke(img, [(cx + np.cos(a) * r * 0.75, cy + np.sin(a) * r * 0.75), (cx + np.cos(a) * r * 1.15, cy + np.sin(a) * r * 1.15)], 5 if k % 2 else 4)
        img = halo(img)
    elif frame == 6:
        for k in range(4 + w // 8):
            ox, oy, s = DROPS[k]
            drop(img, w / 2 + ox * w * 0.42, h * 0.45 + oy * h * 0.25, 1.2 + abs(s), 4 if k % 2 else 8)
        img = halo(img)
        vapour(img, cx, cy - h * 0.1, r * 0.6, 3)
    elif frame == 7:
        vapour(img, w * 0.5, h * 0.3, w * 0.24, 9)
    return img


def puff(frame):
    img = np.zeros((12, 12), int)
    if frame < 4:
        return bubble(img, 6, 6, [4.6, 4.0, 3.2, 2.4][frame])
    for k in range(4):
        a = TAU * k / 4 + 0.6
        r = 2.5 if frame == 4 else 4
        img[int(6 + np.sin(a) * r), int(6 + np.cos(a) * r)] = 5 if frame == 4 else 8
    return img


def star(frame):
    """Eclaboussure ronde, sans rayon droit."""
    img = np.zeros((28, 28), int)
    x, y = grid(28, 28)
    a = np.arctan2(y - 14, x - 14)
    r = np.hypot(x - 14, y - 14)
    reach = [7, 10.5, 9, 0][frame] * (1 + 0.28 * np.sin(a * 5 + 0.7))
    img[r < reach] = 4
    img[r < reach * 0.7] = 5 if frame < 2 else 8
    img[r < reach * 0.4] = 6 if frame < 2 else 0
    for k in range(7):
        b = TAU * k / 7 + 0.4
        d = [0, 12, 12.5, 13][frame]
        if frame:
            drop(img, 14 + np.cos(b) * d, 14 + np.sin(b) * d, [0, 1.6, 1.3, 1][frame], 5)
    return halo(img) if frame < 3 else img


def burst(frame):
    """Poche qui creve : nappe lobee, lobes qui s'etirent en coulures, puis vapeur."""
    img = np.zeros((64, 64), int)
    x, y = grid(64, 64)
    a = np.arctan2(y - 32, x - 32)
    r = np.hypot(x - 32, y - 32)
    if frame == 0:
        return bubble(img, 32, 32, 15, 5)
    if frame < 6:
        reach = [0, 23, 25, 25, 24, 22][frame]
        lobes = 1 + 0.16 * np.sin(a * 7 + 0.5) + 0.12 * np.sin(a * 4 + 2 + frame * 0.2)
        hole = [0, 0, 9, 15, 18, 19.5][frame] * (1 + 0.12 * np.sin(a * 5 + 1.3))
        inside = (r < reach * lobes * 0.85) & (r >= hole)
        depth = (r - hole) / np.maximum(reach * lobes * 0.85 - hole, 1)
        ramp = np.array([[6, 5, 4, 4], [5, 4, 8, 4], [4, 8, 8, 4], [3, 8, 8, 3], [2, 8, 8, 2]][frame - 1])
        img[inside] = ramp[np.clip((depth * 4).astype(int), 0, 3)][inside]
        img = halo(img)
        for k in range(9):
            ox, oy, s = DROPS[k + 12]
            b = TAU * k / 9 + ox * 0.2
            d = [0, 22, 27, 28.5, 29, 29][frame]
            size = (3.3 + s) * [0, 1, 1, 0.9, 0.7, 0.5][frame]
            bubble(img, 32 + np.cos(b) * d * (0.95 + oy * 0.06), 32 + np.sin(b) * d * 0.95, size)
        if frame >= 3:
            for k in range(5):  # coulures inegales sous le bord
                b = [0.35, 0.9, 1.45, 2.2, 2.75][k]
                cx, top = 32 + np.cos(b) * 21, 32 + np.sin(b) * 20
                length = min((frame - 2) * [2, 4, 1.5, 5, 3][k], 60 - top)
                part = np.zeros_like(img)
                part[(np.abs(x - cx) < 1.3) & (y > top) & (y < top + length)] = 4
                part[np.hypot(x - cx, y - top - length) < 2.1] = 5
                part = halo(part)
                img[part > 0] = part[part > 0]
        return img
    for k in range(5):
        b = TAU * k / 5 + 0.5
        vapour(img, 32 + np.cos(b) * 17, 30 + np.sin(b) * 13 - (frame - 6) * 5, 6.5 if frame == 6 else 4, k * 3)
    return img


def body(kind, frame):
    img = np.zeros((22, 22), int)
    t = frame / 4
    w = np.sin(TAU * t)
    if kind == 1:  # dard viperin : deux crocs courbes, venin a la pointe
        for s in (-1, 1):
            y = 11 + s * (6 + w * 0.8)
            polygon(img, [(1, y - 2.4), (6, y - 2.8), (14, y - 1.4 - s), (21, y - s * 4), (12, y + 1.4), (5, y + 2.6), (1, y + 2)], 8)
            stroke(img, [(2, y - 2), (9, y - 2), (15, y - 1 - s * 1.4)], 9)
            stroke(img, [(17, y - s * 2.6), (20, y - s * 3.4)], 5, 2)
        img[9:13, 0:3] = 4
        return halo(img)
    if kind == 2:  # crachat : jet etire, gouttes derriere
        x, y = grid(22, 22)
        d = np.hypot((x - 14) / 1.25, y - 11)
        img[d < 5.4 + 0.6 * np.sin(np.arctan2(y - 11, x - 14) * 4 + TAU * t)] = 8
        img[(x < 14) & (np.abs(y - 11 - np.sin(x * 0.8 + TAU * t)) < x * 0.28)] = 8
        img[(img > 0) & (y - 0.1 * x < 8)] = 9
        img[np.hypot(x - 15, y - 9) < 1.7] = 6
        drop(img, 3, 5 + w, 1.5, 9)
        drop(img, 2, 17 - w, 1.2, 9)
        return halo(img)
    if kind == 3:  # bave : grappe de trois bulles
        bubble(img, 7 + w * 0.5, 14, 5.2)
        bubble(img, 15, 13 - w * 0.5, 4.8 + w * 0.4)
        return bubble(img, 11, 6.8 + w * 0.4, 5 - w * 0.4)
    if kind == 4:  # bile de vitriol : cornue ronde bouchee, liquide qui bout
        x, y = grid(22, 22)
        d = np.hypot(x - 11, y - 13)
        img[d < 8] = 7
        img[(d < 6.8) & (y > 11 + np.sin(x * 0.9 + TAU * t))] = 8
        img[(d < 6.8) & (np.abs(y - 11.5 - np.sin(x * 0.9 + TAU * t)) < 0.9)] = 5
        img[2:7, 9:13] = 7
        img[0:3, 8:14] = 3
        img[14 + (frame % 2), 8:10] = 5
        img[17 - frame, 13:15] = 5
        stroke(img, [(5.5, 11), (7.5, 8)], 6)
        return halo(img)
    if kind == 5:  # spore corrosive : boule a piquants
        for k in range(10):
            a = TAU * k / 10 + t * TAU / 10
            stroke(img, [(10.5, 10.5), (10.5 + np.cos(a) * 9.6, 10.5 + np.sin(a) * 9.6)], 5)
        part = ball(22, 22, 11, 11, 6.2, [9, 8, 8])
        img[part > 0] = part[part > 0]
        for px, py in [(8, 9), (13, 8), (11, 13), (14, 13), (8, 14)]:
            img[py:py + 2, px:px + 2] = 2
        return halo(img)
    if kind == 6:  # spore pourpre : champignon a chapeau tachete
        x, y = grid(22, 22)
        lift = [0, 1, 0, -1][frame]
        cap = (np.hypot((x - 11) / 1.25, (y - 11 - lift * 0.5)) < 7.6) & (y < 12 + lift * 0.5)
        img[(np.abs(x - 11) < 2.8 + (y - 12) * 0.12) & (y >= 11) & (y < 20)] = 5
        img[(x > 12) & (x < 14) & (y >= 12) & (y < 20)] = 3
        img[cap] = 8
        img[cap & (y < 7)] = 9
        for px, py in [(6, 8), (11, 5), (15, 8), (10, 9)]:
            img[py:py + 2, px:px + 2] = 6
        return halo(img)
    if kind == 7:  # moisissure : masse a filaments
        x, y = grid(22, 22)
        a = np.arctan2(y - 11, x - 11)
        r = np.hypot(x - 11, y - 11)
        for k in range(9):
            b = TAU * k / 9 + 0.3
            n = 8.4 + 1.6 * np.sin(k * 2.1 + TAU * t)
            q = (10.5 + np.cos(b + 0.25) * n, 10.5 + np.sin(b + 0.25) * n)
            stroke(img, [(10.5, 10.5), (10.5 + np.cos(b) * 6, 10.5 + np.sin(b) * 6), q], 3)
            img[int(np.clip(round(q[1]), 0, 21)), int(np.clip(round(q[0]), 0, 21))] = 5
        blob = r < 6.4 + 0.9 * np.sin(a * 6 + 1)
        img[blob] = 8
        img[blob & (np.sin(x * 1.9) * np.sin(y * 1.7 + 1) > 0.45)] = 9
        img[blob & (np.sin(x * 1.3 + 2) * np.sin(y * 1.5) > 0.8)] = 4
        return halo(img)
    if kind == 8:  # sang d'hydre : deux tetes de serpent sur un corps en S
        for s in (-1, 1):
            q = [(1, 11), (6, 11 + s * (2 + w)), (10, 11 + s * 5), (14, 11 + s * (6 - w * 0.6))]
            stroke(img, q, 8, 4)
            stroke(img, [(px, py - 1) for px, py in q], 9)
            hy = 11 + s * (6 - w * 0.6)
            polygon(img, [(12, hy - 3), (17, hy - 2.6), (21, hy), (17, hy + 2.6), (12, hy + 3)], 8)
            stroke(img, [(13, hy - 2), (17, hy - 1.6)], 9)
            img[int(round(hy - 1)), 16:18] = 5
        return halo(img)
    if kind == 9:  # venin necrosant : crane qui claque des dents
        x, y = grid(22, 22)
        jaw = [0, 1, 2, 1][frame]
        img[(np.hypot((x - 11) / 1.12, y - 8.5) < 7.6)] = 9
        img[(np.abs(x - 11) < 4.4) & (y > 12) & (y < 16)] = 9
        img[(x > 14) & (img == 9) & (np.hypot(x - 9, y - 8) > 6.6)] = 8
        img[(np.abs(x - 11) < 4) & (y > 16 + jaw) & (y < 19 + jaw)] = 8
        for ex in (7.6, 14.4):
            img[np.hypot(x - ex, y - 9) < 2.4] = 1
            img[int(9), int(ex)] = 5
        img[11:13, 10:12] = 1
        img[14:16, 8] = img[14:16, 10] = img[14:16, 12] = 2
        return halo(img)
    return body(3, frame)


SHAPES = {
    2: [("....5", "....9", "...99", "...998", "..99988", ".9699888", ".9999888", "..88888"), ("", "....5", "....9", "...998", "..96988", "..99888", "...888"), ("", "", "....9", "...998", "...988", "....8"), ("", "", "", "....9", "....8")],
    1: [("", "8", "898", ".8998", "..89998", "....8895", "......55"), ("", "...8", "..898", "..898", "...898", "....95", ".....5"), ("", "", "", "...88", "....98", ".....5"), ("", "", "", "", "....8", ".....5")],
    4: [("", "..888", ".89988", ".8958888", ".8998888", "..888898", "...8888"), ("", "", "...888", "..89988", "..85888", "...888"), ("", "", "", "...888", "..8988", "...88"), ("", "", "", "", "....8")],
    5: [("....5", ".5..8..5", "..88988", "..89988", "5898888 5".replace(" ", ""), "..88288", "..8888", ".5..8..5", "....5"), ("", "....5", "..58985", "...898", ".589885", "...888", "..5.5.5"), ("", "", "....5", "...898", "..58885", "....5"), ("", "", "", "", "....8", ".....5")],
    6: [("", "...999", "..96998", ".9998868", ".8868888", "....55", "....53", "....53"), ("", "", "...999", "..96988", "..88868", "....5", "....5"), ("", "", "", "...99", "..8888", "....5"), ("", "", "", "", "....8")],
    7: [(".3..5..3", "..3.3.3", "...898", "5338883 3".replace(" ", ""), "...888", "..3.8.3", ".3..3..5", "....5"), ("", "..3.5", "...383", "..38883", "...983", "..3.3.5"), ("", "", "", "...3.3", "....8", "...3.5"), ("", "", "", "", "....3")],
    8: [("...888", "..8...8", "..9....", "..98", "...988", ".....98", "......8", ".8...88", "..888"), ("", "...88", "..9", "..98", "....98", ".....8", "..888"), ("", "", "...98", "..9", "...98", "..88"), ("", "", "", "", "...98")],
    9: [("..9..9", ".9999998", "..9999", "...98", "...98", "...98", "..9988", ".9988888", "..8..8"), ("", "", ".99....99", "..9999988", ".98....88"), ("", "", "", "...9", "..999", "...998", "....8"), ("", "", "", "", "...98")],
}


def particle(kind, frame):
    if kind in SHAPES:
        return halo(glyph(*SHAPES[kind][frame]))
    return bubble(np.zeros((10, 10), int), 5, 5, [3.6, 3.0, 2.3, 1.4][frame])


def main():
    draw = {
        "tongue_s": lambda f: blister(12, 18, f, [(0.3, 0.12, 0.2), (0.58, 0.42, 0.36)]),
        "tongue_m": lambda f: blister(18, 28, f, [(0.24, 0.15, 0.17), (0.76, 0.28, 0.2), (0.45, 0.55, 0.34)]),
        "tongue_l": lambda f: blister(28, 42, f, [(0.2, 0.14, 0.15), (0.78, 0.24, 0.18), (0.32, 0.42, 0.2), (0.55, 0.66, 0.3)]),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = lambda f, k=k: body(k, f)
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("poison.png", draw, [(58, 52, 66), (20, 31, 12), (58, 90, 18), (109, 154, 28), (164, 214, 44), (214, 245, 90), (246, 255, 196), (77, 82, 56), (90, 60, 100), (140, 110, 150)])


main()
