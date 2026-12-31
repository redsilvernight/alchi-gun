"""Retire les effets dessines dans les images d'attaque : ecrit attack_v3/, change la reference du SpriteFrames, compose une planche avant/apres.

python tools/sprites/walk/nettoie_attaques.py [--planche p.png] [--essai] [dossier ...]
Le corps cache vient d'une autre image du meme corps, recalee sur le contour de la zone. Aucune couleur n'est inventee.
"""
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

from walk import ROOT

ENEMIES = ROOT / "assets/enemies"
SHADES = {  # teintes d'effet
    "blanc": lambda r, g, b: np.minimum(np.minimum(r, g), b) > 170,
    "clair": lambda r, g, b: np.minimum(np.minimum(r, g), b) > 135,
    "creme": lambda r, g, b: (r > 235) & (g > 235),
    "jaune": lambda r, g, b: (r > 150) & (g > 135) & (b < g - 30),
    "or": lambda r, g, b: (abs(r - 210) < 6) & (abs(g - 178) < 6) & (abs(b - 91) < 6),
    "froid": lambda r, g, b: (b >= r) & (r > 100),
    "etoile": lambda r, g, b: (np.minimum(np.minimum(r, g), b) > 150) | (np.minimum(np.minimum(r, g), b) > 120) & (np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b) < 20),
    "feu": lambda r, g, b: (r > 170) & (b < 90),
    "chair": lambda r, g, b: (r > 150) & (g > 110) & (r > b + 32),
    "lame": lambda r, g, b: (r > 110) & ((r - g > 30) | (np.minimum(g, b) > 160)),
    "bleu": lambda r, g, b: b > r + 15,
}


def shade(a, name):
    r, g, b = (a[..., i].astype(int) for i in range(3))
    return SHADES[name](r, g, b) & (a[..., 3] > 0)


def zone(shape, area):
    """Boite (x0, y0, x1, y1) ou polygone [(x, y), ...]."""
    m = Image.new("L", (shape[1], shape[0]))
    if len(area) == 4 and not isinstance(area[0], (tuple, list)):
        x0, y0, x1, y1 = area
        ImageDraw.Draw(m).rectangle((x0, y0, x1 - 1, y1 - 1), fill=1)
    else:
        ImageDraw.Draw(m).polygon([tuple(p) for p in area], fill=1)
    return np.array(m) > 0


def shift(a, dx, dy):
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
    return out


def grow(m, n=1):
    for _ in range(n):
        m = m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)
    return m


def aligned(a, donor, hole, ignore):
    """Donneuse recalee : moindre ecart sur la bande qui entoure la zone."""
    ring = grow(hole, 7) & ~hole & ~ignore
    flat = lambda x: np.where(x[..., 3:] > 0, x, 0).astype(int)
    best = min(((np.abs(flat(a) - flat(shift(donor, dx, dy)))[ring].sum() + 40 * (abs(dx) + abs(dy)), dx, dy) for dx in range(-7, 8) for dy in range(-7, 8)))
    return shift(donor, best[1], best[2])


def spread(a, hole):
    """Trou sans donneuse : couleur la plus frequente autour, de proche en proche."""
    hole = hole.copy()
    while hole.any():
        done = []
        for y, x in np.argwhere(hole & grow(~hole)):
            near = [tuple(a[j, i]) for j in range(y - 1, y + 2) for i in range(x - 1, x + 2) if 0 <= j < a.shape[0] and 0 <= i < a.shape[1] and not hole[j, i]]
            solid = [c for c in near if c[3] and max(c[:3]) > 40] or near
            done.append((y, x, max(solid, key=lambda c: (solid.count(c), c))))
        for y, x, c in done:
            a[y, x], hole[y, x] = c, False


def islands(a):
    solid, seen, out = a[..., 3] > 0, np.zeros(a.shape[:2], bool), []
    for start in map(tuple, np.argwhere(solid)):
        if seen[start]:
            continue
        stack, part = [start], []
        seen[start] = True
        while stack:
            y, x = stack.pop()
            part.append((y, x))
            for j in range(max(y - 1, 0), min(y + 2, a.shape[0])):
                for i in range(max(x - 1, 0), min(x + 2, a.shape[1])):
                    if solid[j, i] and not seen[j, i]:
                        seen[j, i] = True
                        stack.append((j, i))
        out.append(part)
    return sorted(out, key=len, reverse=True)


def luma(c):
    return c[..., :3] @ np.array([0.3, 0.6, 0.1])


def recolour(a, ref, limit):
    """Meme rang de luminosite, couleurs de l'image saine ; la criniere, plus saturee, est traitee a part."""
    def groups(x, lim):
        top, low = x[..., :3].max(-1).astype(int), x[..., :3].min(-1).astype(int)
        body = (x[..., 3] > 0) & (top > 60)
        mane = body & ((top - low) > lim * top)
        return body & ~mane, mane
    for mine, theirs in zip(groups(a, limit), groups(ref, 0.35)):
        if mine.any():
            src = ref[theirs]
            src = src[np.argsort(luma(src), kind="stable")]
            rank = luma(a[mine])
            # ex aequo : meme couleur, pour garder les aplats
            values, inverse, count = np.unique(rank, return_inverse=True, return_counts=True)
            middle = (np.cumsum(count) - count / 2) / count.sum()
            a[mine] = src[(middle[inverse] * len(src)).astype(int)]


class Cleaner:
    def __init__(self, enemy):
        self.enemy, self.done = enemy, {}

    def raw(self, label, i):
        old = ENEMIES / self.enemy / "attack_v3" / label / "0.png"  # image debout deja retouchee
        path = old if i == 0 and old.exists() and (label, 0) not in OPS.get(self.enemy, {}) else ENEMIES / self.enemy / "attack" / label / f"{i}.png"
        return np.array(Image.open(path).convert("RGBA"))

    def donor(self, label, ref):
        """3 = image 3 de la meme direction ; "east/1" = image 1 de l'est, retournee."""
        if isinstance(ref, str):
            other, i = ref.split("/")
            return self.get(other, int(i))[:, ::-1]
        return self.get(label, ref)

    def get(self, label, i):
        if (label, i) in self.done:
            return self.done[label, i]
        a = self.raw(label, i)
        ops = OPS.get(self.enemy, {}).get((label, i))
        if ops:
            a = self.clean(label, a, ops)
            self.done[label, i] = a
        return a

    def clean(self, label, a, ops):
        opened = np.zeros(a.shape[:2], bool)
        for op, *args in ops:
            if op == "vide":  # efface la zone, ou seulement sa teinte
                m = zone(a.shape, args[0])
                if len(args) > 1:
                    m &= shade(a, args[1])
                a[m] = 0
                opened |= m
            elif op == "teinte":  # pixels d'effet poses sur le corps
                m = zone(a.shape, args[0]) & shade(a, args[1])
                left = m.copy()
                for ref in args[2:]:
                    other = self.raw(label, ref) if (label, ref) in OPS[self.enemy] else self.donor(label, ref)
                    bad = shade(other, args[1]) & zone(a.shape, args[0])
                    other[bad] = (255, 0, 255, 255)
                    other = aligned(a, other, m, shade(a, args[1]))
                    use = left & ~((other[..., 0] == 255) & (other[..., 1] == 0) & (other[..., 2] == 255))
                    a[use] = other[use]
                    left &= ~use
                spread(a, left)
                opened |= m & (a[..., 3] == 0)
            elif op == "piece":  # morceau repris d'une autre image
                m = zone(a.shape, args[1])
                other = self.donor(label, args[0])
                other = shift(other, *args[2]) if len(args) > 2 else aligned(a, other, m, np.zeros_like(m))
                a[m] = other[m]
                opened |= m & (a[..., 3] == 0)
            elif op == "image":  # image entiere reprise ailleurs
                a = self.donor(label, args[0]).copy()
            elif op == "colle":  # morceau pose par-dessus, sans rien effacer ; decalage donne
                other = self.donor(label, args[0]).copy()
                other[~zone(a.shape, args[1])] = 0
                other = shift(other, *args[2])
                a[other[..., 3] > 0] = other[other[..., 3] > 0]
            elif op == "derriere":  # morceau glisse derriere le corps ; decalage donne
                other = self.donor(label, args[0]).copy()
                other[~zone(a.shape, args[1])] = 0
                other = shift(other, *args[2])
                free = (a[..., 3] == 0) & (other[..., 3] > 0)
                a[free] = other[free]
            elif op == "halo":  # aplat derriere le corps, atteint depuis l'exterieur
                m = a[..., 3] == 0
                colour = np.isin(a[..., 0], [c[0] for c in args[0]]) & np.isin(a[..., 1], [c[1] for c in args[0]]) & np.isin(a[..., 2], [c[2] for c in args[0]])
                start = m.copy()
                while True:
                    more = grow(m) & (colour | m)
                    if (more == m).all():
                        break
                    m = more
                a[m & ~start] = 0
                opened |= m & ~start
            elif op == "couleurs":  # corps repeint par l'effet
                recolour(a, self.donor(label, args[0]), args[1])
            elif op == "modele":  # aplat du corps : ombres reprises de l'image voisine
                flat = np.zeros(a.shape[:2], bool)
                for c in args[1]:
                    flat |= (a[..., :3] == c).all(-1) & (a[..., 3] > 0)
                if len(args) > 2:
                    flat &= zone(a.shape, args[2])
                other = aligned(a, self.donor(label, args[0]), flat, np.zeros_like(flat))
                use = flat & (other[..., 3] > 0) & (other[..., :3].max(-1) > 60)
                a[use] = other[use]
                spread(a, flat & ~use)
            elif op == "bois":  # bouclier bleu repeint aux couleurs du bois sain
                m = shade(a, "bleu") & zone(a.shape, args[1])
                wood = self.donor(label, args[0])[zone(a.shape, args[2])]
                wood = wood[(wood[:, 3] > 0) & (wood[:, 0].astype(int) > wood[:, 2] + 15)]
                wood = wood[np.argsort(luma(wood), kind="stable")]
                values, inverse, count = np.unique(luma(a[m]), return_inverse=True, return_counts=True)
                a[m] = wood[((np.cumsum(count) - count / 2) / count.sum() * len(wood)).astype(int)[inverse]]
        lit = (a[..., 3] > 0) & (a[..., :3].max(-1) > 45)
        a[opened & (a[..., 3] == 0) & grow(lit)] = (0, 0, 0, 255)  # contour noir la ou la matiere est ouverte
        for part in islands(a)[1:]:
            for y, x in part:
                a[y, x] = 0
        a[a[..., 3] == 0] = 0
        return a


SMALL = lambda box: ("teinte", box, "blanc")
CLUB = [(17, 25), (24, 25), (34, 36), (30, 40), (17, 33)]  # massue du swarm de face, image 3
OPS = {
    "range_v2": {
        **{("south", i): [("piece", 4, (25, 34, 38, 47))] for i in (1, 2, 5)},
        ("south", 3): [("piece", 4, (29, 35, 36, 46))],
        ("east", 1): [("piece", 0, (50, 33, 76, 50)), ("piece", 0, (60, 50, 76, 54))],
        ("east", 2): [("piece", 3, (50, 27, 60, 50)), ("piece", 3, (60, 27, 86, 56))],
        ("east", 4): [("piece", 5, (50, 31, 78, 50))],
        **{("north", i): [("teinte", (0, 0, 92, 92), "etoile", *[j for j in (1, 5, 2, 4, 3) if j != i])] for i in range(1, 6)},
    },
    "melee_v2": {
        ("north", 2): [("vide", (55, 0, 92, 29))],
        ("north", 3): [("vide", (60, 0, 92, 36)), ("vide", (28, 52, 35, 58), "clair")],
        ("north", 4): [("vide", (22, 52, 31, 62)), ("vide", (30, 52, 33, 58), "clair"), ("vide", (63, 30, 72, 39))],
        ("north", 5): [("vide", (0, 40, 20, 68)), ("vide", (0, 40, 30, 68), "blanc"), ("vide", (0, 40, 33, 48)), ("vide", (0, 57, 27, 68))],
    },
    "melee_swarm_v2": {
        ("south", 1): [("derriere", 3, CLUB, (9, 7))],
        ("south", 2): [("derriere", 3, CLUB, (5, 4))],
        ("south-east", 5): [("vide", (0, 0, 92, 92), "blanc")],
        ("west", 5): [("vide", [(60, 32), (78, 32), (78, 38), (62, 45), (59, 43)]), ("vide", (17, 54, 32, 66))],
        ("north", 4): [("vide", (16, 44, 26, 56))],
        ("north", 5): [("vide", (18, 45, 36, 53)), ("vide", (36, 48, 39, 53)), ("teinte", (34, 43, 48, 54), "lame", 3)],
        ("east", 2): [("piece", 3, (33, 46, 47, 58)), ("vide", (18, 41, 27, 52)), ("teinte", (24, 30, 34, 50), "froid")],
        ("east", 3): [("vide", [(6, 20), (14, 22), (24, 37), (31, 45), (31, 51), (26, 50), (17, 41), (6, 29)])],
        ("east", 4): [("vide", (10, 12, 31, 30)), ("vide", [(31, 20), (50, 28), (50, 30), (44, 31), (36, 30), (31, 30)]), ("teinte", (55, 24, 66, 32), "froid")],
        ("east", 5): [("vide", [(60, 8), (68, 8), (68, 25), (72, 36), (68, 37), (65, 31), (65, 22), (61, 19)]), ("vide", (67, 45, 84, 62)), ("vide", (65, 8, 70, 34)), ("vide", (62, 8, 70, 24)), ("vide", (66, 43, 84, 47), "clair")],
    },
    "erratic_swift_v2": {
        ("south-west", 1): [("vide", (0, 0, 92, 92), "or"), ("couleurs", 0, 0.42)],
        ("south-west", 2): [("vide", (0, 0, 92, 92), "or"), ("vide", (20, 43, 32, 50)), ("vide", (20, 50, 31, 58)), ("couleurs", 0, 0.45)],
        ("south-west", 3): [("couleurs", 0, 0.5)],
        ("south-west", 4): [("halo", [(140, 142, 122)]), ("vide", (0, 0, 23, 50)), ("vide", (34, 53, 39, 63)), ("modele", 3, [(140, 142, 122), (129, 131, 110)], [(0, 0), (92, 0), (92, 92), (54, 92), (54, 42), (0, 42)])],
        ("south-west", 5): [("halo", [(129, 131, 110)]), ("modele", 3, [(129, 131, 110), (122, 124, 103)])],
    },
    "healer_v2": {
        ("south", 0): [("piece", 2, (24, 41, 31, 48))],
        ("south", 1): [("piece", 2, (24, 41, 31, 48))],
        ("south-east", 0): [("piece", 1, (55, 39, 64, 47))],
        **{("east", i): [("piece", 1, (52, 37, 64, 48))] for i in (2, 3, 4, 5)},
        **{("north-east", i): [("piece", 2, (59, 26, 74, 47))] for i in (3, 4, 5)},
        **{("north", i): [("piece", 1, (55, 28, 66, 42))] for i in (2, 3, 4, 5)},
        ("north-west", 4): [("piece", 3, (13, 35, 24, 45))],
        ("north-west", 5): [("piece", 3, (8, 32, 26, 48))],
        ("west", 0): [SMALL((20, 35, 32, 48))],
        **{("west", i): [("piece", 0, (18, 34, 31, 47))] for i in range(1, 6)},
        ("south-west", 0): [("piece", 5, (20, 38, 28, 47))],
        **{("south-west", i): [("piece", 5, (20, 38, 28, 47))] for i in range(1, 5)},
    },
    "shield_v2": {
        ("south", 4): [("teinte", (32, 40, 40, 52), "blanc", 3), ("piece", 6, (24, 32, 32, 58))],
        ("south", 5): [("teinte", (36, 20, 72, 64), "blanc", 3), ("teinte", (20, 36, 37, 60), "blanc")],
        ("north-west", 4): [("colle", 3, (0, 0, 28, 84), (4, 1))],
        ("north-west", 5): [("image", 4)],
        ("north-west", 6): [("image", 3)],
        ("south-east", 1): [("teinte", (36, 44, 50, 62), "chair", 0)],
        ("south-east", 2): [("teinte", (36, 44, 50, 62), "chair", 0)],
        **{("south-east", i): [("vide", (10, 36, edge, 55)), ("teinte", (36, 44, 50, 62), "chair", 0)] for i, edge in ((3, 33), (4, 32), (5, 32), (6, 27))},
        ("north-east", 4): [("image", "north-west/4")],
        ("north-east", 5): [("image", "north-west/4")],
        ("west", 3): [("vide", (54, 37, 70, 43))],
        **{("east", i): [("image", f"west/{i}")] for i in (3, 4, 5)},
        **{("south-west", i): [("image", f"south-east/{i}")] for i in (3, 4, 5)},
    },
    "ranged_turret_v2": {
        ("south", 4): [("piece", 3, (22, 34, 62, 49))],
        ("east", 4): [("piece", 5, (16, 10, 82, 74))],
        ("south-east", 3): [("vide", (62, 40, 76, 53), "clair")],
        ("south-east", 4): [("vide", (62, 38, 76, 47), "clair")],
        ("south-east", 5): [("vide", (61, 40, 76, 52), "clair")],
        **{("north-east", i): [("vide", (54, 24, 70, 58), "creme")] for i in (1, 3, 5)},
        **{("south-west", i): [("teinte", (18, 32, 27, 40), "jaune")] for i in (2, 3, 4, 5)},
    },
    "ranged_artillery_v2": {
        ("east", 2): [SMALL((53, 20, 62, 36))],
        ("east", 3): [SMALL((55, 24, 64, 38))],
        ("east", 4): [("vide", (59, 26, 76, 42))],
        ("east", 5): [SMALL((54, 22, 64, 36))],
        ("north", 3): [("vide", (52, 0, 76, 24), "blanc")],
        ("north", 2): [("piece", 3, (52, 12, 66, 29))],
        ("north", 4): [("vide", (50, 0, 76, 18)), ("piece", 3, (50, 14, 76, 27))],
        ("north", 5): [("piece", 3, (52, 10, 70, 29))],
        ("north-west", 4): [("piece", 5, (6, 6, 46, 74)), ("piece", 5, (46, 41, 60, 74)), ("teinte", (44, 20, 58, 36), "feu")],
        ("west", 1): [("vide", (30, 0, 50, 12)), ("vide", (52, 45, 72, 68)), ("piece", 5, (32, 37, 53, 73))],
        ("west", 0): [("piece", 1, (28, 0, 44, 18)), ("vide", (44, 0, 60, 12)), ("piece", 5, (32, 37, 50, 73)), ("piece", 5, (48, 44, 53, 58)), ("teinte", (38, 8, 54, 16), "blanc")],
        ("west", 2): [("vide", (54, 41, 74, 66)), ("piece", 5, (32, 37, 53, 73))],
        ("west", 3): [("teinte", (61, 27, 68, 34), "clair"), ("vide", (58, 28, 78, 52), "clair")],
        ("west", 4): [("teinte", (62, 20, 66, 29), "clair"), ("vide", (58, 22, 78, 45), "clair")],
    },
}


def main():
    args = sys.argv[1:]
    board = args.pop(args.index("--planche") + 1) if "--planche" in args else None
    only = [x for x in args if not x.startswith("--")]
    rows, faults = [], 0
    for enemy, frames in OPS.items():
        if only and enemy not in only:
            continue
        c = Cleaner(enemy)
        tres = next(p for p in (ROOT / "resources/sprite_frames").glob("enemy_*.tres") if f"/{enemy}/attack" in p.read_text(encoding="utf-8"))
        text = tres.read_text(encoding="utf-8")
        for label in dict.fromkeys(k[0] for k in frames):
            before = [Image.open(ENEMIES / enemy / "attack" / label / f"{i}.png").convert("RGBA") for i in range(len(list((ENEMIES / enemy / "attack" / label).glob("*.png"))))]
            after = [c.get(label, i) for i in range(len(before))]
            palette = {tuple(p) for d in (ENEMIES / enemy / "attack").iterdir() for f in d.glob("*.png") for p in np.array(Image.open(f).convert("RGBA")).reshape(-1, 4) if p[3]} | {(0, 0, 0, 255)}
            for i, a in enumerate(after):
                if (label, i) in frames:
                    extra = {tuple(p) for p in a.reshape(-1, 4) if p[3]} - palette
                    loose = len(islands(a)) - 1
                    if extra or loose:
                        faults += 1
                        print(f"{enemy} {label} {i}: {len(extra)} couleur(s) hors source, {loose} morceau(x) detache(s)")
            rows.append((f"{enemy} {label}", before, [Image.fromarray(a) for a in after]))
        if "--essai" not in args and not faults:
            for (label, i), a in c.done.items():
                out = ENEMIES / enemy / "attack_v3" / label / f"{i}.png"
                out.parent.mkdir(parents=True, exist_ok=True)
                Image.fromarray(a).save(out)
                old = f"res://assets/enemies/{enemy}/attack/{label}/{i}.png"
                text = re.sub(r'( uid="[^"]+")? path="%s"' % re.escape(old), f' path="{old.replace("/attack/", "/attack_v3/")}"', text)
            tres.write_text(text, encoding="utf-8", newline="\n")
    print(f"{sum(len(OPS[e]) for e in OPS if not only or e in only)} images, {faults} defaut(s)")
    if board:
        n, size, scale = max(len(b) for _, b, _ in rows), 92, 3
        im = Image.new("RGB", ((2 * n * size + 10) * scale, len(rows) * 74 * scale), (75, 74, 88))
        draw = ImageDraw.Draw(im)
        for y, (name, before, after) in enumerate(rows):
            for x, pic in enumerate(before + [None] * (n - len(before)) + after):
                if pic:
                    big = pic.crop((0, 4, pic.width, 78)).resize((pic.width * scale, 74 * scale), 0)
                    im.paste(big, ((x * size + (10 if x >= n else 0)) * scale, y * 74 * scale), big)
            draw.text((4, y * 74 * scale), name + " : avant", fill="white")
            draw.text(((n * size + 10) * scale, y * 74 * scale), "apres", fill="white")
        im.save(board)
    return 1 if faults else 0


if __name__ == "__main__":
    sys.exit(main())
