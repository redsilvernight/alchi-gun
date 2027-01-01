"""Icones d'ingredients refaites car confondues avec d'autres : python tools/sprites/decors/icons.py <dossier des planches locales>. Les autres icones sont conservees."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from palette import RAMPS, rgb, save
from props import cut_out

FOLDER = "assets/icons/ingredients/"
SIZE = 64
COLORS = 14
# Icone : (planche, plus grand cote en pixels)
BOARDS = {
    "etincelle_vive": ("etincelle_vive-142", 56),
    "griffe_orage": ("griffe_orage-141", 54),
    "nerf_foudre": ("nerf_foudre-142", 56),
    "statique_residuelle": ("statique_residuelle-141", 56),
    "rosee_bienfaisante": ("rosee_bienfaisante-143", 58),
    "bave_toxique": ("bave_toxique-141", 54),
    "essence_vitale": ("essence_vitale-142", 58),
    "seve_de_vie": ("seve_de_vie-142", 58),
    "nectar_ambroisie": ("nectar_ambroisie-142", 56),
    "souffle_hivernal": ("souffle_hivernal-143", 54),
}


def shade(pixels, alpha):
    """Volume : arete claire en haut a gauche, deux tons d'ombre en bas a droite, comme sur les icones conservees."""
    def reach(steps):
        moved = np.zeros_like(alpha)
        if steps > 0:
            moved[:-steps, :-steps] = alpha[steps:, steps:]
        else:
            moved[-steps:, -steps:] = alpha[:steps, :steps]
        return moved
    light, soft, deep = alpha & ~reach(-5), alpha & ~reach(10), alpha & ~reach(5)
    color = pixels[..., :3].astype(float)
    for mask, factor, tint in ((soft & ~light, 0.8, (0, 0, 6)), (deep & ~light, 0.72, (0, 0, 10)), (light & ~deep, 0.6, (102, 102, 98))):
        color[mask] = color[mask] * factor + tint
    pixels[..., :3] = np.clip(color, 0, 255).astype(np.uint8)


def bolt(draw, x, y, size=1):
    """Petit eclair de deux pixels de large."""
    points = [(x + 4 * size, y), (x, y + 5 * size), (x + 4 * size, y + 5 * size), (x + size, y + 11 * size)]
    draw.line(points, fill=(*rgb(RAMPS["contour"][0]), 255), width=6)
    draw.line(points, fill=(255, 214, 50, 255), width=3)
    draw.line(points[:2], fill=(255, 250, 200, 255), width=1)


def drop(draw, x, y):
    draw.polygon([(x, y - 6), (x + 5, y + 3), (x + 3, y + 7), (x - 3, y + 7), (x - 5, y + 3)], fill=(*rgb(RAMPS["contour"][0]), 255))
    draw.polygon([(x, y - 3), (x + 3, y + 3), (x + 2, y + 5), (x - 2, y + 5), (x - 3, y + 3)], fill=(96, 200, 60, 255))
    draw.line((x - 1, y + 1, x - 2, y + 3), fill=(214, 250, 160, 255))


def finish(name, image):
    draw = ImageDraw.Draw(image)
    if name == "etincelle_vive":
        for reach, waist, color in ((17, 6, (255, 244, 150, 255)), (9, 4, (255, 255, 240, 255))):
            tips = [(32, 32 - reach), (32 + waist, 32 - waist), (32 + reach, 32), (32 + waist, 32 + waist), (32, 32 + reach), (32 - waist, 32 + waist), (32 - reach, 32), (32 - waist, 32 - waist)]
            draw.polygon(tips, fill=color)
    elif name == "statique_residuelle":
        bolt(draw, 6, 5)
        bolt(draw, 50, 12)
        bolt(draw, 28, 26, 2)
    elif name == "griffe_orage":
        bolt(draw, 28, 24, 2)
    elif name == "seve_de_vie":
        drop(draw, 20, 50)
        drop(draw, 36, 42)
        drop(draw, 52, 34)


def from_board(name, path, longest):
    cut = cut_out(path)
    if name == "nerf_foudre":
        # Le trou de la bobine garde le fond de la planche : gris clair sans couleur.
        data = np.array(cut)
        gray = (np.ptp(data[..., :3].astype(int), axis=-1) < 14) & (data[..., 0] > 150)
        data[gray, 3] = 0
        cut = Image.fromarray(data)
    scale = longest / max(cut.size)
    size = (round(cut.width * scale), round(cut.height * scale))
    alpha = np.array(cut.getchannel("A").resize(size, Image.BOX)) > 127
    small = cut.convert("RGB").resize(size, Image.NEAREST).quantize(COLORS, dither=Image.Dither.NONE).convert("RGB")
    pixels = np.dstack([np.array(small), np.where(alpha, 255, 0).astype(np.uint8)])
    if name == "souffle_hivernal":
        pixels[..., :3] = (pixels[..., :3] * [0.7, 0.9, 1.0]).astype(np.uint8)
    shade(pixels, alpha)
    edge = np.pad(alpha, 1)
    inner = edge[1:-1, 1:-1] & edge[:-2, 1:-1] & edge[2:, 1:-1] & edge[1:-1, :-2] & edge[1:-1, 2:]
    pixels[alpha & ~inner, :3] = rgb(RAMPS["contour"][0])
    canvas = Image.new("RGBA", (SIZE, SIZE))
    canvas.paste(Image.fromarray(pixels), ((SIZE - size[0]) // 2, (SIZE - size[1]) // 2))
    finish(name, canvas)
    return np.array(canvas)


def voltaic_arc():
    """Deux electrodes de cuivre reliees par un arc : dessine a 32 pixels puis double."""
    image = Image.new("RGBA", (32, 32))
    draw = ImageDraw.Draw(image)
    dark = (*rgb(RAMPS["contour"][0]), 255)
    copper = [(*rgb(code), 255) for code in RAMPS["rouille"]]
    for x, side in ((3, 1), (22, -1)):
        draw.rectangle((x, 15, x + 6, 29), fill=dark)
        draw.rectangle((x + 1, 16, x + 5, 28), fill=copper[3])
        draw.line((x + 1, 16, x + 1, 28), fill=copper[5])
        draw.line((x + 5, 17, x + 5, 28), fill=copper[2])
        for y in (20, 24):
            draw.line((x + 1, y, x + 5, y), fill=copper[1])
        draw.rectangle((x + 1, 10, x + 5, 15), fill=dark)
        draw.rectangle((x + 2, 11, x + 4, 14), fill=copper[4])
    points = [(6, 10), (9, 4), (12, 9), (15, 2), (18, 8), (22, 4), (25, 10)]
    draw.line(points, fill=dark, width=5)
    draw.line(points, fill=(255, 208, 40, 255), width=3)
    draw.line(points, fill=(255, 250, 200, 255), width=1)
    draw.rectangle((1, 28, 30, 31), fill=dark)
    draw.rectangle((2, 29, 29, 30), fill=(*rgb(RAMPS["ardoise"][3]), 255))
    return np.array(image.resize((SIZE, SIZE), Image.NEAREST))


if __name__ == "__main__":
    boards = Path(sys.argv[1])
    for icon, (board, side) in BOARDS.items():
        save(from_board(icon, boards / f"{board}.png", side), f"{FOLDER}{icon}.png")
    save(voltaic_arc(), f"{FOLDER}arc_voltaique.png")
