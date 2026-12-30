"""Planches indexees des effets de mixture. Usage : python tools/sprites/vfx/make_fire.py [apercu.png]
Rouge = niveau * 25 : 1 contour, 2 a 6 du sombre au blanc, 7 fumee, 8 et 9 matiere de l'ingredient."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[3] / "assets/effects/mixtures"
TAU = 2 * np.pi
rng = np.random.default_rng(7)
LAYOUT = {  # nom: (y, largeur, hauteur, images), a garder identique a PixelSprites.SPRITES
    "tongue_s": (0, 12, 18, 8), "tongue_m": (18, 18, 28, 8), "tongue_l": (46, 28, 42, 8),
    "puff": (88, 12, 12, 6), "star": (100, 28, 28, 4), "burst": (128, 64, 64, 8),
    "body_0": (192, 22, 22, 4), "body_1": (214, 22, 22, 4), "body_2": (236, 22, 22, 4), "body_3": (258, 22, 22, 4),
    **{f"particle_{k}": (280 + 10 * k, 10, 10, 4) for k in range(9)},
}


def outline(img):
    solid = np.pad(img > 0, 1)
    near = solid[:-2, 1:-1] & solid[2:, 1:-1] & solid[1:-1, :-2] & solid[1:-1, 2:]
    img[(img > 0) & ~near] = 1
    return img


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x + 0.5, y + 0.5


def tongue(w, h, phase, tongues):
    x, y = grid(w, h)
    up = h - y
    img = np.zeros((h, w), int)
    for cx, height, width, offset in tongues:
        top = h * height * (0.86 + 0.14 * np.sin(TAU * phase + offset))
        t = np.clip(up / top, 0, 1)
        full = w * width
        base = np.clip((up - abs(cx - 0.5) * full) / full, 0, 1)
        half = full * np.sqrt(1 - (1 - base) ** 2) * (1 - t) ** 0.72
        center = w * cx + w * 0.17 * t ** 1.3 * np.sin(TAU * (phase - t * 0.75) + offset)
        inside = (np.abs(x - center) < half) & (up < top)
        heat = np.where(half > 0, 1 - np.abs(x - center) / np.maximum(half, 0.1), 0) * 0.75 + (1 - t) * 0.62
        level = np.digitize(heat, [0.42, 0.68, 0.93, 1.14]) + 2
        img = np.where(inside, np.maximum(img, level), img)
    img = outline(img)
    lift = (phase + 0.3) % 1.0
    size = max(1, round(w / 10 * (1 - lift)))
    ty, tx = int(h * (0.30 - 0.28 * lift)), int(w * (0.62 + 0.12 * np.sin(TAU * phase)))
    if lift < 0.8 and ty >= 0:
        img[ty:ty + size + 1, tx:tx + size] = 3 if lift > 0.4 else 4
    return img


def ball(w, h, cx, cy, r, levels, wobble=0.0, phase=0.0):
    x, y = grid(w, h)
    angle = np.arctan2(y - cy, x - cx)
    radius = r * (1 + wobble * np.sin(angle * 5 + phase))
    d = np.hypot(x - cx, y - cy) / radius
    lit = np.hypot(x - cx + r * 0.25, y - cy + r * 0.25) / radius
    img = np.zeros((h, w), int)
    edges = np.linspace(0, 1.15, len(levels) + 1)[1:-1]
    img[d < 1] = np.array(levels)[np.digitize(lit, edges)][d < 1]
    return img


def puff(frame):
    size = [5.4, 5.0, 4.3, 3.4, 2.4, 1.4][frame]
    levels = [[6, 5, 4, 3], [6, 5, 4, 3], [5, 4, 3, 2], [4, 3, 2], [3, 2], [7]][frame]
    return outline(ball(12, 12, 6, 6, size, levels, 0.09, frame)) if frame < 4 else ball(12, 12, 6, 6, size, levels)


def star(frame):
    x, y = grid(28, 28)
    dx, dy = np.abs(x - 14), np.abs(y - 14)
    reach = [9, 13.5, 11, 6][frame]
    thick = [4.5, 3.6, 2.0, 1.0][frame]
    cross = (dx / reach + dy / thick < 1) | (dy / reach + dx / thick < 1)
    diag = (np.abs(dx - dy) < thick * 0.45) & (np.hypot(dx, dy) < reach * 0.75)
    core = np.hypot(dx, dy) < thick * 1.5
    img = np.zeros((28, 28), int)
    img[cross | diag] = 5 if frame < 3 else 4
    img[core] = 6
    return img


SPIKES = rng.uniform(0.45, 1.0, 11)
CELLS = rng.random((64, 64))


def burst(frame):
    x, y = grid(64, 64)
    rise = [0, 0, 0, 1, 2, 4, 6, 8][frame]
    dx, dy = x - 32, y - 33 + rise
    r = np.hypot(dx, dy)
    turn = (np.arctan2(dy, dx) / TAU + r * 0.0028 * (1 + frame * 0.35)) % 1.0 * 11
    index = turn.astype(int) % 11
    tooth = 1 - np.abs(turn - np.floor(turn) - 0.5) * 2
    outer = [13, 25, 31, 31, 31, 30, 29, 28][frame]
    base = [0.85, 0.5, 0.5, 0.58, 0.62, 0.66, 0.7, 0.72][frame]
    limit = outer * (base + (1 - base) * tooth ** 0.8 * SPIKES[index])
    hole = [0, 0, 5, 13, 18, 21, 23, 24][frame] * (0.8 + 0.4 * tooth)
    inside = (r < limit) & (r > hole)
    depth = np.clip((r - hole) / np.maximum(limit - hole, 1), 0, 1)
    palettes = [[6, 6, 6], [6, 6, 5, 4], [6, 5, 4, 3], [5, 4, 3, 2], [4, 3, 3, 2], [3, 3, 2, 8], [3, 8, 8], [8, 8]]
    ramp = np.array(palettes[frame])
    img = np.where(inside, ramp[np.minimum((depth * len(ramp)).astype(int), len(ramp) - 1)], 0)
    if frame >= 4:
        blocks = CELLS[(y.astype(int) // 5 + 7) % 64, (x.astype(int) // 5) % 64]
        img[blocks < [0.2, 0.42, 0.6, 0.8][frame - 4]] = 0
    return outline(img) if frame < 5 else img


def body(motif, frame):
    p = frame / 4
    if motif == 0:
        img = ball(22, 22, 11, 11, 8.8, [6, 5, 4, 9, 8], 0.12, TAU * p)
    elif motif == 1:
        img = ball(22, 22, 11, 11.5, 8.3, [9, 8, 8, 8], 0.07, TAU * p)
        flame = tongue(22, 22, p, [(0.38, 0.62, 0.2, 0.0), (0.66, 0.8, 0.2, 2.0)])
        img[:12] = np.where(flame[8:20] > 0, flame[8:20], img[:12])
        img[15:17, 8:11 + frame % 2] = 4
        return outline(np.where(img == 1, 2, img))
    elif motif == 2:
        img = tongue(22, 22, p, [(0.5, 1.0, 0.36, 0.0), (0.3, 0.6, 0.2, 2.2), (0.72, 0.66, 0.2, 4.0)])
        img[img == 6] = 9
        img[14:17, 8] = img[14:17, 13] = 1
    else:
        x, y = grid(22, 22)
        img = ball(22, 22, 11, 11, 9.6, [9, 9, 8, 8], 0.06, 1.0)
        seams = np.minimum(np.abs((x * 0.9 + y * 0.5 + frame) % 8 - 4), np.abs((x * 0.4 - y + frame * 2 + 40) % 9 - 4.5))
        img[(img > 0) & (seams < 1.3)] = 3
        img[(img > 0) & (seams < 0.7)] = 5
    return outline(img)


def glyph(*rows):
    return np.array([[0 if c == "." else int(c) for c in row.ljust(10, ".")] for row in rows + ("",) * (10 - len(rows))])


SHAPES = {  # eclats 5 a 9 : echarde, flocon, bulle, etoile, plaque
    4: [("", "", "........55", ".......94", "......98", ".....98", "....98", "...98", "..88"), ("", "", "", "", ".888999955", "..88888944"),
        ("", "", "..88", "...98", "....98", ".....98", "......95", ".......5"), ("", "", "", ".....4", "....98", "....98", "....8")],
    5: [("", "", "...99", "..9999", ".999998", "..99988", "....88"), ("", "", "", "....9", "...998", "...998", "....8"),
        ("", "", "", "..999", "..99988", "....88"), ("", "", "", "", "....98", "....8")],
    6: [("", "...8888", "..899..8", ".89.....8", ".89.....8", ".8......8", ".8.....48", "..8...48", "...8888"), ("", "", "...888", "..89..8", ".89....8", ".8.....8", "..8..48", "...888"),
        ("", "", "", "...888", "..89..8", "..8...8", "...888"), ("", "..9....9", "", "", ".8......8", "", "", "...8..8")],
    7: [("....9", "....9", "....8", "....5", "9985689 9".replace(" ", ""), "....5", "....8", "....9", "....9"), ("", ".9.....9", "..8...8", "...5.5", "....6", "...5.5", "..8...8", ".9.....9"),
        ("", "", "....9", "....8", "..98589", "....8", "....9"), ("", "", "", "...9.9", "....5", "...9.9")],
    8: [("", "", ".99999", "999998888", "998488888", "988448888", "..8888888", "....8888"), ("", "", "..999", ".99888", ".98488", ".98448", ".98888", "..8888", "...88"),
        ("", "", "", "", ".9999998", "888444888", ".8888888"), ("", "", "", "..998", "..9488", "..8888", "...88")],
}


def particle(motif, frame):
    if motif in SHAPES:
        img = glyph(*SHAPES[motif][frame])
        solid = np.pad(img > 0, 1)
        near = solid[:-2, 1:-1] | solid[2:, 1:-1] | solid[1:-1, :-2] | solid[1:-1, 2:]
        img[(img == 0) & near] = 1
        return img
    img = np.zeros((10, 10), int)
    if motif == 0:
        s = [4, 3, 2, 1][frame]
        o = 5 - (s + 1) // 2
        img[o:o + s, o:o + s] = [6, 5, 4, 3][frame]
        if s > 2:
            img[o + s - 1, o:o + s] = img[o:o + s, o + s - 1] = 8
            img[o, o:o + s - 1] = 9
    elif motif == 1:
        img = ball(10, 10, 5, 5.5, [3.4, 3.0, 2.5, 1.9][frame], [9, 8, 8])
        img = outline(img)
        img[0 + frame // 2:3, 4:6] = 4
    elif motif == 2:
        img = tongue(10, 10, frame / 4, [(0.48, 1.0, 0.3, 0.0)])
    else:
        img = ball(10, 10, 5, 5, [4.2, 3.9, 3.4, 2.8][frame], [9, 8, 8], 0.18, frame * 1.3)
        img = outline(img)
        img[5, 3:7] = 4 if frame < 3 else 2
    return img


ACCENTS = [  # un motif par famille, dans l'ordre de TypeAlchimie
    ["....5.....", "...45.....", "...454....", "..4554....", "..45654...", ".3456543..", ".3456643..", "..345543..", "...3333...", ".........."],
    ["....11....", "...1651...", "...1651...", "..165541..", "..165541..", ".16554431.", "..154431..", "..154431..", "...1431...", "....11...."],
    ["...111....", "..15541...", ".1564431..", ".1544431..", ".1444321..", "..13321...", "...111.11.", "......1541", "......1431", ".......11."],
    ["......55..", ".....56...", "....56....", "...5665...", "..555665..", "....566...", "...565....", "..55......", ".55.......", ".5........"],
    [".......11.", ".....1151.", "....15541.", "...155431.", "..1554431.", "..154431..", "..14431...", ".1431.....", ".131......", ".1........"],
    ["....1.....", "...151....", "1..151..1.", "151565151.", ".1566651..", "..156651..", ".1565551..", "151.151...", "11...151..", "......1..."],
    ["..11111...", ".1555551..", "151...151.", "11.....11.", "..11111...", ".1444441..", "141...141.", "11.....11.", "..33333...", ".........."],
    ["..11111...", ".1444441..", "141...141.", "14..5..41.", "14.565.41.", "14..5..41.", "141...141.", ".1444441..", "..11111...", ".........."],
]


def save(name, img):
    red = (img * 25).astype(np.uint8)
    alpha = np.where(img > 0, 255, 0).astype(np.uint8)
    Image.fromarray(np.dstack([red, red, red, alpha])).save(OUT / name)


def main():
    draw = {
        "tongue_s": lambda f: tongue(12, 18, f / 8, [(0.5, 0.92, 0.34, 0.0), (0.3, 0.5, 0.22, 2.4)]),
        "tongue_m": lambda f: tongue(18, 28, f / 8, [(0.5, 0.95, 0.27, 0.6), (0.27, 0.58, 0.2, 2.6), (0.74, 0.68, 0.2, 4.4)]),
        "tongue_l": lambda f: tongue(28, 42, f / 8, [(0.48, 0.96, 0.24, 0.0), (0.24, 0.6, 0.18, 1.9), (0.74, 0.74, 0.19, 3.7), (0.58, 0.45, 0.3, 5.0)]),
        "puff": puff, "star": star, "burst": burst,
    }
    for m in range(4):
        draw[f"body_{m}"] = lambda f, m=m: body(m, f)
    for k in range(9):
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    sheet = np.zeros((384, 512), int)
    for name, (y, w, h, frames) in LAYOUT.items():
        for f in range(frames):
            img = draw[name](f)
            assert img.shape == (h, w), name
            sheet[y:y + h, f * w:f * w + w] = img
    save("feu.png", sheet)
    accents = np.array([[[0 if c == "." else int(c) for c in row] for row in glyph] for glyph in ACCENTS]).reshape(80, 10)
    save("accents.png", accents)
    if len(sys.argv) > 1:
        colors = np.array([(190, 150, 120), (43, 13, 18), (143, 31, 20), (226, 72, 26), (255, 136, 31), (255, 206, 63), (255, 246, 200), (74, 62, 70), (58, 44, 78), (112, 92, 140)], np.uint8)
        Image.fromarray(colors[sheet]).resize((1536, 1152), 0).save(sys.argv[1])


main()
