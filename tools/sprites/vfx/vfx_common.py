"""Outils communs des planches indexees d'effets de mixture (make_fire.py, make_ice.py, make_poison.py, make_electric.py, make_blast.py).
Rouge = niveau * 25 : 1 contour, 2 a 6 du sombre au blanc, 7 fumee, 8 et 9 matiere de l'ingredient."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[3] / "assets/effects/mixtures"
TAU = 2 * np.pi
LAYOUT = {  # nom: (y, largeur, hauteur, images), a garder identique a PixelSprites.SPRITES
    "tongue_s": (0, 12, 18, 8), "tongue_m": (18, 18, 28, 8), "tongue_l": (46, 28, 42, 8),
    "puff": (88, 12, 12, 6), "star": (100, 28, 28, 4), "burst": (128, 64, 64, 8),
    **{f"body_{k}": (192 + 22 * (k - 1), 22, 22, 4) for k in range(1, 10)},
    **{f"particle_{k}": (390 + 10 * (k - 1), 10, 10, 4) for k in range(1, 10)},
}


def outline(img):
    solid = np.pad(img > 0, 1)
    near = solid[:-2, 1:-1] & solid[2:, 1:-1] & solid[1:-1, :-2] & solid[1:-1, 2:]
    img[(img > 0) & ~near] = 1
    return img


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x + 0.5, y + 0.5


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


def glyph(*rows):
    return np.array([[0 if c == "." else int(c) for c in row.ljust(10, ".")] for row in rows + ("",) * (10 - len(rows))])


def save(name, img):
    red = (img * 25).astype(np.uint8)
    alpha = np.where(img > 0, 255, 0).astype(np.uint8)
    Image.fromarray(np.dstack([red, red, red, alpha])).save(OUT / name)


def halo(img, level=1):
    """Contour ajoute autour du dessin, pour les traits fins qu'outline() effacerait."""
    solid = np.pad(img > 0, 1)
    near = solid[:-2, 1:-1] | solid[2:, 1:-1] | solid[1:-1, :-2] | solid[1:-1, 2:]
    return np.where((img == 0) & near, level, img)


def polygon(img, points, level):
    layer = Image.new("L", img.shape[::-1])
    ImageDraw.Draw(layer).polygon([(round(x), round(y)) for x, y in points], fill=1)
    img[np.array(layer) > 0] = level
    return img


def stroke(img, points, level, width=1):
    layer = Image.new("L", img.shape[::-1])
    ImageDraw.Draw(layer).line([(round(x), round(y)) for x, y in points], fill=1, width=width)
    img[np.array(layer) > 0] = level
    return img


def turned(points, angle, cx=10.5, cy=10.5):
    c, s = np.cos(angle), np.sin(angle)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in points]


def paste(img, part, x, y):
    h, w = part.shape
    view = img[y:y + h, x:x + w]
    view[part > 0] = part[part > 0]
    return img


def write_sheet(name, draw, colors):
    """Assemble la planche ; un argument sur la ligne de commande ecrit un apercu en couleur, agrandi 3 fois."""
    sheet = np.zeros((480, 512), int)
    for key, (y, w, h, frames) in LAYOUT.items():
        for f in range(frames):
            img = draw[key](f)
            assert img.shape == (h, w), key
            sheet[y:y + h, f * w:f * w + w] = img
    save(name, sheet)
    if len(sys.argv) > 1:
        Image.fromarray(np.array(colors, np.uint8)[sheet]).resize((1536, 1440), 0).save(sys.argv[1])
