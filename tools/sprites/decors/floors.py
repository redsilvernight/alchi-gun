"""Sols et murs : python tools/sprites/decors/floors.py. Meme dessin, palette commune ; la recoloration est une fonction du pixel, les raccords sont donc gardes."""
import numpy as np

from palette import hsv, original, polygon_mask, ramp_map, save

TILE = 64
# Dessus des murs, en pixels de planche (quatre zones par planche).
CAP_BRICK = [
    [(0, 0), (85, 0), (85, 66), (64, 85), (43, 65), (42, 55), (12, 23), (0, 23)],
    [(168, 0), (192, 23), (256, 23), (256, 0)],
    [(0, 105), (24, 132), (24, 142), (51, 170), (128, 170), (151, 192), (143, 202), (113, 215), (88, 237), (86, 256), (0, 256)],
    [(256, 105), (233, 127), (233, 207), (207, 235), (192, 235), (169, 256), (256, 256)],
]
# Coins interieurs ou l'original posait un aplat : le dallage courant y est recopie.
PATCHES = {
    "brick": [[(31, 128), (64, 128), (64, 161), (54, 161), (31, 139)], [(192, 192), (225, 192), (225, 201), (203, 223), (192, 223)]],
    "cave": [[(38, 126), (64, 126), (64, 168)], [(192, 192), (234, 192), (192, 232)]],
}


def repair(pixels, polygons, only=None):
    floor = pixels[TILE:2 * TILE, 2 * TILE:3 * TILE]
    tiled = np.tile(floor, (4, 4, 1))
    mask = polygon_mask((256, 256), polygons)
    if only is not None:
        mask &= only
    pixels[mask] = tiled[mask]


def alchemy():
    pixels = original("assets/tiles/dungeon_alchemy_sheet.png")
    repair(pixels, PATCHES["brick"])
    source = pixels.copy()
    hue, sat, _ = hsv(source)
    cap = polygon_mask((256, 256), CAP_BRICK)
    moss = (sat > 0.62) & (hue < 100)
    ramp_map(pixels, ~cap, "lichen", 45, 165, 0, 5)
    ramp_map(pixels, cap, "lichen", 60, 175, 0, 3)
    pixels[..., :3] = np.where((moss & ~cap)[..., None], (pixels[..., :3] * [0.95, 0.9, 0.72]).astype(np.uint8), pixels[..., :3])
    save(pixels, "assets/tiles/dungeon_alchemy_sheet.png")


def crypt():
    pixels = original("assets/tiles/dungeon_crypt_sheet.png")
    repair(pixels, PATCHES["brick"])
    cap = polygon_mask((256, 256), CAP_BRICK)
    ramp_map(pixels, ~cap, "crypte", 27, 155, 0, 5)
    ramp_map(pixels, cap, "crypte", 50, 170, 0, 3)
    save(pixels, "assets/tiles/dungeon_crypt_sheet.png")


def cave():
    pixels = original("assets/tiles/dungeon_cave_sheet.png")
    hue, sat, _ = hsv(pixels)
    repair(pixels, PATCHES["cave"], (hue > 300) | (hue < 40))
    hue, sat, _ = hsv(pixels)
    ground = ((hue > 300) | (hue < 40)) & (sat > 0.17)
    # Le fond bleu nuit des fissures du sol a la teinte des murs : il suit le sol quand il touche de la terre.
    near = ground.copy()
    for shift in range(1, 4):
        for axis in (0, 1):
            near |= np.roll(ground, shift, axis) | np.roll(ground, -shift, axis)
    cracks = near & ~ground & (np.array(pixels[..., 2], int) < 72)
    ground |= cracks
    ramp_map(pixels, ground, "terre", 42, 78, 1, 5)
    ramp_map(pixels, ~ground, "ardoise", 35, 165, 0, 5)
    save(pixels, "assets/tiles/dungeon_cave_sheet.png")


def hub():
    pixels = original("assets/tiles/hub_shop_sheet.png")
    ramp_map(pixels, np.ones(pixels.shape[:2], bool), "noyer", 58, 176)
    save(pixels, "assets/tiles/hub_shop_sheet.png")


if __name__ == "__main__":
    alchemy()
    crypt()
    cave()
    hub()
