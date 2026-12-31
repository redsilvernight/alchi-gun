"""Accessoires : python tools/sprites/decors/props.py [dossier des planches locales].
RECOLOR garde le dessin d'origine et change les matieres. DRAWN est trace ici. REDUCED vient d'une planche locale, ramenee a la grille et a la palette ; sans dossier, ces fichiers sont laisses tels quels."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from palette import RAMPS, hsv, original, ramp_map, rgb, save

PROPS = "assets/tiles/props/"
# Fichier : [(teinte min, teinte max, saturation min, rampe, premier ton, dernier ton)], premiere regle qui convient, le reste ne change pas.
ANY = (0, 361)
RECOLOR = {
    "stalagmite": [(*ANY, 0, "ardoise", 1, 6)],
    "rocher_eboulis": [(*ANY, 0, "ardoise", 0, 6)],
    "colonne_calcaire": [(*ANY, 0, "ardoise", 0, 6)],
    "petits_cailloux": [(*ANY, 0, "ardoise", 0, 6)],
    "gravats_pierre": [(*ANY, 0, "ardoise", 0, 6)],
    "pilier_fissure": [(*ANY, 0, "calcaire", 0, 6)],
    "ossements_epars": [(*ANY, 0, "os", 0, 5)],
    "cage_ossements": [(*ANY, 0, "cuir", 0, 6)],
    "cage_rouillee": [(100, 220, 0.12, "ardoise", 0, 5), (45, 100, 0.3, "olive", 0, 4), (*ANY, 0, "rouille", 0, 5)],
    "fioles_brisees_eparses": [(*ANY, 0, "verre", 0, 6)],
    "fiole_geante_brisee": [(280, 360, 0.2, "cuir", 0, 4), (*ANY, 0, "verre", 0, 5)],
    "tonneau_chimique_fuyant": [(265, 330, 0.35, "olive", 0, 4), (200, 265, 0, "ardoise", 0, 5), (330, 361, 0, "cuir", 0, 5), (0, 60, 0.2, "cuir", 0, 6)],
    "alambic_abandonne": [(0, 60, 0.45, "rouille", 0, 6), (*ANY, 0, "calcaire", 0, 6)],
    "cristaux_lumineux": [(160, 215, 0.3, "verre", 1, 6)],
}
REDUCED = {
    "sarcophage_brise": ("sarcophage-42", (160, 96), (104, 88), (77, 47), 0),
    "champignons_phosphorescents": ("champignons-43", (128, 128), (88, 78), (66, 64), 0),
    "amas_cristaux": ("amas_cristaux-43", (128, 128), (62, 56), (64, 74), 0),
}


def recolor(name, rules):
    pixels = original(f"{PROPS}{name}.png")
    source = pixels.copy()
    hue, sat, value = hsv(source)
    left = source[..., 3] > 127
    dark = value < 0.13
    for low, high, min_sat, ramp, first, last in rules:
        mask = left & ~dark & (hue >= low) & (hue < high) & (sat >= min_sat)
        ramp_map(pixels, mask, ramp, None, None, first, last)
        left &= ~mask
    pixels[(source[..., 3] > 127) & dark, :3] = rgb(RAMPS["contour"][0])
    save(pixels, f"{PROPS}{name}.png")


def outline(pixels):
    solid = pixels[..., 3] > 0
    inner = solid.copy()
    for axis in (0, 1):
        for shift in (1, -1):
            inner &= np.roll(solid, shift, axis)
    pixels[solid & ~inner, :3] = rgb(RAMPS["contour"][0])


def cut_out(path, turn=0):
    """Detoure une planche : fond clair relie aux bords, transparent."""
    image = Image.open(path).convert("RGB").resize((504, 504), Image.BOX)
    data = np.array(image).astype(int)
    gray = (np.abs(data - data[4, 4]).max(-1) < 34)
    background = np.zeros(gray.shape, bool)
    background[0], background[-1], background[:, 0], background[:, -1] = True, True, True, True
    background &= gray
    while True:
        grown = background.copy()
        for axis in (0, 1):
            for shift in (1, -1):
                grown |= np.roll(background, shift, axis)
        grown &= gray
        if (grown == background).all():
            break
        background = grown
    cut = Image.fromarray(np.dstack([data.astype(np.uint8), np.where(background, 0, 255).astype(np.uint8)]))
    cut = cut.rotate(turn, expand=True)
    return cut.crop(cut.getchannel("A").point(lambda a: 255 if a > 127 else 0).getbbox())


def quantize(image, ramps):
    """Ramene chaque pixel au ton le plus proche des rampes."""
    pixels = np.array(image)
    tones = np.array([rgb(code) for ramp in ramps for code in RAMPS[ramp]])
    distance = ((pixels[..., None, :3].astype(int) - tones) * [0.55, 0.77, 0.33]) ** 2
    pixels[..., :3] = tones[distance.sum(-1).argmin(-1)]
    pixels[..., 3] = np.where(pixels[..., 3] > 127, 255, 0)
    return pixels


def shrink(image, size, ramps=("contour", "ardoise", "cuir", "os", "rouille", "calcaire")):
    premultiplied = np.array(image).astype(float)
    premultiplied[..., :3] *= premultiplied[..., 3:] / 255
    channels = [Image.fromarray(premultiplied[..., k].astype(np.float32)).resize(size, Image.BOX) for k in range(4)]
    small = np.dstack([np.array(channel) for channel in channels])
    small[..., :3] /= np.maximum(small[..., 3:] / 255, 0.01)
    pixels = quantize(Image.fromarray(np.clip(small, 0, 255).astype(np.uint8)), ramps)
    outline(pixels)
    return pixels


def place(canvas_size, pixels, center):
    canvas = Image.new("RGBA", canvas_size)
    image = Image.fromarray(pixels)
    canvas.paste(image, (center[0] - image.width // 2, center[1] - image.height // 2), image)
    return np.array(canvas)


def reduce_boards(folder):
    for name, (board, canvas, size, center, turn) in REDUCED.items():
        save(place(canvas, shrink(cut_out(folder / f"{board}.png", turn), size), center), f"{PROPS}{name}.png")
    # Statue tombee : couchee puis brisee a la taille, avec eclats.
    body = shrink(cut_out(folder / "statue_effondree-42.png", 90), (112, 60), ("contour", "ardoise", "calcaire"))
    canvas = Image.new("RGBA", (160, 128))
    image = Image.fromarray(body)
    cut = np.arange(60) // 6 % 3 * 3
    for part, (dx, dy) in enumerate(((0, 0), (7, 5))):
        piece = body.copy()
        columns = np.arange(112)[None, :] >= (62 + cut)[:, None]
        piece[columns if part == 0 else ~columns] = 0
        outline(piece)
        image = Image.fromarray(piece)
        canvas.alpha_composite(image, (23 + dx, 46 + dy))
    pixels = np.array(canvas)
    for x, y, w in ((84, 104, 5), (92, 108, 3), (76, 109, 4), (100, 46, 4)):
        pixels[y:y + w, x:x + w + 1] = (*rgb(RAMPS["contour"][0]), 255)
        pixels[y + 1:y + w - 1, x + 1:x + w] = (*rgb(RAMPS["ardoise"][4]), 255)
    save(pixels, f"{PROPS}statue_effondree.png")


def blob(size, center, radius, seed, rough=0.28, drops=0):
    """Tache aux bords irreguliers : distance au bord en part du rayon, positive dedans."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size[1], 0:size[0]]
    depth = np.full((size[1], size[0]), -1.0)
    spots = [(center[0], center[1], radius[0], radius[1])]
    for _ in range(drops):
        angle, far = rng.uniform(0, 2 * np.pi), rng.uniform(1.15, 1.4)
        r = rng.uniform(2.5, 5)
        spots.append((center[0] + np.cos(angle) * radius[0] * far, center[1] + np.sin(angle) * radius[1] * far, r, r * 0.7))
    for cx, cy, rx, ry in spots:
        dx, dy = (x - cx) / rx, (y - cy) / ry
        angle = np.arctan2(dy, dx)
        edge = 1 + sum(rough / k * np.sin(k * angle + rng.uniform(0, 6.28)) for k in (3, 5, 7, 9)) * (rx > 8) * 0.6
        depth = np.maximum(depth, edge - np.hypot(dx, dy))
    return depth


def canvas(width, height):
    return np.zeros((height, width, 4), np.uint8)


def paint(pixels, mask, ramp, tone):
    pixels[mask] = (*rgb(RAMPS[ramp][tone]), 255)


def puddle(name, size, center, radius, seed, ramp, tones, drops=0, shine=True):
    """Flaque ou tache seche : bord sombre, fond uni, un seul reflet en haut a gauche."""
    depth = blob(size, center, radius, seed, drops=drops)
    pixels = canvas(*size)
    paint(pixels, depth > 0, ramp, tones[0])
    paint(pixels, depth > 0.1, ramp, tones[1])
    paint(pixels, depth > 0.45, ramp, tones[2])
    if shine:
        y, x = np.mgrid[0:size[1], 0:size[0]]
        glint = (np.abs(np.hypot((x - center[0]) / radius[0], (y - center[1]) / radius[1]) - 0.62) < 0.045) & (x < center[0] - 3) & (y < center[1] - 2) & (x % 9 > 1)
        paint(pixels, glint & (depth > 0.1), ramp, tones[3])
    save(pixels, f"{PROPS}{name}.png")


def moss():
    rng = np.random.default_rng(4)
    pixels = canvas(128, 128)
    for cx, cy, r in ((60, 66, 30), (84, 56, 16), (40, 84, 13), (82, 84, 14)):
        depth = blob((128, 128), (cx, cy), (r, r * 0.72), int(cx), 0.4)
        paint(pixels, depth > 0, "olive", 0)
        paint(pixels, depth > 0.1, "olive", 2)
    solid = pixels[..., 3] > 0
    for _ in range(170):
        x, y = rng.integers(20, 108), rng.integers(30, 104)
        if solid[y - 1:y + 3, x - 2:x + 3].all():
            tone = 3 if rng.random() < 0.7 else 4
            paint(pixels, np.s_[y, x - 1:x + 2], "olive", tone)
            paint(pixels, np.s_[y - 1, x], "olive", tone)
            paint(pixels, np.s_[y + 1, x - 1:x + 2], "olive", 1)
    save(pixels, f"{PROPS}mousse_luminescente.png")


def web():
    from PIL import ImageDraw
    image = Image.new("RGBA", (128, 128))
    draw = ImageDraw.Draw(image)
    center = np.array([64, 40])
    angles = np.radians([5, 50, 92, 137, 183, 226, 272, 318])
    reach = [38, 34, 37, 35, 39, 36, 37, 33]
    lines = [[tuple(center + np.array([np.cos(a), np.sin(a)]) * r) for a, r in zip(angles, reach)]]
    for part, color, width in ((0, "contour", 4), (1, "os", 2)):
        fill = (*rgb(RAMPS[color][0 if part == 0 else 4]), 255)
        thread = fill if part == 0 else (*rgb(RAMPS["os"][3]), 255)
        for tip in lines[0]:
            draw.line([tuple(center), tip], fill=fill, width=width)
        for ring in (0.3, 0.58, 0.86):
            for i in range(8):
                if ring > 0.8 and i in (2, 5):
                    continue
                a = center + (np.array(lines[0][i]) - center) * ring
                b = center + (np.array(lines[0][(i + 1) % 8]) - center) * ring
                middle = center + ((a + b) / 2 - center) * 0.86
                draw.line([tuple(a), tuple(middle), tuple(b)], fill=thread, width=width - 1 if part else width)
    save(np.array(image), f"{PROPS}toile_araignee.png")


def vapor():
    """Trois volutes de fumee grise sortant d'une dalle noircie."""
    pixels = canvas(128, 128)
    depth = blob((128, 128), (63, 88), (24, 9), 3)
    paint(pixels, depth > 0, "contour", 0)
    paint(pixels, depth > 0.25, "ardoise", 1)
    y, x = np.mgrid[0:128, 0:128]
    for base, top, phase, width in ((50, 52, 0.4, 5), (64, 34, 2.2, 7), (77, 56, 4.0, 5)):
        rise = np.clip((88 - y) / (88 - top), 0, 1)
        line = base + np.sin(rise * 5.5 + phase) * (2 + 5 * rise)
        thick = width * np.sin(np.pi * np.clip(rise * 0.86 + 0.1, 0, 1)) * (0.75 + 0.25 * np.sin(rise * 17 + phase))
        inside = (y >= top) & (y <= 87) & (np.abs(x - line) <= thick)
        lit = inside & (x < line - thick * 0.15)
        paint(pixels, inside, "ardoise", 3)
        paint(pixels, lit, "ardoise", 4)
        paint(pixels, lit & (rise > 0.45) & (x > line - thick * 0.7), "ardoise", 5)
    save(pixels, f"{PROPS}vapeur_residuelle.png")


def draw():
    puddle("flaque_eau_souterraine", (128, 96), (65, 51), (38, 20), 5, "verre", (0, 1, 1, 3))
    puddle("flaque_inflammable", (128, 96), (65, 51), (40, 22), 8, "laiton", (0, 2, 0, 4), drops=3)
    puddle("flaque_sang_seche", (128, 128), (65, 73), (42, 30), 11, "cuir", (0, 1, 1, 2), drops=6, shine=False)
    puddle("flaque_toxique", (128, 128), (64, 66), (38, 25), 21, "olive", (0, 1, 2, 4), drops=3)
    puddle("taches_acide", (128, 128), (65, 65), (40, 34), 34, "calcaire", (0, 1, 0, 2), drops=8, shine=False)
    moss()
    web()
    vapor()


if __name__ == "__main__":
    for prop, prop_rules in RECOLOR.items():
        recolor(prop, prop_rules)
    draw()
    if len(sys.argv) > 1:
        reduce_boards(Path(sys.argv[1]))
