"""Planche de la famille Soin : feuilles, gouttes et petales qui montent, pousses qui s'ouvrent. Usage : python tools/sprites/vfx/make_heal.py [apercu.png]"""
import numpy as np
from vfx_common import TAU, ball, glyph, grid, halo, outline, paste, polygon, stroke, turned, write_sheet


def leaf(img, x, y, angle, length, width, light=5, dark=4):
    """Feuille pointue posee en (x, y), nervure claire."""
    axis = np.array([np.cos(angle), np.sin(angle)])
    side = np.array([-axis[1], axis[0]]) * width / 2
    base, tip = np.array([x, y]), np.array([x, y]) + axis * length
    part = np.zeros_like(img)
    near, far = base + axis * length * 0.3, base + axis * length * 0.62
    polygon(part, [base, near + side, far + side * 0.8, tip], dark)
    polygon(part, [base, near - side, far - side * 0.8, tip], light)
    if length > 6:
        stroke(part, [base + axis * 1.5, base + axis * length * 0.75], 6)
    return paste(img, halo(part), 0, 0)


def petal_ring(img, cx, cy, count, reach, size, turn, levels=(3, 6, 6)):
    """Corolle de petales ronds ; le bord sombre separe chaque petale."""
    h, w = img.shape
    for k in range(count):
        a = turn + k * TAU / count
        part = halo(ball(w, h, cx + np.cos(a) * reach, cy + np.sin(a) * reach, size, [levels[2], levels[1], levels[0]]), 2)
        paste(img, part, 0, 0)
    return img


def sprout(w, h, frame):
    """Pousse : tige, deux feuilles, bouton qui s'ouvre, puis petales qui s'envolent."""
    img = np.zeros((h, w), int)
    grown = [0.35, 0.6, 0.85, 1.0, 1.0, 1.0, 0.9, 0.0][frame]
    c = w / 2 - 0.5
    sway = [0, 0, 0, 0, 0.7, -0.7, 0, 0][frame]
    top = h - 1 - h * 0.62 * grown
    if frame == 7:
        for k, (px, py) in enumerate([(0.2, 0.25), (0.75, 0.12), (0.5, 0.45)]):
            polygon(img, turned([(-2, 0), (0, -1.3), (2, 0), (0, 1.3)], k, w * px, h * py), [3, 6, 5][k])
        return halo(img, 2)
    stem = [(c, h - 1), (c + sway * 0.5, (top + h) / 2), (c + sway, top)]
    img = halo(stroke(img, stem, 4, 2))
    size = w * 0.46 * grown
    leaf(img, c, h - 3, -TAU * 0.42, size, size * 0.55)
    leaf(img, c + 1, h - 4, -TAU * 0.08, size, size * 0.55, 4, 9)
    if frame >= 2:
        bud = [0, 0, 1.6, 2.2, 2.6, 2.6, 2.2][frame] * w / 12
        petal_ring(img, c + sway, top, 4, bud * 0.95, bud, 0.0)
        r = max(1, round(w / 12))
        x, y = int(c + sway + 0.5), int(top)
        img[y - r + 1:y + r, x - r + 1:x + r] = 9
    return img


def puff(frame):
    """Petale de la trainee."""
    r = [4.6, 4.2, 3.4, 2.6, 1.8, 1.0][frame]
    img = polygon(np.zeros((12, 12), int), turned([(-r, 0), (-r * 0.2, -r * 0.7), (r, 0), (-r * 0.2, r * 0.7)], frame * 0.7 - 0.5, 5.5, 5.5), 3)
    polygon(img, turned([(-r * 0.7, -0.3), (0, -r * 0.6), (r * 0.8, -0.2)], frame * 0.7 - 0.5, 5.5, 5.5), 6 if frame < 3 else 5)
    return halo(img, 2) if frame < 4 else img


def star(frame):
    """Fleur a quatre petales : se lit aussi comme une croix de soin."""
    img = np.zeros((28, 28), int)
    reach, size = [(3.5, 3.4), (6.5, 5.4), (8.2, 4.6), (10.0, 2.4)][frame]
    petal_ring(img, 14, 14, 4, reach, size, 0.0)
    if frame < 3:
        paste(img, halo(ball(28, 28, 14, 14, [2.5, 3.6, 2.6][frame], [6, 5])), 0, 0)
    return img


def burst(frame):
    """Corolle qui s'ouvre, puis feuilles et petales qui se detachent et montent."""
    img = np.zeros((64, 64), int)
    c = 32
    if frame == 0:
        return halo(ball(64, 64, c, c, 9, [6, 6, 5]), 3)
    if frame < 5:
        reach = [0, 10, 16, 20, 22][frame]
        for k in range(8):
            leaf(img, c + np.cos(k * TAU / 8 + 0.39) * reach * 0.6, c + np.sin(k * TAU / 8 + 0.39) * reach * 0.6, k * TAU / 8 + 0.39, [0, 11, 14, 12, 9][frame], [0, 6, 7, 6, 4][frame])
        petal_ring(img, c, c, 8, reach * 0.72, [0, 7, 7.6, 6.2, 4.6][frame], 0.0)
        if frame < 4:
            paste(img, halo(ball(64, 64, c, c, [0, 8, 7, 4][frame], [6, 6, 5, 9]), 3), 0, 0)
        return img
    for k in range(12):
        a = k * TAU / 12 + frame * 0.16
        r = 21 + 2.5 * (frame - 4) + 3 * (k % 2)
        x, y = c + np.cos(a) * r * 0.95, c + np.sin(a) * r * 0.8 - (frame - 4) * 1.5
        size = [7, 5, 3][frame - 5]
        if k % 2:
            leaf(img, x - 2, y, a - 0.8, size, size * 0.6)
        else:
            polygon(img, turned([(-size / 2, 0), (0, -size * 0.4), (size / 2, 0), (0, size * 0.4)], a, x, y), 6 if k % 4 else 3)
    return img


def heart(size, r, level=9, shade=8):
    x, y = grid(size, size)
    c = size / 2
    u, v = (x - c) / r, (y - c * 0.96) / r
    inside = (np.hypot(np.abs(u) - 0.45, v + 0.3) < 0.52) | ((v > -0.25) & (np.abs(u) + v < 0.86) & (np.abs(u) < 0.96))
    img = np.where(inside, np.where(u + v * 0.6 > 0.35, shade, level), 0)
    img[inside & (np.hypot(u + 0.45, v + 0.42) < 0.2)] = 6
    return img


def drop(size, cx, cy, r, levels=(9, 8)):
    """Goutte dressee, pointe en haut, reflet blanc."""
    x, y = grid(size, size)
    d = np.hypot(x - cx, y - cy)
    inside = (d < r) | ((y < cy) & (y > cy - r * 2.1) & (np.abs(x - cx) < r * np.clip((y - cy + r * 2.1) / (r * 2.1), 0, 1) ** 1.2))
    img = np.where(inside, np.where(x - cx + (y - cy) * 0.5 > r * 0.25, levels[1], levels[0]), 0)
    img[np.hypot(x - cx + r * 0.35, y - cy + r * 0.1) < max(r * 0.28, 0.75)] = 6
    return img


def body(kind, frame):
    img = np.zeros((22, 22), int)
    t = frame / 4
    bob = [0, 1, 0, -1][frame]
    if kind == 1:  # rosee : goutte claire coiffee de deux petites feuilles
        paste(img, halo(drop(22, 11, 14, 5.6 + (frame % 2) * 0.4)), 0, 0)
        leaf(img, 10, 5, TAU * 0.52 + bob * 0.1, 8, 4.4)
        leaf(img, 12, 5, -TAU * 0.02 - bob * 0.1, 8, 4.4, 5, 4)
        return img
    if kind == 2:  # seve : rameau couche, grosse perle d'ambre a la coupe
        img = halo(stroke(img, [(1, 13), (8, 11), (14, 12)], 2, 3))
        leaf(img, 5, 11, -TAU * 0.17 + bob * 0.08, 9, 5)
        leaf(img, 6, 14, TAU * 0.16 - bob * 0.08, 8, 5, 5, 4)
        part = halo(ball(22, 22, 15.5, 11.5, 5 + (frame % 2) * 0.5, [6, 9, 9, 8]))
        return paste(img, part, 0, 0)
    if kind == 3:  # coeur de phenix : coeur battant entre deux ailes
        for s in (-1, 1):
            for k in range(3):
                a = -TAU / 4 + s * (1.75 - k * 0.5 + bob * 0.14)
                leaf(img, 10.5 + s * 2, 13 - k, a, 9 + k, 5, 6, 3)
        return paste(img, halo(heart(22, [5.6, 6.4, 5.6, 5.2][frame])), 0, 0)
    if kind == 4:  # baume : botte de trois larges feuilles nouee
        for k, a in enumerate((-0.62, 0.62, 0.0)):
            leaf(img, 4, 11, a + bob * 0.05, 17 if k == 2 else 14, 7, 9 if k == 2 else 5, 8 if k == 2 else 4)
        return paste(img, halo(polygon(np.zeros_like(img), [(3, 8), (6, 8), (6, 14), (3, 14)], 3)), 0, 0)
    if kind == 5:  # pollen : aigrette de grains autour d'un coeur
        for k in range(10):
            a = k * TAU / 10 + t * TAU / 10
            r = 8.6 if (k + frame) % 2 else 6.6
            x, y = 10.5 + np.cos(a) * r, 10.5 + np.sin(a) * r
            stroke(img, [(10.5, 10.5), (x, y)], 4)
            img[int(y - 0.5):int(y + 1.5), int(x - 0.5):int(x + 1.5)] = 9 if k % 2 else 6
        img = halo(img, 2)
        return paste(img, halo(ball(22, 22, 11, 11, 3.6, [6, 9, 8])), 0, 0)
    if kind == 6:  # nectar : fleur a cinq petales qui tourne
        petal_ring(img, 11, 11, 5, 5.6, 4.6, t * TAU / 5, (8, 9, 6))
        return paste(img, halo(ball(22, 22, 11, 11, 3.2, [6, 5, 5])), 0, 0)
    if kind == 7:  # racine : corps fourchu, fanes a l'arriere
        for a in (-0.5, 0.0, 0.5):
            leaf(img, 9, 10, TAU / 2 + a * 1.3 + bob * 0.08, 10, 5)
        part = polygon(np.zeros_like(img), [(7, 7), (10, 5), (13, 6), (17, 5), (21, 1 + frame % 2), (18, 8), (16, 10), (21, 12), (15, 13), (16, 17), (20, 20 - frame % 2), (13, 18), (10, 14), (7, 13)], 9)
        polygon(part, [(8, 11), (14, 11), (16, 17), (20, 20 - frame % 2), (13, 18), (10, 14), (7, 13)], 8)
        stroke(part, [(10, 7), (11, 9)], 8)
        stroke(part, [(14, 8), (15, 9)], 8)
        return paste(img, halo(part), 0, 0)
    if kind == 8:  # essence vitale : orbe a croix claire, battement
        r = [8.4, 9.2, 8.4, 7.8][frame]
        img = halo(ball(22, 22, 11, 11, r, [9, 9, 8, 8]))
        img[9:13, 5:17] = 6
        img[5:17, 9:13] = 6
        img[12, 5:9] = img[12, 13:17] = 5
        return img
    return body(1, frame)


SHAPES = {
    4: [("", "......555", "....59555", "...599554", "..5995544", "..9955444", "..955444", ".9.444"), ("", "", ".....555", "...59954", "..599544", "..95544", ".9.44"), ("", "", "", "....555", "...5954", "..9.44"), ("", "", "", "", "....55", "...94")],
    5: [("", "...6...", "", ".6.999..6", "..99699", "..96699", "..99999", ".6.999", ".....6"), ("", "", "..6..6", "...99", "..9969", "...99", "..6..6"), ("", "", "", "...6", "....99", "....96"), ("", "", "", "", "....9")],
    6: [("", "...99", "..9999", ".969999", ".9669998", "..999988", "...9888", "....88"), ("", "", "...99", "..96999", "..99998", "...9988", "....88"), ("", "", "", "...969", "...9998", "....88"), ("", "", "", "", "....99", "....8")],
    7: [("", ".55", ".4559", "..4.99", ".....99", "...9999", "..98.98", "..8...98", ".......9"), ("", "", "..55", "..4599", "....99", "...998", "...8.98"), ("", "", "", "...59", "....99", "....8"), ("", "", "", "", "....98")],
    8: [("", "...666", "...666", ".6669666", ".6699966", ".6669666", "...666", "...666"), ("", "", "...66", "..6666", "..6966", "..6666", "...66"), ("", "", "", "....6", "...666", "....6"), ("", "", "", "", "....6")],
}


def particle(kind, frame):
    if kind in SHAPES:
        return halo(glyph(*SHAPES[kind][frame]), 2 if kind in (5, 8) else 1)
    if kind == 1:
        return halo(drop(10, 5, 6.4 - frame * 0.4, [2.9, 2.4, 1.8, 1.1][frame], (5, 9)), 2)
    if kind == 2:
        return halo(ball(10, 10, 5, 5, [3.2, 2.8, 2.1, 1.3][frame], [6, 9, 8]))
    if kind == 3:
        return halo(heart(10, [4.2, 3.6, 2.8, 1.8][frame]))
    return particle(1, frame)


def main():
    draw = {
        "tongue_s": lambda f: sprout(12, 18, f), "tongue_m": lambda f: sprout(18, 28, f), "tongue_l": lambda f: sprout(28, 42, f),
        "puff": puff, "star": star, "burst": burst,
    }
    for k in range(1, 10):
        draw[f"body_{k}"] = lambda f, k=k: body(k, f)
        draw[f"particle_{k}"] = lambda f, k=k: particle(k, f)
    write_sheet("soin.png", draw, [(58, 52, 66), (51, 18, 31), (156, 47, 85), (232, 102, 143), (127, 214, 106), (198, 245, 154), (255, 244, 246), (106, 85, 96), (178, 110, 60), (225, 165, 95)])


main()
