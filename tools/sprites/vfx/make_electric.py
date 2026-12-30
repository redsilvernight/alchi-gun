"""Planche de la famille Electrique : segments brises, chaque image change de trace. Usage : python tools/sprites/vfx/make_electric.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, glyph, grid, halo, polygon, stroke, turned, write_sheet


def path(a, b, seed, steps, jitter):
    """Ligne brisee entre deux points ; le meme numero redonne le meme trace."""
    noise = np.random.default_rng(seed).uniform(-1, 1, steps + 1)
    a, b = np.array(a, float), np.array(b, float)
    along = b - a
    normal = np.array([-along[1], along[0]]) / max(np.hypot(*along), 0.01)
    side = np.where(np.arange(steps + 1) % 2 == 0, 1, -1) * (0.45 + 0.55 * np.abs(noise)) * jitter
    side[0] = side[-1] = 0
    return [a + along * k / steps + normal * side[k] for k in range(steps + 1)]


def bolt(img, points, thick=3, core=6, glow=4, edge=2):
    part = np.zeros_like(img)
    if thick > 1:
        stroke(part, points, glow, thick)
    stroke(part, points, core)
    part = halo(part, edge)
    keep = (part > 0) & ~((part == edge) & (img > edge))
    img[keep] = part[keep]
    return img


def arc(w, h, frame):
    """Arc dresse ; les images vont par deux : eclat vif, puis reste fin."""
    img = np.zeros((h, w), int)
    variant, faint = frame // 2, frame % 2
    lean = [0.1, -0.2, 0.25, -0.05][variant]
    top = h * [0.04, 0.2, 0.1, 0.3][variant]
    foot = (w * 0.5, h - 2)
    main = path(foot, (w * (0.5 + lean), top + 1), 40 + variant + w, 5 if w > 14 else 4, w * 0.24)
    fork = path(main[2], (w * (0.12 if lean > 0 else 0.88), h * (0.25 + 0.1 * variant)), 60 + variant + w, 3, w * 0.12)
    if not faint:
        bolt(img, fork, 1, 5)
        bolt(img, main, 3 if w > 14 else 2)
        stroke(img, [(w * 0.2, h - 2), (w * 0.8, h - 2)], 3)
        stroke(img, [(w * 0.35, h - 2), (w * 0.65, h - 2)], 6)
    else:
        bolt(img, main[1:4] if variant % 2 else main[:3], 1, 5)
        img[h - 2, int(w * 0.3)] = img[h - 2, int(w * 0.7)] = 4
    return img


def puff(frame):
    img = np.zeros((12, 12), int)
    ends = [((1, 9), (10, 2)), ((1, 3), (10, 8)), ((2, 10), (9, 3)), ((3, 3), (9, 8)), ((4, 8), (8, 4)), ((5, 5), (7, 7))][frame]
    points = path(*ends, 80 + frame, 3 if frame < 4 else 1, 2.6 if frame < 4 else 0)
    return bolt(img, points, 2 if frame < 2 else 1, [6, 6, 5, 4, 9, 8][frame]) if frame < 4 else stroke(img, points, [9, 8][frame - 4])


def star(frame):
    img = np.zeros((28, 28), int)
    reach = [7, 13, 12, 9][frame]
    for k in range([4, 7, 6, 4][frame]):
        a = TAU * k / [4, 7, 6, 4][frame] + frame * 0.7
        d = np.array([np.cos(a), np.sin(a)])
        start = [0, 0, 5, 7][frame]
        bolt(img, path(14 + d * start, 14 + d * reach * (0.75 + 0.25 * (k % 2)), 100 + frame * 9 + k, 3, 2.4), 2 if frame == 1 else 1, 6 if frame < 3 else 4)
    if frame < 2:
        polygon(img, turned([(0, -4), (1.5, -1.5), (4, 0), (1.5, 1.5), (0, 4), (-1.5, 1.5), (-4, 0), (-1.5, -1.5)], frame * 0.6, 13.5, 13.5), 6)
    return img


def burst(frame):
    """Decharge ramifiee : trace neuf a chaque image, noir entre deux coups."""
    img = np.zeros((64, 64), int)
    x, y = grid(64, 64)
    r = np.hypot(x - 32, y - 32)
    if frame == 0:
        img[r < 9] = 6
        return halo(halo(img, 5), 3)
    count = [0, 7, 9, 5, 8, 5, 6, 4][frame]
    reach = [0, 24, 30, 30, 30, 29, 30, 29][frame]
    start = [0, 0, 3, 8, 12, 17, 20, 24][frame]
    thick = [0, 3, 3, 1, 2, 1, 1, 1][frame]
    for k in range(count):
        a = TAU * (k + 0.35 * np.sin(k * 5.1 + frame)) / count + frame * 1.1
        d = np.array([np.cos(a), np.sin(a)])
        trunk = path(32 + d * start, 32 + d * reach, 200 + frame * 20 + k, 5 if frame < 5 else 2, 4.2 if frame < 5 else 2)
        if thick > 1 and len(trunk) > 4:
            for s, at in ((0.7, 2), (-0.6, 3)):
                b = a + s
                bolt(img, path(trunk[at], trunk[at] + np.array([np.cos(b), np.sin(b)]) * 9, 300 + frame * 20 + k + at, 2, 1.8), 1, 5)
        bolt(img, trunk, thick, [6, 6, 6, 5, 6, 5, 9, 8][frame], 4 if frame < 5 else 3)
    if frame in (1, 2):
        img[r < 6] = 6
    return img


def body(kind, frame):
    img = np.zeros((22, 22), int)
    t = frame / 4
    x, y = grid(22, 22)
    if kind == 1:  # etincelle vive : petite croix qui change de taille
        big, small = [(9, 3), (5, 6), (8, 2), (4, 7)][frame]
        for a, r in ((0, big), (TAU / 4, big), (TAU / 8, small), (TAU * 3 / 8, small)):
            d = np.array([np.cos(a), np.sin(a)]) * r
            stroke(img, [(10.5 - d[0], 10.5 - d[1]), (10.5 + d[0], 10.5 + d[1])], 5)
        img[8:14, 8:14] = 9
        img[9:13, 9:13] = 6
        return halo(img, 3)
    if kind == 2:  # resine : goutte d'ambre, eclair pris dedans
        d = np.hypot((x - 12.5) / 1.1, y - 11)
        img[(d < 7.6) | ((x < 12) & (np.abs(y - 11) < x * 0.5))] = 8
        img[(img > 0) & (y < 8 + 0.1 * x)] = 9
        inner = path((5, 11), (19, 11), 400 + frame, 4, 3)
        stroke(img, inner, 5, 2)
        stroke(img, inner, 6)
        return halo(img)
    if kind == 3:  # arc voltaique : deux spheres reliees
        for cx in (3.5, 18.5):
            part = halo(ball(22, 22, cx, 11, 3.4, [6, 9, 8]))
            img[part > 0] = part[part > 0]
        for k, s in enumerate((-1, 1)):
            bolt(img, path((5, 11 + s), (17, 11 + s), 410 + frame * 2 + k, 4, 7.5 if k == frame % 2 else 3), 2 if k == frame % 2 else 1, 6)
        return img
    if kind == 4:  # orage captif : nuage noir, eclair dessous
        bolt(img, path((10, 12), ([6, 14, 9, 15][frame], 21), 420 + frame, 3, 3), 2)
        for cx, cy, r in ((6, 10, 4.6), (11, 7, 5.8), (16, 10, 4.8), (11, 11, 4.6)):
            d = np.hypot(x - cx, y - cy)
            img[d < r] = 8
            img[(d < r) & (y - cy < -r * 0.35)] = 9
        if frame % 2 == 0:
            stroke(img, path((6, 9), (15, 10), 424 + frame, 3, 2), 5)
        return halo(img)
    if kind == 5:  # eclair de Zeus : foudre dessinee, large et pleine
        s = [1.0, 1.08, 1.0, 0.9][frame]
        shape = [(-10, -4), (2, -6), (1, -1), (10, 4), (-2, 6), (-1, 1)]
        polygon(img, [(10.5 + px * s, 10.5 + py * s) for px, py in shape], 9)
        stroke(img, [(10.5 + px * s, 10.5 + py * s) for px, py in shape + shape[:1]], 8)
        stroke(img, [(3, 8), (11, 7), (10, 12), (18, 14)], 6, 2 if frame % 2 else 1)
        return halo(halo(img), 5 if frame % 2 == 0 else 3)
    if kind == 6:  # griffe : trois lames courbes paralleles
        for k in range(3):
            cy = 4 + k * 6.5
            off = [0, 1, 2, 1][(frame + k) % 4]
            polygon(img, [(1 + off, cy - 1), (8 + off, cy - 3), (15 + off, cy - 1.5), (20, cy + 2.5), (13 + off, cy + 1), (7 + off, cy + 0.5)], 9)
            stroke(img, [(3 + off, cy - 1), (9 + off, cy - 2), (15 + off, cy - 0.5), (20, cy + 2.5)], 6)
        return halo(img, 2)
    if kind == 7:  # statique : coquille creuse de points
        for k in range(12):
            a = TAU * k / 12 + t * TAU / 12
            r = 8.4 if (k + frame) % 3 else 6
            px, py = int(round(10.5 + np.cos(a) * r)), int(round(10.5 + np.sin(a) * r))
            img[py - 1:py + 1, px - 1:px + 1] = 6 if (k + frame) % 4 == 0 else 9
        bolt(img, path((6, 10.5), (15, 10.5), 430 + frame, 3, 3.5), 1, 5)
        return halo(img, 2)
    if kind == 9:  # nerf : noyau et dendrites
        for k in range(6):
            a = TAU * k / 6 + 0.4
            tip = 10.5 + np.array([np.cos(a), np.sin(a)]) * (9 if (k + frame) % 2 else 7.5)
            q = path((10.5, 10.5), tip, 440 + k, 3, 2.2)
            stroke(img, q, 8, 2)
            stroke(img, q[1:], 9)
            if (k + frame) % 3 == 0:
                img[int(tip[1]):int(tip[1]) + 2, int(tip[0]):int(tip[0]) + 2] = 6
        part = ball(22, 22, 11, 11, 4.4, [6, 9, 8])
        img[part > 0] = part[part > 0]
        return halo(img)
    return body(1, frame)


SHAPES = {
    1: [("....5", "....5", "....9", "..99699", "5596669 55".replace(" ", ""), "..99699", "....9", "....5", "....5"), ("", "", ".5...5", "..9.9", "...6", "..9.9", ".5...5"), ("", "", "", "....5", "...565", "....5"), ("", "", "", "", "....9")],
    2: [("", "...99", "..9999", ".9968889", ".9668888", ".8888588", "..88588", "...888"), ("", "", "...99", "..9688", "..8858", "..8888", "...88"), ("", "", "", "...99", "...688", "....8"), ("", "", "", "", "....8")],
    4: [("", "...999", ".9999998", "999888888", ".88888888", "....55", "...55", "....55", "....5"), ("", "", "..999", ".999888", ".888888", "...5", "....5"), ("", "", "", "..999", ".88888", "....5"), ("", "", "", "...8", "..888")],
    5: [(".....99", "....99", "...99", "..99999", "....699", "...66", "..66", ".96", ".9"), ("", "....99", "...99", "..9999", "...69", "..66", "..9"), ("", "", "...99", "..99", "...69", "..9"), ("", "", "", "...9", "....9")],
    6: [("99", ".999", "...999", ".....99", "......69", ".......6", ".......6", "........6"), ("", ".99", "...99", "....99", ".....69", "......6", "......6"), ("", "", "..99", "....9", ".....6", ".....6"), ("", "", "", "...9", "....6")],
    7: [("...9.6", ".9.....9", "", "9...6...9", "...666", "6...6...6", "", ".9.....9", "...6.9"), ("", "..9..6", "", ".6..6..9", "...666", ".9..6..6", "", "..6..9"), ("", "", "...9.6", "", "...6.9", "", "...9.6"), ("", "", "", "...9", ".....9")],
    9: [("9......9", ".9....9", "..9..9", "...99", "...66", "..9.99", ".9...9", "9.....9", "9......9"), ("", ".9...9", "..9.9", "...6", "...69", "..9..9", "..9...9"), ("", "", "..9.9", "...6", "...9", "...9"), ("", "", "", "....9", "....8")],
}


def particle(kind, frame):
    if kind in SHAPES:
        return halo(glyph(*SHAPES[kind][frame]), 2 if kind in (1, 6, 7) else 1)
    ends = [((1, 7), (9, 2)), ((1, 2), (8, 8)), ((2, 6), (8, 3)), ((4, 5), (6, 4))][frame]
    return bolt(np.zeros((10, 10), int), path(*ends, 500 + frame, 3, 2.4), 1, 6 if frame < 2 else 5)


def main():
    draw = {
        "tongue_s": lambda f: arc(12, 18, f), "tongue_m": lambda f: arc(18, 28, f), "tongue_l": lambda f: arc(28, 42, f),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = lambda f, k=k: body(k, f)
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("electrique.png", draw, [(58, 52, 66), (22, 26, 58), (43, 74, 168), (77, 140, 240), (255, 228, 92), (255, 242, 160), (255, 255, 255), (74, 76, 96), (120, 70, 180), (165, 120, 225)])


main()
