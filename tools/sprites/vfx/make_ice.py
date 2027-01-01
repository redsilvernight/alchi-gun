"""Planche de la famille Glace : cristaux qui poussent, se figent, puis se brisent. Usage : python tools/sprites/vfx/make_ice.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, glyph, grid, halo, outline, polygon, stroke, turned, write_sheet

GROWTH = [0.35, 0.65, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0]
rng = np.random.default_rng(11)
SHARDS = rng.uniform(-1, 1, (40, 3))


def prism(img, x, y, lean, length, width, glint=-1.0):
    """Cristal pointu pose en (x, y) : arete claire a gauche, matiere a droite."""
    axis = np.array([np.sin(lean), -np.cos(lean)])
    side = np.array([np.cos(lean), np.sin(lean)]) * width / 2
    base, tip = np.array([x, y]), np.array([x, y]) + axis * length
    neck = base + axis * length * 0.66
    left = [base - side * 0.7, neck - side, tip, base + side * 0.1]
    right = [base + side * 0.1, tip, neck + side, base + side * 0.7]
    part = np.zeros_like(img)
    polygon(part, left, 5)
    polygon(part, right, 8)
    stroke(part, [base + side * 0.1, neck + side * 0.1, tip], 9)
    stroke(part, [neck - side * 0.6, tip], 6)
    part = halo(part)
    if glint >= 0:
        spot = base + axis * length * glint
        shine = stroke(np.zeros_like(img), [spot - side * 1.2 + axis * 2, spot + side * 1.2 - axis], 1, 2)
        part[(shine > 0) & (part > 1)] = 6
    img[part > 0] = part[part > 0]
    return img


def spikes(w, h, frame, crystals):
    img = np.zeros((h, w), int)
    if frame == 7:
        for k in range(5 + w // 3):
            sx, sy, size = SHARDS[k]
            x, y = w * (0.5 + sx * 0.44), h * (0.62 + sy * 0.32)
            r = 1.2 + abs(size) * w / 14
            polygon(img, [(x - r, y), (x, y - r * 1.6), (x + r, y + r)], [5, 6, 8, 9][k % 4])
        return halo(img, 2)
    glint = {4: 0.35, 5: 0.7}.get(frame, -1.0)
    for x, lean, length, width in crystals:
        prism(img, w * x, h - 1, lean, h * length * GROWTH[frame], w * width * (0.6 + 0.4 * GROWTH[frame]), glint)
    if frame == 6:
        for k in range(3):
            y = h * (0.45 + 0.18 * k)
            crack = np.zeros_like(img)
            stroke(crack, [(0, y + 3), (w * 0.3, y - 2), (w * 0.55, y + 2), (w, y - 3)], 6)
            img[(crack > 0) & (img > 0)] = 6
            img[np.roll(crack, 1, 0) * (img > 0) > 0] = 1
    return img


def puff(frame):
    img = np.zeros((12, 12), int)
    r = [4.6, 4.2, 3.5, 2.6, 1.7, 0.8][frame]
    a = frame * 0.5
    polygon(img, turned([(-r * 0.6, 0), (0, -r), (r * 0.6, 0)], a, 5.5, 5.5), 6 if frame < 2 else 5)
    polygon(img, turned([(-r * 0.6, 0), (0, r), (r * 0.6, 0)], a, 5.5, 5.5), 4 if frame < 4 else 9)
    return halo(img, 2) if frame < 4 else img


def star(frame):
    img = np.zeros((28, 28), int)
    reach = [8, 13, 12, 9][frame]
    for k in range(6):
        a = k * TAU / 6 + 0.26
        start = 0 if frame < 2 else [0, 0, 5, 7][frame]
        stroke(img, [(13.5 + np.cos(a) * start, 13.5 + np.sin(a) * start), (13.5 + np.cos(a) * reach, 13.5 + np.sin(a) * reach)], 5, 3 if frame == 1 else 1)
        stroke(img, [(13.5 + np.cos(a) * start, 13.5 + np.sin(a) * start), (13.5 + np.cos(a) * reach, 13.5 + np.sin(a) * reach)], 6)
    if frame < 2:
        polygon(img, turned([(np.cos(k * TAU / 6) * 5, np.sin(k * TAU / 6) * 5) for k in range(6)], 0.26, 13.5, 13.5), 6)
    return halo(img, 3) if frame < 3 else img


def burst(frame):
    """Gerbe de lances : jaillit en 2 images, se fige, puis casse en morceaux qui partent."""
    img = np.zeros((64, 64), int)
    c = 31.5
    if frame == 0:
        return halo(polygon(img, turned([(np.cos(k * TAU / 6) * 10, np.sin(k * TAU / 6) * 10) for k in range(6)], 0.2, c, c), 6), 5)
    order = sorted(range(12), key=lambda k: np.sin(k * TAU / 12 + 0.2))
    for k in order:
        a = k * TAU / 12 + 0.2 + SHARDS[k][0] * 0.12
        full = (30 if k % 2 == 0 else 20) + SHARDS[k][1] * 2
        d = np.array([np.cos(a), np.sin(a)])
        n = np.array([-d[1], d[0]])
        if frame < 5:
            length = full * [0, 0.6, 1.0, 1.0, 1.0][frame]
            w = 4.2 if k % 2 == 0 else 3.2
            start = [0, 0, 3, 7, 10][frame]
            base, tip, mid = c + d * start, c + d * length, c + d * (start + (length - start) * 0.62)
            part = np.zeros_like(img)
            polygon(part, [base, mid + n * w, tip], 8 if d[0] - d[1] > 0 else 5)
            polygon(part, [base, mid - n * w, tip], 9 if d[0] + d[1] > 0 else 6)
            if frame == 4:
                cut = np.zeros_like(img)
                stroke(cut, [mid + n * 6 - d * 3, mid - n * 6 + d * 2], 1, 2)
                part[cut > 0] = 0
            part = halo(part)
            img[part > 0] = part[part > 0]
        else:
            for piece, at in enumerate([0.45, 0.72, 0.95]):
                r = [3.6, 2.6, 1.5][frame - 5] * (1.1 - piece * 0.2)
                q = c + d * full * at + n * SHARDS[k + 12][piece] * 6 + (0, [0, 2, 5][frame - 5])
                part = polygon(np.zeros_like(img), turned([(-r, 0), (0, -r * 1.7), (r, r * 0.8)], a + piece + frame * 0.5, *q), [5, 8, 6][piece])
                part = halo(part, 2) if frame < 7 else part
                img[part > 0] = part[part > 0]
    return img


def hexagon(r, a=0.0):
    return [(np.cos(k * TAU / 6 + a) * r, np.sin(k * TAU / 6 + a) * r) for k in range(6)]


def flake(size, r, a, branch=0.4, core=2):
    img = np.zeros((size, size), int)
    c = (size - 1) / 2
    for k in range(6):
        b = a + k * TAU / 6
        d = np.array([np.cos(b), np.sin(b)])
        stroke(img, [(c, c), c + d * r], 5)
        for s in (-1, 1):
            e = np.array([np.cos(b + s * 0.9), np.sin(b + s * 0.9)])
            stroke(img, [c + d * r * 0.55, c + d * r * 0.55 + e * r * branch], 9)
    if core:
        img[int(c) - core + 2:int(c) + core, int(c) - core + 2:int(c) + core] = 6
    return img


def body(kind, frame):
    img = np.zeros((22, 22), int)
    t = frame / 4
    if kind == 1:  # cristal de givre : longue bipyramide qui bascule
        a = np.pi / 2 + [-0.25, 0.0, 0.25, 0.0][frame]
        polygon(img, turned([(-5, 1), (0, -10), (0, 10)], a), 5)
        polygon(img, turned([(5, 1), (0, -10), (0, 10)], a), 8)
        stroke(img, turned([(0, -9), (0, 9)], a), 9)
        stroke(img, turned([(-3, 0), (-1, -7)], a), 6)
        return halo(img)
    if kind == 2:  # larme de banquise : goutte lisse, pointe en arriere
        x, y = grid(22, 22)
        r = 6.2
        d = np.hypot(x - 14, y - 11)
        tail = np.clip((x - 1) / 13, 0, 1)
        wave = np.sin(TAU * t + x * 0.4) * (1 - tail) * 1.5
        inside = (d < r) | ((x < 14) & (np.abs(y - 11 - wave) < r * tail ** 1.3))
        img[inside] = 8
        img[inside & (y - x * 0.15 < 8.5)] = 9
        img[(np.hypot(x - 12, y - 8) < 1.8)] = 6
        img[(np.hypot(x - 15.5, y - 14) < 1.3)] = 4
        return halo(outline(img))
    if kind == 3:  # souffle : trois croissants de vent et un flocon
        for k in range(3):
            a = -TAU * t / 3 + k * TAU / 3
            arc = [(10.5 + np.cos(a + s * 1.5) * (4 + 6 * s), 10.5 + np.sin(a + s * 1.5) * (4 + 6 * s)) for s in np.linspace(0, 1, 7)]
            stroke(img, arc, 9, 3)
            stroke(img, arc[2:], 6)
        img[9:13, 9:13] = 5
        img[10:12, 10:12] = 6
        return halo(img, 2)
    if kind == 4:  # gel eternel : bloc hexagonal massif, facettes de cube
        a = [0.0, 0.17, 0.35, 0.17][frame]
        h = turned(hexagon(9.6, a + TAU / 12), 0)
        polygon(img, h, 8)
        polygon(img, [h[3], h[4], h[5], (10.5, 10.5)], 5)
        polygon(img, [h[5], h[0], h[1], (10.5, 10.5)], 9)
        stroke(img, [h[1], (10.5, 10.5), h[3]], 6)
        stroke(img, [(10.5, 10.5), h[5]], 6)
        img[13:15, 6:8] = 4
        return halo(img)
    if kind == 5:  # cryogene : etoile a quatre lames qui tourne
        for k in range(4):
            a = k * TAU / 4 + t * TAU / 4
            polygon(img, turned([(-2.6, -1), (0, -10.5), (0.3, 0)], a), 6)
            polygon(img, turned([(2.6, -1), (0, -10.5), (-0.3, 0)], a), 8)
        img[9:13, 9:13] = 9
        return halo(img)
    if kind == 6:  # brume : nuage bas, flou, sans arete
        x, y = grid(22, 22)
        for k, (cx, cy, r) in enumerate([(6, 12, 4.6), (11, 9, 6), (16, 12, 4.8), (11, 14, 5)]):
            wob = np.sin(TAU * t + k * 1.7)
            d = np.hypot(x - cx - wob, y - cy) / r
            img = np.where(d < 1, np.maximum(img, np.where(d + (y - cy) * 0.05 < 0.55, 9, 8)), img)
        img[(img > 0) & ((x.astype(int) + y.astype(int)) % 2 == 0) & (y > 14)] = 0
        stroke(img, [(3 + frame, 8), (8 + frame, 7)], 5)
        stroke(img, [(11 - frame, 13), (17 - frame, 13)], 5)
        return img
    if kind == 7:  # poussiere de diamant : essaim de petits losanges qui scintillent
        for k, (px, py) in enumerate([(5, 7), (12, 4), (17, 10), (9, 12), (14, 16), (5, 16)]):
            r = 3.4 if (k + frame) % 3 == 0 else 2.0
            part = polygon(np.zeros_like(img), [(px - r * 0.7, py), (px, py - r), (px + r * 0.7, py), (px, py + r)], 9 if k % 2 else 5)
            part[py, px] = 6
            part = halo(part)
            img[part > 0] = part[part > 0]
        return img
    if kind == 9:  # tempete : grand flocon qui tourne
        return halo(flake(22, 9.5, t * TAU / 6, 0.45, 3))
    return body(1, frame)


SHAPES = {
    1: [("", ".......55", "......558", ".....598", "....598", "...598", "...98", "..8"), ("", "", "...5", "..5598", "..55988", "....988", "......8"), ("", "", "", "....5", "...598", "....98", ".....8"), ("", "", "", "", "....5", "....8")],
    2: [("....9", "....9", "...998", "..99988", ".9699888", ".9998888", "..88888", "...888"), ("", "....9", "...998", "..96988", "..99888", "...888"), ("", "", "....9", "...988", "...888"), ("", "", "", "....9", "....8")],
    4: [("", "..55555", ".5555598", ".9999988", ".9999988", ".9999988", ".9999988", "..99998"), ("", "", "..5555", "..99988", "..99988", "..99988", "...998"), ("", "", "", "...558", "...998", "...998"), ("", "", "", "", "...5", "....8")],
    5: [("", "", "", "", "566999988", ".....8888"), (".......6", "......69", ".....59", "....59", "...98", "..98", ".8"), ("", "", "", "...5", "....69", "......98"), ("", "", "", "", "....6", ".....8")],
    6: [("", "...999", "..99999", ".9999998", "999999888", ".88888888", "..8.8.8.8"), ("", "", "...999", "..999998", ".99998888", "..8.8.88"), ("", "", "", "...9.9", "..9.8.8", "...8.8"), ("", "", "", "...9", "", "......8")],
    7: [("....6", "....6", "....9", "..99599", "6695559 6".replace(" ", ""), "..99599", "....9", "....6", "....6"), ("", "", "...9", "..959", "...9", "", "......6"), ("", ".6", "", "....6", "...656", "....6"), ("", "", "", "", "....6", "", ".......9")],
}


def particle(kind, frame):
    if kind in SHAPES:
        img = glyph(*SHAPES[kind][frame])
        return img if kind == 6 else halo(img)
    if kind == 9:
        return flake(10, [4.6, 4.2, 3.2, 2][frame], frame * 0.35 + 0.26, 0.5, 2)
    img = np.zeros((10, 10), int)  # element commun : petit flocon a six branches
    r = [4, 3.4, 2.6, 1.4][frame]
    for k in range(3):
        a = k * TAU / 6 + frame * 0.3 + 0.52
        stroke(img, [(4.5 - np.cos(a) * r, 4.5 - np.sin(a) * r), (4.5 + np.cos(a) * r, 4.5 + np.sin(a) * r)], 5)
    img[4:6, 4:6] = 6
    return img


def main():
    draw = {
        "tongue_s": lambda f: spikes(12, 18, f, [(0.25, -0.38, 0.55, 0.3), (0.78, 0.36, 0.48, 0.3), (0.5, 0.04, 0.95, 0.42)]),
        "tongue_m": lambda f: spikes(18, 28, f, [(0.2, -0.42, 0.55, 0.26), (0.84, 0.4, 0.5, 0.26), (0.36, -0.12, 0.8, 0.3), (0.6, 0.1, 0.97, 0.36)]),
        "tongue_l": lambda f: spikes(28, 42, f, [(0.16, -0.45, 0.5, 0.2), (0.86, 0.42, 0.5, 0.2), (0.3, -0.2, 0.72, 0.24), (0.72, 0.2, 0.7, 0.24), (0.5, 0.0, 0.97, 0.3)]),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = lambda f, k=k: body(k, f)
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("glace.png", draw, [(58, 52, 66), (18, 35, 63), (31, 90, 140), (58, 160, 216), (111, 211, 242), (184, 241, 255), (255, 255, 255), (127, 150, 168), (70, 95, 175), (130, 160, 225)])


main()
