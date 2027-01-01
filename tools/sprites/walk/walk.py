"""Marche en marionnette de pixels, a partir de la pose debout d'une creature.

    python tools/sprites/walk/walk.py tools/sprites/walk/creatures/melee_brute.json [--planche sortie.png]

Chaque piece (jambe, bras, tete, corps) est deplacee par pixels entiers, ligne par ligne :
jamais de rotation ni de nouvelle couleur. Le fichier JSON porte tout ce qui est propre a la
creature ; voir README.md. Sort en erreur si un controle echoue.
"""
import argparse, json, math, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[3]
N4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
LABELS = "south south-east east north-east north north-west west south-west".split()


def rnd(v):
    return math.floor(v + 0.5)


def lum(c):
    return c[0] * 3 + c[1] * 6 + c[2]


def pixels(im):
    px = im.load()
    return {(x, y): px[x, y] for y in range(im.height) for x in range(im.width) if px[x, y][3]}


def lerp(points, y):
    """points = [(y, valeur)] tries ; constante hors des bornes."""
    if y <= points[0][0]:
        return points[0][1]
    for (a, va), (b, vb) in zip(points, points[1:]):
        if y <= b:
            return va + (vb - va) * (y - a) / (b - a) if b > a else vb
    return points[-1][1]


def warp(part, chain, roll=None):
    """chain = [(y, dx, dy)] : decalage entier de chaque ligne, interpole entre les articulations."""
    if not part:
        return {}
    out, xs = {}, [p[0] for p in part]
    inv = [(y + dy, y) for y, _, dy in chain]
    ys = [p[1] for p in part]
    for ty in range(min(ys) - 14, max(ys) + 15):
        if ty < inv[0][0]:
            sy = ty - chain[0][2]
        elif ty > inv[-1][0]:
            sy = ty - chain[-1][2]
        else:
            sy = rnd(lerp(inv, ty))
        dx = rnd(lerp([(y, d) for y, d, _ in chain], sy))
        for sx in range(min(xs), max(xs) + 1):
            c = part.get((sx, sy))
            if c:
                out[(sx + dx, ty + (roll(sx) if roll else 0))] = c
    return out


def mirrored(v, r, width):
    """Decoupe de la direction opposee, retournee ; la source reste celle de la direction. r = ecarts propres."""
    ox, oy = r.get("decalage", [0, 0])
    fx = lambda x: width - 1 - x + ox
    out = {**v, "avant": [-v["avant"][0], v["avant"][1]], "axe": fx(v["axe"]), "pieces": []}
    for k in ("epaules", "hanches"):
        out[k] = v[k] + oy
    for p in v["pieces"]:
        own, p = r.get("pieces", {}).get(p["nom"], {}), dict(p)
        if own is None:
            continue
        if "polygone" in p:
            p["polygone"] = [[fx(x), y + oy] for x, y in p["polygone"]]
        if "hanche_x" in p:
            p["hanche_x"] = fx(p["hanche_x"])
        if "articulations" in p:
            p["articulations"] = [y + oy for y in p["articulations"]]
        if "flexion" in p:
            p["flexion"] = -p["flexion"]
        if "fond" in p:
            y0, y1, x0, x1 = p["fond"]
            p["fond"] = [y0 + oy, y1 + oy, fx(x1), fx(x0)]
        for k in ("decalage", "course"):
            if isinstance(p.get(k), list):
                p[k] = [-p[k][0], p[k][1]]
        out["pieces"].append({**p, **own})
    out["flexion"] = -v.get("flexion", 0)
    return {**out, **{k: x for k, x in r.items() if k not in ("de", "decalage", "pieces")}}


class Creature:
    def __init__(self, path):
        self.d = json.loads(Path(path).read_text(encoding="utf-8"))
        self.n = self.d.get("images", 8)
        self.duty = self.d.get("appui", 0.5)
        for label, r in self.d.get("reflets", {}).items():
            self.d["directions"][label] = mirrored(self.d["directions"][r["de"]], r, Image.open(ROOT / self.source(label)).width)

    def source(self, label):
        return self.d.get("sources", {}).get(label) or self.d["source"].format(direction=label)

    def fps(self):
        """Le pied pose recule exactement a la vitesse du corps, de profil."""
        if "vitesse" not in self.d:
            return self.d["images_par_seconde"]
        course = max(abs(v["avant"][0]) for v in self.d["directions"].values())
        return self.n * self.d["vitesse"] * self.duty / (2 * course * self.d["echelle"])

    def split(self, label):
        v = self.d["directions"][label]
        im = Image.open(ROOT / self.source(label)).convert("RGBA")
        src = pixels(im)
        dark = min(src.values(), key=lum)
        self.crumb = crumb(src)
        self.slits = set(slits(src))  # fentes voulues : lacets, tubes
        self.tones = sorted(set(src.values()), key=lum)
        # 5e valeur : le pixel touchait deja le vide dans la source (son contour y est voulu).
        src = {(x, y): c + (any((x + i, y + j) not in src for i, j in N4),) for (x, y), c in src.items()}
        masks = {}
        for p in v["pieces"]:
            if "polygone" in p:
                m = Image.new("1", im.size)
                ImageDraw.Draw(m).polygon([tuple(q) for q in p["polygone"]], fill=1, outline=1)
                masks[p["nom"]] = m.load()
        body, parts = dict(src), {p["nom"]: {} for p in v["pieces"]}
        for xy, c in src.items():
            for p in v["pieces"]:
                if "polygone" in p and masks[p["nom"]][xy]:
                    parts[p["nom"]][xy] = c
                    del body[xy]
                    break
        whole = solid_part(src)
        for _ in range(3):  # eclat laisse par le bord d'un polygone : il suit la piece voisine
            for (x, y) in (whole & set(body)) - solid_part(body):
                own = [n for n in parts for i, j in N4 if (x + i, y + j) in parts[n]]
                if own:
                    parts[own[0]][(x, y)] = body.pop((x, y))
        parts.pop("effacer", None)
        # Matiere sous les pieces mobiles : teinte claire la plus proche du corps, sinon trou.
        solid = [(xy, c) for xy, c in body.items() if lum(c) > lum(dark) + 150]
        for p in v["pieces"]:
            if "fond" in p:
                y0, y1, x0, x1 = p["fond"]
                for (x, y) in parts[p["nom"]]:
                    if y0 <= y <= y1 and x0 <= x <= x1:
                        c = min(solid, key=lambda s: (s[0][0] - x) ** 2 + 3 * (s[0][1] - y) ** 2)[1]
                        body[(x, y)] = self.shade(c, p["fond_ombre"]) + c[4:] if "fond_ombre" in p else c
        for p in v["pieces"]:
            if "copie" in p:  # membre du cote cache : le meme, dans les tons plus sombres de la source
                ox, oy = p.get("decalage", [0, 0])
                parts[p["nom"]] = {(x + ox, y + oy): self.shade(c, p.get("ombre", 0.72)) + c[4:]
                                   for (x, y), c in parts[p["copie"]].items()}
        return im, src, body, parts, dark

    def shade(self, c, k):
        t = [v * k for v in c[:3]]
        return min(self.tones, key=lambda q: sum((a - b) ** 2 for a, b in zip(q, t)))

    def bob(self, f):
        t = self.d.get("tassement", [1, 2, 1, 0])
        return t[int(f * 8 / self.n) % len(t)]

    def frame(self, label, f, split):
        v, (im, src, body, parts, dark) = self.d["directions"][label], split
        fx, fy = v["avant"]
        w = 2 * math.pi * f / self.n
        sway = lambda g: v.get("balancement", 0) * math.sin(2 * math.pi * g / self.n)
        bx, by = rnd(sway(f)), self.bob(f)
        squash = 1 if by == max(self.d.get("tassement", [1, 2, 1, 0])) else 0
        cx, half, amp = v["axe"], v["demi_largeur"], v.get("roulis", 0)
        r = amp * math.sin(w)
        roll = lambda x: rnd(max(-1, min(1, (x - cx) / half)) * r)
        top, hip = v["epaules"], v["hanches"]
        torso = [(top, bx, by + squash), (hip, bx, by)]
        moved = {(x + bx, y + by) for x, y in self.slits}
        layers, feet = [(0, "corps", warp(body, torso, roll))], []
        for p in v["pieces"]:
            name, z = p["nom"], p.get("z", 0)
            if name == "effacer":
                continue
            ys = p.get("articulations")
            if p["role"] == "tete":
                dx = rnd(sway(f - 1)) - bx
                dy = max(-1, min(1, self.bob(f - 1) - by))
                warped = warp(parts[name], [(0, bx + dx, by + squash + dy)])
                moved |= {(x + bx + dx, y + by + squash + dy) for x, y in self.slits}
            elif p["role"] == "jambe":
                q = (f / self.n + p["phase"]) % 1
                stance = q < self.duty
                u = math.pi * (q - self.duty) / (1 - self.duty)
                s = 1 - 2 * q / self.duty if stance else -math.cos(u)
                lift = 0 if stance else math.sin(u) * p.get("levee", v["levee"])
                k = p.get("course", 1)
                gx, gy = fx * s * k, fy * s * k - lift
                bend = 0 if stance else p.get("flexion", v.get("flexion", 0)) * math.sin(u)
                hy = by + (roll(p.get("hanche_x", cx)))
                kdy = hy + (gy - hy) * 0.75
                warped = warp(parts[name], [(ys[0], bx, hy), (ys[1], (bx + gx) / 2 + bend, rnd(kdy)), (ys[2], rnd(gx), rnd(gy))])
                feet.append((name, stance, max(y for _, y in warped) - max(y for _, y in parts[name]), rnd(fy * s * k)))
            else:  # bras : oppose a la jambe du meme cote, main legerement en retard
                s = -math.cos(2 * math.pi * (f / self.n + p["phase"] - 0.04))
                ax, ay = p["course"]
                sx = sorted(x for x, _ in parts[name])[len(parts[name]) // 2]
                sdy = by + squash + roll(sx)
                hx, hyy = bx + ax * s, sdy + ay * s
                warped = warp(parts[name], [(ys[0], bx, sdy), (ys[1], rnd(hx), rnd(hyy))])
            layers.append((z, name, warped))
        out = {}
        for _, _, l in sorted(layers, key=lambda l: l[0]):
            out.update(l)
        return self.clean(out, dark, im.size, moved), feet

    def clean(self, out, dark, size, keep):
        for _ in range(3):  # fentes et trous de 1 px
            add = {q: c for q, c in slits(out).items() if q not in keep}
            if not add:
                break
            out.update(add)
        out.update((q, dark) for q in holes(out, size))
        # Contour : une teinte claire ne touche jamais le vide.
        lim = lum(dark) + 250
        for (x, y), c in list(out.items()):
            if lum(c) > lim and not c[-1] and any((x + i, y + j) not in out for i, j in N4):
                for i, j in N4:
                    out.setdefault((x + i, y + j), dark)
        # Miettes detachees, plus petites que le plus petit morceau de la source.
        for g in islands(out):
            if len(g) < self.crumb:
                for q in g:
                    del out[q]
        out.update((q, dark) for q in holes(out, size))
        im = Image.new("RGBA", size)
        for (x, y), c in out.items():
            im.putpixel((x, y), c[:4])
        return im


def solid_part(px):
    """Pixels pris dans au moins un bloc plein de 3 x 3."""
    block = [(i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)]
    return {(x + i, y + j) for x, y in px if all((x + a, y + b) in px for a, b in block) for i, j in block}


def slits(px):
    """Vides de 1 px entre deux bords, avec la teinte qui les bouche."""
    add = {}
    for (x, y) in {(x + i, y + j) for x, y in px for i, j in N4} - set(px):
        near = [px[(x + i, y + j)] for i, j in N4 if (x + i, y + j) in px]
        slit = any((x - i, y - j) in px and (x + i, y + j) in px for i, j in N4)
        if len(near) >= 3 or (slit and len(near) >= 2):
            add[(x, y)] = sorted(near, key=lum)[len(near) // 2]
    return add


def islands(px):
    left, groups = set(px), []
    while left:
        g = [left.pop()]
        for x, y in g:
            for q in [(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)]:
                if q in left:
                    left.remove(q)
                    g.append(q)
        groups.append(g)
    return groups


def crumb(src):
    return min(12, *map(len, islands(src)))


def holes(px, size):
    seen, stack = {(-1, -1)}, [(-1, -1)]
    while stack:
        x, y = stack.pop()
        for i, j in N4:
            q = (x + i, y + j)
            if q not in seen and q not in px and -1 <= q[0] <= size[0] and -1 <= q[1] <= size[1]:
                seen.add(q)
                stack.append(q)
    void = {(x, y) for x in range(size[0]) for y in range(size[1])} - set(px) - seen
    small = []
    while void:  # un vide de 1 a 3 px est un trou ; plus grand, c'est l'espace entre deux membres
        group = [void.pop()]
        for x, y in group:
            for i, j in N4:
                if (x + i, y + j) in void:
                    void.remove((x + i, y + j))
                    group.append((x + i, y + j))
        if len(group) <= 3:
            small += group
    return small


def check(label, src_im, frames, feet, tol):
    errs, src = [], pixels(src_im)
    colours, tops = set(src.values()), []
    for i, im in enumerate(frames):
        px = pixels(im)
        if set(px.values()) - colours:
            errs.append(f"{i} couleur absente de la source")
        if min(map(len, islands(px))) < crumb(src):
            errs.append(f"{i} pixels detaches")
        if len(islands(px)) > len(islands(src)):
            errs.append(f"{i} morceau detache")
        if holes(px, im.size):
            errs.append(f"{i} trou")
        if min(x for x, _ in px) < 1 or max(x for x, _ in px) > im.width - 2 or max(y for _, y in px) > im.height - 2:
            errs.append(f"{i} touche le bord du cadre")
        if not 0.88 <= len(px) / len(src) <= 1.2:
            errs.append(f"{i} surface {len(px) / len(src):.2f}")
        tops.append(im.getbbox()[1])
        for name, stance, dy, want in feet[i]:
            if stance and dy != want:
                errs.append(f"{i} pied d'appui {name} a {dy}, attendu {want}")
    if max(tops) - min(tops) > tol:
        errs.append(f"hauteur instable {tops}")
    return [f"{label}: {e}" for e in errs]


def update_tres(path, res_dir, frames, fps, creature):
    """Remplace les animations walk-* d'un SpriteFrames sans toucher aux autres."""
    import re
    text = path.read_text(encoding="utf-8")
    old = set()
    for label in LABELS:
        m = re.search(r'"frames": \[((?:(?!"frames").)*?)\],\n"loop": true,\n"name": &"walk-%s",\n"speed": [\d.]+' % label, text, re.S)
        old |= set(re.findall(r'ExtResource\("([^"]+)"\)', m.group(1)))
        body = ", ".join('{\n"duration": 1.0,\n"texture": ExtResource("walk_%s_%d")\n}' % (label.replace("-", "_"), i) for i in range(frames))
        text = text[:m.start()] + f'"frames": [{body}],\n"loop": true,\n"name": &"walk-{label}",\n"speed": {fps:.1f}' + text[m.end():]
    # Repos : l'ancien corps y servait aussi ; il devient l'image debout de l'attaque.
    for label in creature.d.get("sources", {}):  # image debout retouchee : seule la reference change
        text = re.sub(r'(?: uid="[^"]*")? path="res://%s"' % re.escape(creature.d["source"].format(direction=label)), ' path="res://%s"' % creature.source(label), text)
    ids = dict(re.findall(r'path="res://([^"]+)" id="([^"]+)"', text))
    for label, order in creature.d.get("attaque", {}).items():  # images gatees remplacees par une image propre du meme corps
        still = lambda i: creature.source(label) if i == 0 else creature.d["source"].format(direction=label)[:-5] + f"{i}.png"
        body = ", ".join('{\n"duration": 1.0,\n"texture": ExtResource("%s")\n}' % ids[still(i)] for i in order)
        text, n = re.subn(r'"frames": \[((?:(?!"frames").)*?)\](,\n"loop": \w+,\n"name": &"attack-%s")' % label, lambda m: f'"frames": [{body}]{m[2]}', text, flags=re.S)
        assert n == 1, label
    for label in LABELS:
        still = ids[creature.source(label)]
        text = re.sub(r'("texture": ExtResource\(")[^"]+("\)\n\}\],\n"loop": \w+,\n"name": &"idle-%s")' % label, r"\g<1>%s\2" % still, text)
    lines = [l for l in text.split("\n") if not (l.startswith("[ext_resource") and re.search(r' id="([^"]+)"', l).group(1) in old)]
    new = ['[ext_resource type="Texture2D" path="res://%s/%s/%d.png" id="walk_%s_%d"]' % (res_dir, l, i, l.replace("-", "_"), i) for l in LABELS for i in range(frames)]
    lines[2:2] = new
    path.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main():
    a = argparse.ArgumentParser()
    a.add_argument("fiche")
    a.add_argument("--planche", help="toutes les images agrandies x4")
    a.add_argument("--essai", action="store_true", help="n'ecrit que la planche")
    a = a.parse_args()
    c = Creature(a.fiche)
    done, errs = {}, []
    for label in c.d["directions"]:
        split = c.split(label)
        res = [c.frame(label, f, split) for f in range(c.n)]
        done[label] = [r[0] for r in res]
        errs += check(label, split[0], done[label], [r[1] for r in res], c.d.get("tolerance_hauteur", 4))
    for label, ref in c.d.get("miroirs", {}).items():
        done[label] = [ImageOps.mirror(im) for im in done[ref]]
    if a.planche:
        z, (w, h) = 4, done["south"][0].size
        rows = list(c.d["directions"])
        sheet = Image.new("RGB", ((c.n + 1) * (w - 20) * z, len(rows) * (h - 16) * z), (112, 112, 128))
        for j, label in enumerate(rows):
            for i, im in enumerate([c.split(label)[0]] + done[label]):
                im = im.crop((10, 10, w - 10, h - 6)).resize(((w - 20) * z, (h - 16) * z), 0)
                sheet.paste(im, (i * (w - 20) * z, j * (h - 16) * z), im)
        sheet.save(a.planche)
    print(f"{len(done)} directions, {c.n} images a {c.fps():.1f}/s, {len(errs)} defaut(s)")
    print("\n".join(errs[:20]))
    if errs:
        sys.exit(1)
    if a.essai:
        return
    for label, ims in done.items():
        folder = ROOT / c.d["sortie"] / label
        folder.mkdir(parents=True, exist_ok=True)
        for i, im in enumerate(ims):
            im.save(folder / f"{i}.png")
    if "sprite_frames" in c.d:
        update_tres(ROOT / c.d["sprite_frames"], c.d["sortie"], c.n, c.fps(), c)


if __name__ == "__main__":
    main()
