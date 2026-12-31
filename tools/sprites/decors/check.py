"""Controle des decors : python tools/sprites/decors/check.py. Dimensions d'origine, transparence nette, raccords des sols et des murs pas plus visibles qu'avant. Sort en erreur au premier ecart."""
import re
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw

from palette import ORIGIN, ROOT, luma, original

TILE = 64
FLOOR, NORTH, SOUTH, WEST, EAST = (2, 1), (3, 0), (1, 2), (1, 0), (3, 2)
# Voisinages poses par WallTilePainter : (tuile, voisine a droite) puis (tuile, voisine dessous).
RIGHT = [(FLOOR, FLOOR), (NORTH, NORTH), (SOUTH, SOUTH), (WEST, FLOOR), (FLOOR, EAST)]
BELOW = [(FLOOR, FLOOR), (WEST, WEST), (EAST, EAST), (NORTH, FLOOR), (FLOOR, SOUTH)]


def tile(light, cell):
    return light[cell[1] * TILE:(cell[1] + 1) * TILE, cell[0] * TILE:(cell[0] + 1) * TILE]


def seams(old, new):
    """Part des voisins presque egaux a l'origine que la recoloration separe : au pire raccord, puis a l'interieur des memes tuiles. Une recoloration sans defaut donne la meme part des deux cotes."""
    before, after = luma(old.astype(float)), luma(new.astype(float))

    def split(a, b, c, d):
        twins = np.abs(a - b) < 6
        return (np.abs(c - d)[twins] > 6).mean() if twins.any() else 0.0

    worst, inside = 0.0, []
    for axis, pairs in ((1, RIGHT), (0, BELOW)):
        for first, second in pairs:
            edges = [np.take(tile(light, cell), index, axis) for light in (before, after) for cell, index in ((first, -1), (second, 0))]
            worst = max(worst, split(*edges))
            a, c = tile(before, first), tile(after, first)
            index = np.arange(TILE - 1)
            inside.append(split(np.take(a, index, axis), np.take(a, index + 1, axis), np.take(c, index, axis), np.take(c, index + 1, axis)))
    return worst, float(np.mean(inside))


def collision(name):
    """Part de la collision dans le vide et part du dessin couverte, pour un accessoire bas de la crypte."""
    text = (ROOT / "resources/tilesets/dungeon_crypt_terrain.tres").read_text(encoding="utf-8")
    source = re.search(rf'props/{name}\.png" id="([^"]+)"', text)[1]
    block = text.split(f'texture = ExtResource("{source}")')[1].split("[sub_resource")[0]
    polygons = re.findall(r"physics_layer_0/polygon_\d+/points = PackedVector2Array\(([^)]*)", block)
    solid = np.array(Image.open(ROOT / f"assets/tiles/props/{name}.png"))[..., 3] > 0
    height, width = solid.shape
    image = Image.new("1", (width, height))
    for points in polygons:
        values = [float(value) for value in points.split(",")]
        ImageDraw.Draw(image).polygon([(x + width / 2, y + height / 2) for x, y in zip(values[::2], values[1::2])], fill=1)
    area = np.array(image)
    return (area & ~solid).sum() / area.sum(), (area & solid).sum() / solid.sum()


def main():
    errors = []
    changed = subprocess.run(["git", "diff", "--name-only", ORIGIN, "--", "assets/tiles", "assets/icons", "assets/ui"], cwd=ROOT, capture_output=True, text=True, check=True).stdout.split()
    images = [path for path in changed if path.endswith(".png")]
    for path in images:
        new = np.array(Image.open(ROOT / path).convert("RGBA"))
        if not set(np.unique(new[..., 3])) <= {0, 255}:
            errors.append(f"{path} : transparence partielle")
        if subprocess.run(["git", "cat-file", "-e", f"{ORIGIN}:{path}"], cwd=ROOT, capture_output=True).returncode:
            continue
        old = original(path)
        if old.shape != new.shape:
            errors.append(f"{path} : {old.shape} devient {new.shape}")
        if path.endswith("_sheet.png"):
            worst, inside = seams(old, new)
            print(f"{path} : voisins separes au pire raccord {worst:.0%}, a l'interieur {inside:.0%}")
            if worst > inside + 0.05:
                errors.append(f"{path} : raccord abime par la recoloration")
    for name in ("sarcophage_brise", "statue_effondree"):
        empty, covered = collision(name)
        print(f"{name} : collision dans le vide {empty:.0%}, dessin couvert {covered:.0%}")
        if empty > 0.1 or covered < 0.9:
            errors.append(f"{name} : collision decalee du dessin")
    print(f"{len(images)} images controlees, {len(errors)} erreur(s)")
    print("\n".join(errors))
    sys.exit(bool(errors))


if __name__ == "__main__":
    main()
