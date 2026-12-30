"""Du rendu brut a la grille de pixels de La Cornue : corps opaque, puis calque de liquide pilote par un niveau."""
import sys
from pathlib import Path

import numpy as np

sys.path.append(str(Path(__file__).resolve().parents[1] / "athanor"))
import pixels as kit  # noqa: E402
from pixels import OUTLINE, blocks, hexa, shift  # noqa: E402

kit.CELL = CELL = 288
GLASS, BRASS, COPPER, LIQUID, CRACK, SHINE = 1, 2, 3, 4, 5, 6
BULB, SHARD = 1, 20
RAMPS = {
    GLASS: hexa("18222b 2b3c47 47606b 6d8a92 9db7ba cfe0dc"),
    BRASS: hexa("22150f 432d1c 6c4d29 94703a ba9450 dcc07f"),
    COPPER: hexa("1f1518 3f241f 663a2a 8e5638 b57a4c d9a670"),
    LIQUID: hexa("0b1a15 12301f 1f4d2a 357636 62a53d a9d65a"),
    CRACK: hexa("18222b 47606b 9db7ba cfe0dc f1f7ee f1f7ee"),
    SHINE: hexa("6d8a92 6d8a92 9db7ba 9db7ba cfe0dc f1f7ee"),
}
CUTS = np.array([.13, .28, .44, .60, .77])
# Calque : rouge = seuil de la paroi arriere, vert = seuil de la paroi avant, bleu = ton (indice x 40).
SURFACE, LINE = RAMPS[LIQUID][3], RAMPS[LIQUID][5]
TONE_STEP, LINE_WIDTH = 40, 0.022
LEVEL_MIN, LEVEL_MAX = 0.06, 0.72
AROUND = ((1, 0), (-1, 0), (0, 1), (0, -1))


def islands(mask):
    """Composantes connexes (8 voisins) d'un masque : liste de tableaux de pixels."""
    left, found = {tuple(v) for v in np.argwhere(mask)}, []
    while left:
        stack, group = [left.pop()], []
        while stack:
            y, x = stack.pop()
            group.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if (y + dy, x + dx) in left:
                        left.remove((y + dy, x + dx))
                        stack.append((y + dy, x + dx))
        found.append(group)
    return found


def pixelate(raw):
    key, tone, depth = (blocks(raw[n]) for n in ("key", "tone", "depth"))
    best, votes = np.zeros((CELL, CELL), int), np.zeros((CELL, CELL))
    for k in np.unique(key):
        if k:
            count = (key == k).sum(-1) * (1.5 if k // 64 == CRACK else 1.0)
            best, votes = np.where(count > votes, k, best), np.maximum(count, votes)
    solid = (key > 0).sum(-1) >= 8
    for group in islands(solid):
        if len(group) < 10:
            solid[tuple(np.array(group).T)] = False
    best[~solid] = 0
    same = (key == best[..., None]) & solid[..., None]
    mean = lambda a: (a * same).sum(-1) / np.maximum(same.sum(-1), 1)
    level = np.digitize(mean(tone) / 255, CUTS)
    depth = np.where(solid, mean(depth.astype(np.float32)), 99)
    mat, part = best // 64, best % 64
    flat = np.isin(mat, (CRACK, SHINE))
    near = [shift(np.where(solid, level, -1), dy, dx, -1) for dy, dx in AROUND]
    lonely = solid & ~flat & np.all([v != level for v in near], 0)
    level = np.where(lonely, np.clip(np.median(near, 0), 0, 5).astype(int), level)
    # Separations : le pixel situe derriere une autre piece s'assombrit.
    gap, change = np.zeros((CELL, CELL)), np.zeros((CELL, CELL), bool)
    for dy, dx in AROUND:
        other = shift(depth, dy, dx, 99)
        behind = np.where(other < 50, depth - other, 0)
        gap = np.maximum(gap, behind)
        change |= (behind > .02) & (shift(part, dy, dx, 0) != part)
    level = np.where(solid & (part >= SHARD), level, np.where(solid & (gap > .16), 0, np.where(solid & change, np.maximum(level - 2, 0), level)))
    image = np.zeros((CELL, CELL, 4), np.uint8)
    for m, ramp in RAMPS.items():
        here = solid & (mat == m)
        image[here, :3] = np.array(ramp)[level[here]]
    image[solid, 3] = 255
    # Contour, puis trous minuscules bouches par le contour.
    outside = np.any([shift(solid, dy, dx, False) for dy, dx in AROUND], 0) & ~solid
    image[outside] = (*OUTLINE, 255)
    for group in islands_4(image[..., 3] == 0):
        if len(group) < 4:
            image[tuple(np.array(group).T)] = (*OUTLINE, 255)
    return image, liquid(raw, best, solid, gap)


def islands_4(mask):
    left, found = {tuple(v) for v in np.argwhere(mask)}, []
    while left:
        stack, group = [left.pop()], []
        while stack:
            y, x = stack.pop()
            group.append((y, x))
            for dy, dx in AROUND:
                if (y + dy, x + dx) in left:
                    left.remove((y + dy, x + dx))
                    stack.append((y + dy, x + dx))
        found.append(group)
    return found


def liquid(raw, best, solid, gap):
    mask = np.zeros((CELL, CELL, 4), np.uint8)
    if raw["front"].shape[0] == 1:
        return mask
    front, back, facing, wet = (blocks(raw[n]).astype(float).mean(-1) for n in ("front", "back", "facing", "wet"))
    inside = solid & (best == GLASS * 64 + BULB) & (facing > 90) & (gap <= .16)
    tone = np.digitize(wet / 255, [.34, .52, .70])
    for x, y in raw["bubbles"]:
        for dx, dy in ((0, 0), (1, 0), (0, 1)):
            yy, xx = int(y) + dy, int(x) + dx
            if 0 <= yy < CELL and 0 <= xx < CELL and facing[yy, xx] > 130:
                tone[yy, xx] = 4
    mask[inside] = np.stack([np.rint(back), np.rint(front), tone * TONE_STEP, np.full_like(back, 255)], -1).astype(np.uint8)[inside]
    return mask


def pour(mask, amount):
    """Meme calcul que cornue_liquide.gdshader : couleur du liquide pour un niveau de 0 a 1."""
    level = LEVEL_MIN + (LEVEL_MAX - LEVEL_MIN) * amount if amount > 0 else -1
    back, front, tone = mask[..., 0] / 255, mask[..., 1] / 255, mask[..., 2] // TONE_STEP
    image = np.zeros_like(mask)
    here = mask[..., 3] > 0
    image[here & (level >= back)] = (*SURFACE, 255)
    body = here & (level >= front)
    image[body, :3] = np.array(RAMPS[LIQUID])[tone[body]]
    image[body & (level - front < LINE_WIDTH)] = (*LINE, 255)
    return image


def load(path: Path):
    with np.load(path) as raw:
        return *pixelate(raw), raw["lip"], raw["feet"]
