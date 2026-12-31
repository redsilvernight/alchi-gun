#!/usr/bin/env python
"""Fabrique assets/player/hero_actions.png avec les seuls pixels du heros (assets/player/attack).

Usage : python tools/sprites/gen_hero_actions.py
Colonnes : repos 0-3, mise en joue, visee, recul, mort 0-8. Lignes : DIRECTIONS.
Le script affiche le bout du canon (visee), en pixels depuis le centre de l'image.
"""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "assets/player"
DIRECTIONS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
MIRRORED = {"west": "east", "south-west": "south-east", "north-west": "north-east"}
WIDTH, HEIGHT = 128, 92
LEFT = (WIDTH - HEIGHT) // 2
BELT, NECK, HEM = 51, 35, 61
KNEEL = 8
DARK = np.array([0.72, 0.72, 0.84, 1.0])


def source(direction, index):
    cell = np.zeros((HEIGHT, WIDTH, 4), np.uint8)
    cell[:, LEFT:LEFT + HEIGHT] = np.array(Image.open(ROOT / f"attack/{direction}/{index}.png").convert("RGBA"))
    cell[cell[..., 3] < 128] = 0
    cell[cell[..., 3] > 0, 3] = 255
    return cell


def shifted(image, dx, dy):
    result = np.zeros_like(image)
    h, w = image.shape[:2]
    result[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = image[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return result


def over(below, above):
    return np.where(above[..., 3:] > 0, above, below)


def scale2x(image):
    pad = np.pad(image, ((1, 1), (1, 1), (0, 0)), mode="edge")
    up, down, left, right = pad[:-2, 1:-1], pad[2:, 1:-1], pad[1:-1, :-2], pad[1:-1, 2:]
    same = lambda a, b: (a == b).all(-1, keepdims=True)
    free = ~same(up, down) & ~same(left, right)
    result = np.zeros((image.shape[0] * 2, image.shape[1] * 2, 4), np.uint8)
    result[0::2, 0::2] = np.where(free & same(left, up), left, image)
    result[0::2, 1::2] = np.where(free & same(up, right), right, image)
    result[1::2, 0::2] = np.where(free & same(left, down), left, image)
    result[1::2, 1::2] = np.where(free & same(down, right), right, image)
    return result


def rotated(image, pivot, target, degrees, length=1.0):
    """Tourne (sens horaire) autour de pivot, pose le pivot sur target, sans creer de couleur."""
    big = scale2x(scale2x(scale2x(image)))
    angle = np.radians(degrees)
    ys, xs = np.mgrid[0:HEIGHT, 0:WIDTH]
    dx, dy = xs - target[0], ys - target[1]
    u = (dx * np.cos(angle) + dy * np.sin(angle)) / length + pivot[0]
    v = -dx * np.sin(angle) + dy * np.cos(angle) + pivot[1]
    column, row = np.floor((u + 0.5) * 8).astype(int), np.floor((v + 0.5) * 8).astype(int)
    inside = (column >= 0) & (row >= 0) & (column < big.shape[1]) & (row < big.shape[0])
    result = np.zeros((HEIGHT, WIDTH, 4), np.uint8)
    result[inside] = big[row[inside], column[inside]]
    return result


def raised(image, line):
    result = image.copy()
    result[:line - 1] = image[1:line]
    return result


def gun_image():
    gun = source("east", 4)[30:42, LEFT + 54:LEFT + 76].copy()
    gun[6:, :8] = 0
    gun[5, :2] = 0
    return gun


GUN = gun_image()
GUN_GRIP = (6, 4)
GUN_TIP = (21, 3.5)
# Prise dans l'image de 92 px, angle, longueur (raccourci de perspective), arme derriere le corps.
HOLDS = {
    "south-east": ((57, 45), 45, 0.95, False),
    "north-east": ((62, 34), -45, 0.95, True),
    "north": ((59, 31), -90, 0.8, True),
}


def body_of(direction):
    if direction == "north-east":
        return source("north-west", 5)[:, ::-1]
    return source(direction, 3)


def with_gun(direction, back):
    grip, angle, length, is_behind = HOLDS[direction]
    way = np.array([np.cos(np.radians(angle)), np.sin(np.radians(angle))])
    at = np.array([grip[0] + LEFT, grip[1]]) - way * back
    gun = GUN.copy()
    if is_behind:
        gun[6:] = 0
    gun = rotated(gun, GUN_GRIP, at, angle, length)
    tip = at + way * (GUN_TIP[0] - GUN_GRIP[0]) * length
    body = body_of(direction)
    return (over(gun, body) if is_behind else over(body, gun)), tip


def shots(direction):
    if direction == "east":
        aim = source("east", 4)
        arm = np.zeros_like(aim)
        arm[29:43, LEFT + 54:] = aim[29:43, LEFT + 54:]
        rest = aim.copy()
        rest[29:43, LEFT + 54:] = 0
        return [source("east", 2), aim, over(rest, shifted(arm, -3, -1))], np.array([LEFT + 76, 33])
    if direction == "south":
        aim = source("south", 3)
        return [source("south", 2), aim, raised(raised(aim, BELT), BELT)], np.array([LEFT + 50, 38])
    aim, tip = with_gun(direction, 0)
    return [shifted(with_gun(direction, 3)[0], 0, 1), aim, with_gun(direction, 4)[0]], tip


def rest(direction):
    base = source(direction, 0)
    return [base, raised(base, BELT), raised(base, BELT), raised(base, NECK)]


def kneeling(base, drop, slump):
    result = np.zeros_like(base)
    result[HEM:] = base[HEM:]
    upper = base.copy()
    upper[HEM + 2:] = 0
    head = upper.copy()
    head[NECK:] = 0
    torso = upper.copy()
    torso[:NECK - slump[1]] = 0
    return over(over(result, shifted(torso, 0, drop)), shifted(head, slump[0], drop + slump[1]))


def death(direction):
    base = source(direction, 0)
    rows, columns = np.nonzero(base[..., 3])
    ground = rows.max()
    middle = (columns.min() + columns.max()) // 2
    side = -1 if direction in ("south",) else 1
    kneel = kneeling(base, KNEEL, (side, 1))
    slump = kneeling(base, KNEEL + 1, (side * 2, 3))

    def fallen(body, degrees, lift, tone):
        turned = rotated(body, (middle, ground), (middle - side * degrees * 0.3, ground), side * degrees)
        bottom = np.nonzero(turned[..., 3])[0].max()
        turned = shifted(turned, 0, ground - bottom - lift)
        return (turned * tone).astype(np.uint8)

    def drop_gun(image, x, y, degrees, tone=1.0):
        gun, grip = (GUN, (11, 5)) if side > 0 else (GUN[:, ::-1], (10, 5))
        return over(image, (rotated(gun, grip, (middle + side * x, y), side * degrees) * tone).astype(np.uint8))

    light = np.ones(4)
    half = (light + DARK) / 2
    return [
        drop_gun(shifted(base, -side * 2, 0), 20, 40, -40),
        drop_gun(kneeling(base, 4, (0, 0)), 28, 44, -150),
        drop_gun(kneel, 33, ground - 6, -335),
        drop_gun(slump, 34, ground - 2, 0),
        drop_gun(fallen(slump, 28, 0, light), 34, ground - 2, 0),
        drop_gun(fallen(kneeling(base, 4, (0, 0)), 62, 0, light), 34, ground + 1, 0),
        drop_gun(fallen(base, 90, 0, half), 34, ground + 5, 0),
        drop_gun(fallen(base, 90, 3, half), 34, ground + 4, 0),
        drop_gun(fallen(base, 90, 0, DARK), 34, ground + 5, 0, DARK),
    ]


def main():
    sheet = np.zeros((HEIGHT * len(DIRECTIONS), WIDTH * 16, 4), np.uint8)
    for row, direction in enumerate(DIRECTIONS):
        drawn = MIRRORED.get(direction, direction)
        frames, tip = shots(drawn)
        offset = tip - np.array([WIDTH / 2, HEIGHT / 2])
        if drawn != direction:
            frames = [frame[:, ::-1] for frame in frames]
            offset[0] = -offset[0]
        falls = death(drawn)
        if drawn != direction:
            falls = [frame[:, ::-1] for frame in falls]
        print(f'"{direction}": Vector2({offset[0]:.0f}, {offset[1]:.0f}),')
        for column, frame in enumerate(rest(direction) + frames + falls):
            sheet[row * HEIGHT:(row + 1) * HEIGHT, column * WIDTH:(column + 1) * WIDTH] = frame
    Image.fromarray(sheet).save(ROOT / "hero_actions.png")


if __name__ == "__main__":
    main()
