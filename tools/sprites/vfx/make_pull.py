"""Planche de la famille Attraction : astre noir cercle, eclats de sol arraches, implosion. Usage : python tools/sprites/vfx/make_pull.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, grid, halo, paste, polygon, stroke, turned, write_sheet

rng = np.random.default_rng(23)
CHIPS = rng.uniform(-1, 1, (40, 3))


def curl(img, cx, cy, r, start, sweep, level, thick=1, tighten=0.75):
    """Bras de spirale : part du bord et se resserre vers le centre."""
    points = []
    for s in np.linspace(0, 1, 12):
        a, d = start + sweep * s, r * (1 - tighten * s)
        points.append((cx + np.cos(a) * d - 0.5, cy + np.sin(a) * d - 0.5))
    stroke(img, points, level, thick)
    return stroke(img, points[:5], min(level + 1, 6), thick)


def shard(w, h, frame):
    """Eclat de sol : se decolle, monte en tournant, s'amincit."""
    img = np.zeros((h, w), int)
    lift = [0.0, 0.08, 0.2, 0.32, 0.45, 0.58, 0.7, 0.8][frame]
    size = [0.5, 0.95, 1.0, 1.0, 0.9, 0.75, 0.5, 0.28][frame] * w * 0.42
    x, y = w / 2, h - 1 - size * 0.9 - lift * (h - size * 2)
    angle = 0.2 + frame * 0.32
    outline_points = [(-0.75, 0.55), (-0.5, -0.7), (0.2, -1.0), (0.8, -0.1), (0.35, 0.9)]
    points = turned([(px * size, py * size) for px, py in outline_points], angle, x, y)
    polygon(img, points, 8)
    polygon(img, [points[1], points[2], (x, y)], 9)
    polygon(img, [points[0], points[1], (x, y)], 4 if frame % 2 else 3)
    img = halo(img)
    if frame < 5:  # ombre et poussiere aspiree sous l'eclat
        img[h - 1, int(w * 0.25):int(w * 0.75)] = 2
        for k in range(3):
            px, py = int(w * (0.5 + CHIPS[k][0] * 0.4)), int(h - 2 - (frame * 2 + k * 3) % (h * 0.5))
            if img[py, px] == 0:
                img[py, px] = 5
    return img


def puff(frame):
    """Virgule sombre qui s'enroule sur elle-meme."""
    img = np.zeros((12, 12), int)
    r = [5.2, 4.8, 4.2, 3.4, 2.4, 1.4][frame]
    curl(img, 6, 6, r, frame * 0.9, 3.6, [4, 4, 4, 3, 3, 2][frame], 2 if frame < 3 else 1)
    return halo(img) if frame < 4 else img


def star(frame):
    """Quatre aiguilles pointees vers le centre, qui s'y referment."""
    img = np.zeros((28, 28), int)
    outer, inner = [(13, 6), (13, 3), (9, 1), (5, 0)][frame]
    for k in range(4):
        a = k * TAU / 4 + frame * 0.28
        polygon(img, turned([(outer, -2.2), (inner, 0), (outer, 2.2)], a, 13.5, 13.5), 5)
        stroke(img, turned([(outer, 0), (inner, 0)], a, 13.5, 13.5), 6)
    img = halo(img)
    return paste(img, halo(ball(28, 28, 14, 14, [2, 3, 3.6, 4.4][frame], [1, 1, 1]), 5), 0, 0)


def burst(frame):
    """Implosion : grands bras qui se resserrent, coeur blanc bref, puis trou noir cercle qui se ferme."""
    img = np.zeros((64, 64), int)
    c = 32
    reach = [31, 30, 28, 24, 20, 16, 12, 8][frame]
    for k in range(5):
        a = k * TAU / 5 + frame * 0.55
        part = curl(np.zeros_like(img), c, c, reach, a, 2.6, 4 if frame < 5 else 3, [4, 4, 4, 3, 3, 2, 2, 1][frame], 0.8)
        paste(img, halo(part), 0, 0)
    for k in range(14):  # eclats aspires
        a = CHIPS[k][0] * np.pi + frame * 0.4
        r = 31 - (frame * 4 + abs(CHIPS[k][1]) * 20) % 27
        polygon(img, turned([(-2, 1), (0, -2), (2, 0)], a, c + np.cos(a) * r, c + np.sin(a) * r), 9 if k % 2 else 5)
    hole = [3, 5, 7.5, 9, 9.5, 8, 6, 3][frame]
    glow = [6, 6, 6, 5, 5, 4, 4, 3][frame]
    paste(img, halo(halo(ball(64, 64, c, c, hole, [1, 1, 1]), glow), glow if frame < 5 else 1), 0, 0)
    return img


def body(frame):
    """Astre noir au bord lumineux, anneau incline qui tourne."""
    img = np.zeros((22, 22), int)
    x, y = grid(22, 22)
    tilt = [-0.3, -0.1, 0.1, -0.1][frame]
    u = (x - 11) * np.cos(tilt) + (y - 11) * np.sin(tilt)
    v = -(x - 11) * np.sin(tilt) + (y - 11) * np.cos(tilt)
    ring = np.hypot(u / 10.6, v / 3.8)
    band = (ring < 1) & (ring > 0.66)
    spot = np.arctan2(v / 3.8, u / 10.6) / TAU * 3 + frame * 0.25
    colors = np.where(spot % 1 < 0.35, 6, np.where(spot % 1 < 0.7, 5, 9))
    img[band] = colors[band]
    img = halo(img)
    paste(img, halo(halo(ball(22, 22, 11, 11, 5.6, [2, 1, 1, 1]), 4)), 0, 0)
    front = band & (v > 0)
    img[front] = colors[front]
    img[halo(np.where(front, 2, 0)) == 1] = 1
    return img


def particle(kind, frame):
    img = np.zeros((10, 10), int)
    if kind % 3 == 1:  # eclat de pierre
        r = [4.2, 3.5, 2.6, 1.6][frame]
        points = turned([(-r * 0.8, r * 0.5), (-r * 0.3, -r), (r, -r * 0.2), (r * 0.3, r * 0.8)], frame * 0.9, 4.7, 4.7)
        polygon(img, points, 8)
        polygon(img, points[:3], 9)
        return halo(img, 3)
    if kind % 3 == 2:  # etoile happee
        r = [4, 3.2, 2.4, 1.2][frame]
        stroke(img, [(4.5 - r, 4.5), (4.5 + r, 4.5)], 5)
        stroke(img, [(4.5, 4.5 - r), (4.5, 4.5 + r)], 5)
        img[4:6, 4:6] = 6
        return halo(img, 2)
    curl(img, 5, 5, [4.4, 3.8, 3, 2][frame], frame * 1.2, 3.8, [5, 5, 4, 4][frame], 1)
    return halo(img)


def main():
    draw = {
        "tongue_s": lambda f: shard(12, 18, f), "tongue_m": lambda f: shard(18, 28, f), "tongue_l": lambda f: shard(28, 42, f),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = body
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("attraction.png", draw, [(58, 52, 66), (18, 8, 31), (58, 22, 99), (107, 47, 176), (160, 92, 240), (208, 164, 255), (247, 236, 255), (58, 48, 72), (72, 58, 92), (118, 100, 146)])


main()
