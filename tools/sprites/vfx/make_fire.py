"""Planches indexees des effets de mixture. Usage : python tools/sprites/vfx/make_fire.py [apercu.png]
Rouge = niveau * 25 : 1 contour, 2 a 6 du sombre au blanc, 7 fumee, 8 et 9 matiere de l'ingredient."""
import numpy as np
from vfx_common import TAU, ball, glyph, grid, halo, outline, paste, polygon, save, stroke, turned, write_sheet

rng = np.random.default_rng(7)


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


def brand(frame):
    """Tison ardent : buche fendue en vol, bout incandescent devant, petite flamme couchee derriere."""
    img = np.zeros((22, 22), int)
    trail = np.rot90(tongue(14, 11, frame / 4, [(0.5, 1.0, 0.32, 0.0), (0.25, 0.6, 0.2, 2.0)]))
    paste(img, trail, 0, 1 + frame % 2)
    log = polygon(np.zeros_like(img), [(5, 9), (16, 7), (19, 9), (19, 13), (16, 15), (5, 14)], 8)
    polygon(log, [(5, 9), (16, 7), (18, 9), (6, 11)], 9)
    stroke(log, [(7, 13), (12, 12)], 3)
    stroke(log, [(9, 10), (14, 9)], 1)
    polygon(log, [(16, 7), (20, 9), (20, 13), (16, 15), (14, 11)], 4)
    polygon(log, [(17, 9), (20, 10), (20, 12), (17, 13)], 6 if frame % 2 else 5)
    return paste(img, halo(log), 0, 0)


def ash(frame):
    """Cendre vive : flocons gris qui tournent autour d'un petit coeur de braise."""
    img = np.zeros((22, 22), int)
    for k in range(6):
        a = k * TAU / 6 + frame * TAU / 24
        r = 7.0 + (k + frame) % 2
        cx, cy = 10.5 + np.cos(a) * r, 10.5 + np.sin(a) * r
        size = 3.0 if k % 2 else 2.2
        flake = polygon(np.zeros_like(img), [(cx - size, cy), (cx - size * 0.2, cy - size), (cx + size, cy - size * 0.3), (cx + size * 0.4, cy + size)], 9 if k % 2 else 8)
        paste(img, halo(flake), 0, 0)
    core = outline(ball(22, 22, 11, 11, 5.2, [6, 5, 4, 3], 0.16, frame * 1.5))
    core[(core > 1) & (grid(22, 22)[1] > 13)] = 8
    return paste(img, core, 0, 0)


def slug(frame):
    """Magma rampant : coulee basse et allongee, tete lourde devant, dos crevasse, gouttes qui se detachent."""
    img = np.zeros((22, 22), int)
    for k, (cx, r) in enumerate([(3, 1.8), (7, 2.8), (11.5, 3.9), (16.5, 5.0)]):
        lift = np.sin(frame * TAU / 4 + k * 1.4)
        lump = halo(ball(22, 22, cx, 15.5 - r * 0.7 - lift, r, [9, 8, 8]))
        paste(img, lump, 0, 0)
    stroke(img, [(4, 14), (8, 13), (12, 14), (15, 11), (19, 13)], 4)
    stroke(img, [(14, 9), (16, 11)], 5)
    img[17 + frame % 3:19 + frame % 3, 9:11] = 4
    img[16 + (frame + 2) % 4:18 + (frame + 2) % 4, 16:18] = 3
    return img


def ember_shell(frame):
    """Cendre ardente : coque de charbon ouverte en deux, coeur ardent dans la fente."""
    gap = [1.5, 2.2, 3, 2.2][frame]
    img = polygon(np.zeros((22, 22), int), turned([(-8, 0), (0, -gap - 1), (8, 0), (0, gap + 1)], -0.6), 4)
    stroke(img, turned([(-6, 0), (-1, -1), (1, 1), (6, 0)], -0.6), 6 if frame % 2 else 5, 2)
    for way in (-1, 1):
        rim = [(-10, 0), (-5, 1), (-2, -0.5), (1, 1.2), (4, 0), (10, 0.5)]
        back = [(8, 2), (2, 4.5), (-4, 3), (-8, 3.5)]
        shell = polygon(np.zeros_like(img), turned([(x * way, way * (gap + y)) for x, y in rim + back], -0.75), 9 if way < 0 else 8)
        stroke(shell, turned([(-3 * way, way * (gap + 4)), (2 * way, way * (gap + 2.5))], -0.6), 8 if way < 0 else 2)
        paste(img, halo(shell), 0, 0)
    return img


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


MOTIFS = [0, 1, 2, 3, 2, 2, 1, 0, 3]  # corps du projectile par particule d'ingredient


def main():
    draw = {
        "tongue_s": lambda f: tongue(12, 18, f / 8, [(0.5, 0.92, 0.34, 0.0), (0.3, 0.5, 0.22, 2.4)]),
        "tongue_m": lambda f: tongue(18, 28, f / 8, [(0.5, 0.95, 0.27, 0.6), (0.27, 0.58, 0.2, 2.6), (0.74, 0.68, 0.2, 4.4)]),
        "tongue_l": lambda f: tongue(28, 42, f / 8, [(0.48, 0.96, 0.24, 0.0), (0.24, 0.6, 0.18, 1.9), (0.74, 0.74, 0.19, 3.7), (0.58, 0.45, 0.3, 5.0)]),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = lambda f, k=k: body(MOTIFS[k - 1], f)
        draw[f"particle_{k}"] = lambda f, k=k: particle(k - 1, f)
    draw["body_5"], draw["body_6"], draw["body_7"], draw["body_8"] = brand, ash, slug, ember_shell
    write_sheet("feu.png", draw, [(190, 150, 120), (43, 13, 18), (143, 31, 20), (226, 72, 26), (255, 136, 31), (255, 206, 63), (255, 246, 200), (74, 62, 70), (58, 44, 78), (112, 92, 140)])
    accents = np.array([[[0 if c == "." else int(c) for c in row] for row in glyph] for glyph in ACCENTS]).reshape(80, 10)
    save("accents.png", accents)


main()
