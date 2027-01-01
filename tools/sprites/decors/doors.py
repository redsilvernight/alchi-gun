"""Portes de salle et de boss, tracees : python tools/sprites/decors/doors.py. Fermee : deux battants entre deux piliers. Ouverte : battants replies contre le mur, seuil au sol. Verticales : quart de tour, sauf le crane, toujours droit."""
import numpy as np
from PIL import Image, ImageDraw

from palette import RAMPS, rgb, save

WIDTH, HEIGHT = 320, 64
POST = 26
EDGE = 10


def tone(ramp, index):
    return (*rgb(RAMPS[ramp][index]), 255)


DARK = tone("contour", 0)


def box(draw, x0, y0, x1, y1, ramp, base):
    """Plaque avec contour, arete claire en haut a gauche et ombre en bas a droite."""
    draw.rectangle((x0, y0, x1, y1), fill=DARK)
    draw.rectangle((x0 + 1, y0 + 1, x1 - 1, y1 - 1), fill=tone(ramp, base))
    draw.line((x0 + 1, y1 - 1, x0 + 1, y0 + 1, x1 - 1, y0 + 1), fill=tone(ramp, base + 1))
    draw.line((x0 + 2, y1 - 1, x1 - 1, y1 - 1, x1 - 1, y0 + 2), fill=tone(ramp, base - 1))


def rivet(draw, x, y, ramp="laiton"):
    draw.rectangle((x - 2, y - 2, x + 1, y + 1), fill=DARK)
    draw.rectangle((x - 1, y - 1, x, y), fill=tone(ramp, 3))
    draw.point((x - 1, y - 1), fill=tone(ramp, 5))


def room_leaf(draw):
    """Battant gauche, de POST a la moitie : planches, ferrures, serrure de laiton au bord."""
    rng = np.random.default_rng(12)
    x0, x1 = POST - 4, WIDTH // 2 - 1
    for row, (y0, y1) in enumerate(((10, 21), (21, 32), (32, 43), (43, 54))):
        box(draw, x0, y0, x1, y1, "cuir", 3 if row % 2 == 0 else 2)
        for _ in range(9):
            x, y = rng.integers(x0 + 4, x1 - 16), rng.integers(y0 + 3, y1 - 2)
            draw.line((x, y, x + rng.integers(5, 14), y), fill=tone("cuir", 2 if row % 2 == 0 else 1))
    for x in (46, 96):
        box(draw, x, 7, x + 9, 57, "ardoise", 2)
        for y in (15, 32, 49):
            rivet(draw, x + 5, y, "ardoise")
    box(draw, x1 - 9, 7, x1, 57, "ardoise", 2)
    box(draw, x1 - 15, 24, x1, 40, "laiton", 3)
    draw.rectangle((x1 - 6, 29, x1 - 4, 35), fill=DARK)


def boss_leaf(draw):
    """Battant gauche du boss : plaques de fer cadrees de laiton et chaine tendue vers le sceau."""
    x0, x1 = POST - 4, WIDTH // 2 - 1
    box(draw, x0, 2, x1, 61, "laiton", 2)
    box(draw, x0, 7, x1, 56, "ardoise", 1)
    for x in range(x0 + 6, x1 - 24, 34):
        box(draw, x, 10, x + 30, 53, "ardoise", 2)
        for dx in (5, 26):
            rivet(draw, x + dx, 15)
            rivet(draw, x + dx, 49)
    for x in range(x0, x1 - 20, 12):
        draw.rounded_rectangle((x, 28, x + 9, 36), 3, fill=DARK)
        draw.rounded_rectangle((x + 1, 29, x + 8, 35), 2, fill=tone("laiton", 3))
        draw.rectangle((x + 3, 31, x + 6, 33), fill=DARK)
        draw.line((x + 2, 29, x + 7, 29), fill=tone("laiton", 5))
        draw.rectangle((x + 8, 31, x + 12, 33), fill=tone("laiton", 2))


def seal(draw):
    """Roue dentee de laiton autour d'un fond noir, centree."""
    cx, cy = WIDTH / 2 - 0.5, HEIGHT / 2 - 0.5
    for step in range(12):
        a = np.pi * step / 6 + np.pi / 12
        x, y = cx + np.cos(a) * 27, cy + np.sin(a) * 27
        draw.ellipse((x - 4, y - 4, x + 4, y + 4), fill=DARK)
        draw.ellipse((x - 3, y - 3, x + 3, y + 3), fill=tone("laiton", 3))
    for radius, color in ((28, DARK), (27, tone("laiton", 3)), (19, DARK), (18, tone("ardoise", 0))):
        draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=color)
    draw.arc((cx - 26, cy - 26, cx + 26, cy + 26), 170, 290, fill=tone("laiton", 5), width=2)
    draw.arc((cx - 26, cy - 26, cx + 26, cy + 26), 0, 100, fill=tone("laiton", 2), width=2)


def post(draw, is_boss):
    """Pilier gauche."""
    ramp = "ardoise" if is_boss else "calcaire"
    top = 0 if is_boss else 3
    box(draw, 0, top, POST, HEIGHT - 1 - top, ramp, 2)
    box(draw, 4, top + 4, POST - 4, HEIGHT - 5 - top, ramp, 3)
    if is_boss:
        box(draw, 0, 20, POST, 43, "laiton", 3)
        draw.polygon([(13, 23), (20, 38), (5, 38)], fill=DARK)
        draw.polygon([(13, 27), (17, 36), (8, 36)], fill=tone("laiton", 5))
    else:
        for y in (21, 41):
            draw.line((5, y, POST - 5, y), fill=tone(ramp, 1))
        box(draw, 7, 25, POST - 7, 38, "laiton", 2)


# Moitie gauche du crane, completee en miroir. K contour, S ombre, B base, W clair.
SKULL = """
......KKKKKK
....KKBBBWWW
...KBBBWWWWW
..KBBBWWWWWW
..KBBBBWWWWB
.KSBBBBBBBBB
.KSBBBBBBBBB
.KSBBBBBBBBB
.KSBKKKKBBBB
.KSKKKKKKBBB
.KSKKKKKKBBB
.KSKKKKKKBBK
..KSKKKKBBKK
..KSSBBBBBKK
...KKSSBBBBB
.....KSSBBBB
.....KKBKBKB
.....KSBKBKB
.....KSSKSKS
......KKKKKK
""".split()


def skull():
    tones = {".": (0, 0, 0, 0), "K": DARK, "S": tone("os", 2), "B": tone("os", 3), "W": tone("os", 5)}
    rows = [row + row[::-1] for row in SKULL]
    return Image.fromarray(np.array([[tones[key] for key in row] for row in rows], np.uint8))


def open_door(is_boss):
    """Passage libre : seuil au ras du sol sur toute la largeur, battants replies contre le mur vus par la tranche."""
    image = Image.new("RGBA", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(image)
    stone = "ardoise" if is_boss else "calcaire"
    draw.rectangle((0, 27, WIDTH - 1, 36), fill=DARK)
    draw.rectangle((0, 28, WIDTH - 1, 35), fill=tone(stone, 1))
    draw.line((0, 28, WIDTH - 1, 28), fill=tone(stone, 2))
    for x in range(31, WIDTH, 32):
        draw.line((x, 28, x, 35), fill=DARK)
    if is_boss:
        draw.line((0, 32, WIDTH - 1, 32), fill=tone("laiton", 1))
    half = Image.new("RGBA", (EDGE, HEIGHT))
    pen = ImageDraw.Draw(half)
    if is_boss:
        box(pen, 0, 0, EDGE - 1, 63, "laiton", 2)
        box(pen, 2, 5, EDGE - 3, 58, "ardoise", 2)
        box(pen, 0, 24, EDGE - 1, 39, "laiton", 3)
    else:
        box(pen, 0, 4, EDGE - 1, 59, "cuir", 3)
        for y in (10, 45):
            box(pen, 0, y, EDGE - 1, y + 8, "ardoise", 2)
    image.alpha_composite(half)
    image.alpha_composite(half.transpose(Image.FLIP_LEFT_RIGHT), (WIDTH - EDGE, 0))
    return image


def closed_door(is_boss):
    leaf = Image.new("RGBA", (WIDTH, HEIGHT))
    (boss_leaf if is_boss else room_leaf)(ImageDraw.Draw(leaf))
    if is_boss:
        medal = Image.new("RGBA", (WIDTH, HEIGHT))
        seal(ImageDraw.Draw(medal))
        half = medal.crop((0, 0, WIDTH // 2, HEIGHT))
        leaf.alpha_composite(half)
    posts = Image.new("RGBA", (WIDTH, HEIGHT))
    post(ImageDraw.Draw(posts), is_boss)
    leaf.alpha_composite(posts)
    result = leaf.copy()
    right = leaf.crop((0, 0, WIDTH // 2, HEIGHT)).transpose(Image.FLIP_LEFT_RIGHT)
    result.paste(right, (WIDTH // 2, 0))
    if is_boss:
        full = Image.new("RGBA", (WIDTH, HEIGHT))
        seal(ImageDraw.Draw(full))
        result.alpha_composite(full)
    return result


def door(is_boss, is_open, is_vertical):
    result = open_door(is_boss) if is_open else closed_door(is_boss)
    if is_vertical:
        result = result.transpose(Image.ROTATE_90)
    if is_boss and not is_open:
        head = skull()
        result.alpha_composite(head, (result.width // 2 - 12, result.height // 2 - 10))
    return np.array(result)


if __name__ == "__main__":
    for prefix, boss in (("door", False), ("boss_door", True)):
        for state in ("closed", "open"):
            for suffix in ("", "_vertical"):
                save(door(boss, state == "open", suffix != ""), f"assets/tiles/{prefix}/{prefix}_{state}{suffix}.png")
