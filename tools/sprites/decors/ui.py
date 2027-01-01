"""Pieces du theme d'interface (cuir, laiton, bois sombre) : python tools/sprites/decors/ui.py. Dessin a demi-taille puis double : un pixel dessine vaut deux pixels d'ecran."""
import numpy as np
from PIL import Image, ImageDraw

from palette import RAMPS, original, rgb, save

FOLDER = "assets/ui/theme/"


def tone(ramp, index):
    return (*rgb(RAMPS[ramp][index]), 255)


DARK = tone("contour", 0)
INK = (24, 18, 20, 255)


def sheet(width, height):
    image = Image.new("RGBA", (width, height))
    return image, ImageDraw.Draw(image)


def write(image, name):
    save(np.array(image.resize((image.width * 2, image.height * 2), Image.NEAREST)), FOLDER + name + ".png")


def notch(draw, width, height, size=1):
    """Coins coupes."""
    for x in range(size):
        for y in range(size - x):
            for px, py in ((x, y), (width - 1 - x, y), (x, height - 1 - y), (width - 1 - x, height - 1 - y)):
                draw.point((px, py), fill=(0, 0, 0, 0))


def panel():
    image, draw = sheet(40, 40)
    draw.rectangle((0, 0, 39, 39), fill=DARK)
    draw.rectangle((1, 1, 38, 38), fill=tone("cuir", 2))
    draw.line((1, 38, 1, 1, 38, 1), fill=tone("cuir", 3))
    draw.line((2, 38, 38, 38, 38, 2), fill=tone("cuir", 1))
    for i in range(11, 29, 3):
        for spot in ((i, 3, i + 1, 3), (i, 36, i + 1, 36), (3, i, 3, i + 1), (36, i, 36, i + 1)):
            draw.line(spot, fill=tone("cuir", 4))
    draw.rectangle((5, 5, 34, 34), fill=DARK)
    draw.rectangle((6, 6, 33, 33), fill=tone("laiton", 1))
    draw.rectangle((7, 7, 32, 32), fill=INK)
    for fx, fy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        corner, pen = sheet(10, 10)
        pen.polygon([(0, 0), (9, 0), (9, 3), (3, 9), (0, 9)], fill=DARK)
        pen.polygon([(1, 1), (8, 1), (8, 3), (3, 8), (1, 8)], fill=tone("laiton", 3 if (fx, fy) != (1, 1) else 2))
        pen.line((1, 8, 1, 1, 8, 1), fill=tone("laiton", 4 if (fx, fy) != (1, 1) else 3))
        pen.rectangle((3, 3, 4, 4), fill=DARK)
        pen.point((3, 3), fill=tone("laiton", 5))
        if fx:
            corner = corner.transpose(Image.FLIP_LEFT_RIGHT)
        if fy:
            corner = corner.transpose(Image.FLIP_TOP_BOTTOM)
        image.alpha_composite(corner, (fx * 30, fy * 30))
    write(image, "panneau")


def framed(name, border, fill, light, size=(16, 14), corner=True):
    width, height = size
    image, draw = sheet(width, height)
    draw.rectangle((0, 0, width - 1, height - 1), fill=DARK)
    draw.rectangle((1, 1, width - 2, height - 2), fill=border)
    draw.rectangle((2, 2, width - 3, height - 3), fill=fill)
    if light:
        draw.line((2, 2, width - 3, 2), fill=light)
    if corner:
        for x, y in ((2, 2), (width - 3, 2), (2, height - 3), (width - 3, height - 3)):
            draw.point((x, y), fill=border)
    notch(draw, width, height)
    write(image, name)


def focus():
    image, draw = sheet(16, 14)
    draw.rectangle((0, 0, 15, 13), outline=tone("os", 5))
    notch(draw, 16, 14)
    write(image, "contour_actif")


def switches():
    for name, is_on in (("levier_non", False), ("levier_oui", True)):
        image, draw = sheet(20, 11)
        draw.rectangle((0, 1, 19, 9), fill=DARK)
        draw.rectangle((1, 2, 18, 8), fill=tone("laiton", 1) if is_on else tone("ardoise", 1))
        draw.rectangle((2, 3, 17, 7), fill=tone("laiton", 2) if is_on else INK)
        x = 10 if is_on else 0
        draw.rectangle((x, 0, x + 9, 10), fill=DARK)
        draw.rectangle((x + 1, 1, x + 8, 9), fill=tone("laiton", 3) if is_on else tone("ardoise", 3))
        draw.line((x + 1, 9, x + 1, 1, x + 8, 1), fill=tone("laiton", 5) if is_on else tone("ardoise", 4))
        notch(draw, 20, 11)
        write(image, name)


def slider():
    image, draw = sheet(8, 10)
    draw.rectangle((0, 0, 7, 9), fill=DARK)
    draw.rectangle((1, 1, 6, 8), fill=tone("laiton", 3))
    draw.line((1, 8, 1, 1, 6, 1), fill=tone("laiton", 5))
    draw.line((3, 3, 3, 6), fill=tone("laiton", 1))
    draw.line((5, 3, 5, 6), fill=tone("laiton", 1))
    write(image, "curseur")
    draw.rectangle((0, 0, 7, 9), outline=tone("os", 5))
    draw.rectangle((1, 1, 6, 8), fill=tone("laiton", 5))
    draw.line((3, 3, 3, 6), fill=DARK)
    draw.line((5, 3, 5, 6), fill=DARK)
    write(image, "curseur_actif")
    image, draw = sheet(7, 5)
    draw.polygon([(0, 0), (6, 0), (3, 3)], fill=tone("laiton", 4))
    write(image, "fleche")


def boss_bar():
    image, draw = sheet(28, 16)
    draw.rectangle((2, 2, 25, 13), fill=DARK)
    draw.rectangle((3, 3, 24, 12), fill=tone("laiton", 2))
    draw.line((3, 3, 24, 3), fill=tone("laiton", 4))
    draw.rectangle((4, 5, 23, 11), fill=INK)
    for x in (0, 20):
        draw.rectangle((x, 0, x + 7, 15), fill=DARK)
        draw.rectangle((x + 1, 1, x + 6, 14), fill=tone("laiton", 3))
        draw.line((x + 1, 14, x + 1, 1, x + 6, 1), fill=tone("laiton", 5))
        draw.rectangle((x + 3, 6, x + 4, 8), fill=DARK)
    write(image, "barre_boss")
    # Meme taille que le cadre, bords transparents : le remplissage reste dans la rainure.
    image, draw = sheet(28, 16)
    draw.rectangle((8, 5, 19, 11), fill=(116, 22, 34, 255))
    draw.line((8, 6, 19, 6), fill=(158, 52, 58, 255))
    draw.rectangle((8, 10, 19, 11), fill=(74, 14, 30, 255))
    write(image, "barre_boss_pleine")


def wall():
    """Mur de pierre du donjon, assombri, en fond de menu ; se repete sans raccord."""
    pixels = original("assets/tiles/dungeon_stone_sheet.png")[192:256, 0:64].copy()
    pixels[..., :3] = (pixels[..., :3] * 0.55).astype(np.uint8)
    write(Image.fromarray(pixels), "mur_menu")


if __name__ == "__main__":
    panel()
    framed("bouton", tone("laiton", 2), tone("cuir", 1), tone("cuir", 2))
    framed("bouton_survol", tone("laiton", 4), tone("cuir", 2), tone("cuir", 3))
    framed("bouton_enfonce", tone("laiton", 5), tone("laiton", 1), None)
    framed("bouton_inactif", tone("ardoise", 2), tone("ardoise", 0), None)
    framed("case", tone("laiton", 1), INK, DARK)
    framed("case_survol", tone("laiton", 4), tone("cuir", 1), None)
    framed("etiquette", tone("laiton", 2), tone("cuir", 0), None)
    focus()
    switches()
    slider()
    boss_bar()
    wall()
