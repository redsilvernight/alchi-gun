"""Du rendu brut a la vraie grille de pixels : rampe par matiere, contour, separations de pieces, lumieres d'arete."""
from pathlib import Path

import numpy as np

CELL, OVER = 192, 4
hexa = lambda text: [tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)) for c in text.split()]
OUTLINE = hexa("0f0b10")[0]
RAMPS = {
    1: hexa("22151a 3b2325 57312d 744538 8e5d47 aa7d5d"),  # brique
    2: hexa("131318 22242b 34373f 4b4e55 686b6b 8f9086"),  # fonte
    3: hexa("1f1518 3d2625 573a2e 755139 94704a b59160"),  # cuivre
    4: hexa("2a1114 6b1a14 b5341a ea6a1e ffab38 ffe07c fff7d2"),  # feu
    8: hexa("152020 25383a 39544f 527165 738e7c 9cb096"),  # vert-de-gris
}
RAMPS[5] = RAMPS[7] = RAMPS[4]
WARM = {1: hexa("4a1c1a 7a2f20 a84a28 cf6d33 e8954a f4bd74"), 2: hexa("321a1c 5c2a22 8a4229 b8602f d98a48 efb878"), 3: hexa("4a1f1b 7c3a24 ab5a2c d08038 eeac56 ffd68c")}
WARM[8] = WARM[3]
CUTS = np.array([.13, .27, .43, .60, .78])
FIRE_CUTS = np.array([.12, .28, .45, .62, .80, .96])
HOT = (4, 5, 7)


def shift(a, dy, dx, fill):
    b = np.full_like(a, fill)
    h, w = a.shape
    b[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return b


def blocks(a):
    return a.reshape(CELL, OVER, CELL, OVER).transpose(0, 2, 1, 3).reshape(CELL, CELL, -1)


def pixelate(raw):
    key, tone, warm, depth = (blocks(raw[n]) for n in ("key", "tone", "warm", "depth"))
    # Cle majoritaire de chaque bloc ; un detail chaud l'emporte des 5 echantillons sur 16.
    best, votes = np.zeros((CELL, CELL), int), np.zeros((CELL, CELL))
    for k in np.unique(key):
        if k:
            count = (key == k).sum(-1) * (1.6 if k // 64 == 5 else 1.0)
            best, votes = np.where(count > votes, k, best), np.maximum(count, votes)
    solid = (key > 0).sum(-1) >= 8
    best[~solid] = 0
    same = (key == best[..., None]) & solid[..., None]
    mean = lambda a: (a * same).sum(-1) / np.maximum(same.sum(-1), 1)
    tone, warm, depth = mean(tone) / 255, mean(warm) / 255, np.where(solid, mean(depth.astype(np.float32)), 99)
    mat = best // 64
    hot = np.isin(mat, HOT)
    level = np.where(hot, np.digitize(tone, FIRE_CUTS), np.digitize(tone, CUTS))
    # Pixels isoles : ramenes au ton voisin.
    near = [shift(np.where(solid, level, -1), dy, dx, -1) for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    lonely = solid & ~hot & np.all([n != level for n in near], 0)
    level = np.where(lonely, np.clip(np.median(near, 0), 0, 5).astype(int), level)
    # Separations : le pixel situe derriere une piece plus proche s'assombrit.
    gap = np.zeros((CELL, CELL))
    change = np.zeros((CELL, CELL), bool)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        other = shift(depth, dy, dx, 99)
        behind = depth - other
        gap = np.maximum(gap, np.where(other < 50, behind, 0))
        change |= (behind > .02) & (shift(best, dy, dx, 0) != best) & (other < 50)
    level = np.where(~hot & solid & (gap > .16), 0, np.where(~hot & solid & change, np.maximum(level - 2, 0), level))
    # Arete eclairee en haut a gauche.
    rim = np.zeros((CELL, CELL), bool)
    for dy, dx in ((1, 0), (0, 1)):
        other = shift(depth, dy, dx, 99)
        rim |= (other - depth > .20)
    level = np.where(solid & ~hot & rim & (level > 1), np.minimum(level + 1, 5), level)
    crack = mat == 5
    beside = np.zeros((CELL, CELL), bool)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        beside |= shift(crack, dy, dx, False)
    image = np.zeros((CELL, CELL, 4), np.uint8)
    heated = (warm > .20) & (level > 0)
    for m in RAMPS:
        here = solid & (mat == m)
        image[here, :3] = np.array(RAMPS[m])[level[here]]
        if m in WARM:
            image[here & heated, :3] = np.array(WARM[m])[level[here & heated]]
    edge = solid & (mat == 1) & beside
    image[edge, :3] = RAMPS[1][0]
    image[solid, 3] = 255
    # Contour exterieur d'un pixel, brun rouge autour du feu libre.
    outside = np.zeros((CELL, CELL), bool)
    burning = np.zeros((CELL, CELL), bool)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        outside |= shift(solid, dy, dx, False)
        burning |= shift(hot, dy, dx, False)
    outside &= ~solid
    image[outside] = (*OUTLINE, 255)
    image[outside & burning] = (*RAMPS[4][1], 255)
    return image


def load(path: Path):
    with np.load(path) as raw:
        return pixelate(raw), raw["mouth"]
