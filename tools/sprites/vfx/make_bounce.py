"""Planche de la famille Rebond : bille elastique, ressorts et anneaux nets. Usage : python tools/sprites/vfx/make_bounce.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, grid, halo, stroke, turned, write_sheet


def oval(w, h, cx, cy, rx, ry, thick, level):
    """Anneau net, epaisseur en blocs."""
    x, y = grid(w, h)
    outer = np.hypot((x - cx) / rx, (y - cy) / ry) < 1
    inner = np.hypot((x - cx) / max(rx - thick, 0.1), (y - cy) / max(ry - thick, 0.1)) < 1
    return np.where(outer & ~inner, level, 0)


def coil(img, a, b, width, turns, level=5, shade=3):
    """Ressort vu de cote entre deux points : brins avant clairs, brins arriere sombres."""
    a, b = np.array(a, float), np.array(b, float)
    along = b - a
    normal = np.array([-along[1], along[0]]) / max(np.hypot(*along), 0.01) * width / 2
    points = [a + along * k / (turns * 2) + normal * (1 if k % 2 else -1) for k in range(turns * 2 + 1)]
    part = np.zeros_like(img)
    for k in range(turns * 2):
        stroke(part, points[k:k + 2], level if k % 2 == 0 else shade, 2 if k % 2 == 0 else 1)
    part = halo(part)
    img[part > 0] = part[part > 0]
    return img


def spring(w, h, frame):
    """Ressort pose : ecrase, detendu, puis il oscille et se couche."""
    img = np.zeros((h, w), int)
    top = [0.72, 0.3, 0.06, 0.2, 0.1, 0.16, 0.45, 0.75][frame]
    width = w * [0.8, 0.62, 0.46, 0.56, 0.5, 0.54, 0.66, 0.8][frame]
    coil(img, (w / 2 - 0.5, h - 2), (w / 2 - 0.5, h * top + 1), width, 3 if h < 30 else 4)
    cap = halo(oval(w, h, w / 2, h * top + 1.5, width / 2 + 0.5, 2, 2, 6))
    img[cap > 0] = cap[cap > 0]
    return img


def puff(frame):
    """Arc de la trainee : un demi-anneau qui s'ouvre."""
    x, y = grid(12, 12)
    r = [3.0, 3.8, 4.6, 5.2, 5.4, 5.4][frame]
    img = oval(12, 12, 6, 6, r, r, 2 if frame < 3 else 1, [6, 5, 5, 4, 3, 2][frame])
    img[(x > 6.5) if frame < 4 else (x > 4)] = 0
    return halo(img) if frame < 4 else img


def star(frame):
    """Choc : pastille, puis quatre arcs qui s'ecartent."""
    if frame == 0:
        return halo(ball(28, 28, 14, 14, 6, [6, 6, 5]), 3)
    x, y = grid(28, 28)
    r = [0, 9, 11.5, 13][frame]
    img = oval(28, 28, 14, 14, r, r, [0, 4, 3, 1.4][frame], [0, 6, 5, 4][frame])
    a = np.arctan2(y - 14, x - 14) / TAU * 4 % 1
    img[np.abs(a - 0.5) < [0, 0.06, 0.16, 0.26][frame]] = 0
    return halo(img) if frame < 3 else img


def burst(frame):
    """Point de choc : disque ecrase, anneau net qui claque, ressorts projetes, second anneau plus faible."""
    img = np.zeros((64, 64), int)
    c = 32
    if frame == 0:
        return halo(ball(64, 64, c, c, 10, [6, 6, 6, 5]), 4)
    reach = [0, 16, 23, 27, 25, 28, 29, 30][frame]
    for k in range(6):
        d = np.array([np.cos(k * TAU / 6 + 0.26), np.sin(k * TAU / 6 + 0.26)])
        start = [0, 7, 9, 13, 16, 20, 23, 0][frame]
        if frame < 7:
            coil(img, c + d * start, c + d * reach, [0, 7, 6, 5, 6, 5, 4][frame], [0, 2, 3, 3, 2, 2, 1][frame], 5 if frame < 5 else 9, 3)
    outer = [0, 13, 21, 27, 30, 31, 31.5, 31.5][frame]
    ring = oval(64, 64, c, c, outer, outer, [0, 5, 4, 3, 2, 1.4, 1, 1][frame], [0, 6, 6, 5, 5, 4, 3, 2][frame])
    ring = halo(ring) if frame < 5 else ring
    img[ring > 0] = ring[ring > 0]
    if frame in (3, 4, 5):
        echo = oval(64, 64, c, c, [8, 14, 18][frame - 3], [8, 14, 18][frame - 3], [3, 2, 1][frame - 3], [6, 5, 4][frame - 3])
        img[echo > 0] = echo[echo > 0]
    return img


def body(frame):
    """Bille a bandes. 0 ronde, 1 ecrasee contre un mur vertical, 2 etiree vers la droite, 3 un peu etiree."""
    rx, ry = [(8.4, 8.4), (5.0, 10.6), (10.8, 5.8), (9.4, 7.4)][frame]
    x, y = grid(22, 22)
    u, v = (x - 11) / rx, (y - 11) / ry
    inside = np.hypot(u, v) < 1
    img = np.where(inside, 4, 0)
    img[inside & (u * 0.5 + v * 0.85 > 0.42)] = 3
    band = np.abs(u * 0.8 - v * 0.6 + 0.1 * np.sin(v * 3))
    img[inside & (band < 0.3)] = 9
    img[inside & (band < 0.3) & (u * 0.5 + v * 0.85 > 0.42)] = 8
    img[np.hypot((u + 0.38) * 1.1, v + 0.42) < 0.27] = 6
    return halo(img)


def particle(kind, frame):
    if kind % 3 == 1:  # petit anneau
        r = [2.6, 3.4, 4.2, 4.4][frame]
        img = oval(10, 10, 5, 5, r, r, [2, 1.6, 1.2, 1][frame], [6, 5, 4, 3][frame])
        return halo(img) if frame < 3 else img
    if kind % 3 == 2:  # bille
        return halo(ball(10, 10, 5, 5, [3.6, 3, 2.2, 1.2][frame], [6, 9, 8]))
    ends = [((2, 8), (7, 2)), ((2, 7), (7, 3)), ((3, 6), (6, 4)), ((4, 5), (6, 5))][frame]  # ressort
    return coil(np.zeros((10, 10), int), *ends, 4 - frame * 0.6, 2 if frame < 2 else 1)


def main():
    draw = {
        "tongue_s": lambda f: spring(12, 18, f), "tongue_m": lambda f: spring(18, 28, f), "tongue_l": lambda f: spring(28, 42, f),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = body
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("rebond.png", draw, [(58, 52, 66), (11, 42, 48), (19, 102, 107), (31, 167, 159), (79, 220, 200), (169, 247, 230), (242, 255, 251), (76, 100, 102), (190, 90, 70), (240, 150, 110)])


main()
