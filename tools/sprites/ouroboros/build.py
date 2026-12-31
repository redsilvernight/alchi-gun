"""Assemble L'Ouroboros : planches, SpriteFrames, gueule par direction, planche de controle et film.

build.py <brut> ; refuse toute image hors contrat et tout corps discontinu.
"""
import json
import math
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "cornue"))
import build as cornue  # noqa: E402  rangement, SpriteFrames et reglages de planche de La Cornue
from ouroboros_pixels import OUTLINE, RAMPS, islands, islands_4, load  # noqa: E402
from ouroboros_poses import NECK, PIECES, SPACING, TURNS  # noqa: E402

ROOT, CAPTURES, PAPER = cornue.ROOT, cornue.CAPTURES, cornue.PAPER
ASSETS, FRAMES = ROOT / "assets/enemies/ouroboros", ROOT / "resources/sprite_frames"
SMALLEST = 12
ALLOWED = {OUTLINE} | {c for ramp in RAMPS.values() for c in ramp}
SCATTERED = {("tete", "crache"), ("tete", "brisee"), ("tete", "ouvre_p3"), ("tete", "mord_p3"), ("tete", "crache_p3"), ("tete", "hit_p3"), ("segment", "eclate"), ("noyau", "idle"), ("flaque", "apparition"), ("flaque", "disparition")}


def prepare(job):
    path, piece, action, turn, i = job
    body, lip = load(path, PIECES[piece][0])
    faults, alpha = [], body[..., 3]
    if np.concatenate([alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]]).any():
        faults.append("touche le bord")
    if set(np.unique(alpha)) - {0, 255}:
        faults.append("semi-transparent")
    if {tuple(int(v) for v in c) for c in np.unique(body[alpha > 0][:, :3], axis=0)} - ALLOWED:
        faults.append("hors palette")
    pieces = sorted(len(g) for g in islands(alpha > 0))
    if (piece, action) not in SCATTERED and len(pieces) != 1:
        faults.append(f"{len(pieces)} morceaux au lieu d'un")
    if pieces[0] < SMALLEST:
        faults.append(f"morceau de {pieces[0]} px")
    if min(len(g) for g in islands_4(alpha == 0)) < 4:
        faults.append("trou de moins de 4 px")
    return (piece, action, turn, i), body, lip, [f"{piece} {action} {turn} {i} : {f}" for f in faults]


def cells(raw):
    jobs = [(raw / f"{piece}_{action}_{turn}_{i:02d}.npz", piece, action, turn, i) for piece, (_c, _a, actions) in PIECES.items()
            for action, (count, _f, _l, turns) in actions.items() for turn in TURNS[:turns] for i in range(count)]
    with Pool(10) as pool:
        done = pool.map(prepare, jobs, chunksize=8)
    return {d[0]: d[1] for d in done}, {d[0]: d[2] for d in done}, [f for d in done for f in d[3]]


def turn_of(dx, dy):
    return TURNS[round(math.degrees(math.atan2(dy, dx)) / 22.5) % 16]


def draw(canvas, bodies, parts):
    """parts : (piece, action, image, x, y, direction) ; le plus bas passe devant, la tete gagne 10 px."""
    for piece, action, i, x, y, turn in sorted(parts, key=lambda p: p[4] + (10 if p[0] == "tete" else 0) - (200 if p[0] == "flaque" else 0)):
        ax, ay = PIECES[piece][1]
        canvas.alpha_composite(Image.fromarray(bodies[piece, action, turn, i]), (round(x) - ax, round(y) - ay))


def chain(trail, count, tick, states, breath=2):
    """Place tete, segments et queue le long d'une trace de points (x, y), du plus recent au plus ancien, un point par pixel."""
    look, body, tail = states
    parts = []
    for k in range(count + 2):
        at = 0 if k == 0 else NECK + SPACING * (k - 1)
        x, y = trail[at]
        ahead, behind = trail[max(0, at - 9)], trail[at + 9]
        i = (tick // breath + k) % 4
        piece, action = ("tete", look) if k == 0 else ("queue", tail) if k == count + 1 else ("segment", body)
        if isinstance(action, tuple):
            action, i = action
        parts.append((piece, action, i, x, y, turn_of(ahead[0] - behind[0], ahead[1] - behind[1])))
    return parts


def circle(cx, cy, r, start, length):
    return [(cx + r * math.cos(start + s / r), cy + r * math.sin(start + s / r)) for s in range(length)]


def continuity(bodies):
    """Corps d'un seul tenant, sans etranglement, dans les 16 directions droites et dans des anneaux de 60 a 160 px."""
    faults = []
    for state in ("idle", "fissure", "a_nu"):
        for turn in range(16):
            a = math.radians(22.5 * turn)
            u = (math.cos(a), math.sin(a))
            canvas = Image.new("RGBA", (420, 420))
            draw(canvas, bodies, [("segment", state, k % 4, 210 + (k - 3) * SPACING * u[0], 227 + (k - 3) * SPACING * u[1], TURNS[turn]) for k in range(7)])
            alpha = np.asarray(canvas)[..., 3] > 0
            for s in range(-3 * SPACING, 3 * SPACING + 1):  # largeur du corps en travers de l'axe
                wide = sum(alpha[round(210 + s * u[1] + w * u[0]), round(210 + s * u[0] - w * u[1])] for w in range(-30, 31))
                if wide < 30:
                    faults.append(f"corps {state} {TURNS[turn]} : {wide} px de large a {s}")
                    break
        for radius in (60, 80, 110, 160):
            canvas = Image.new("RGBA", (480, 480))
            count = round(2 * math.pi * radius / SPACING)
            step = 2 * math.pi / count
            draw(canvas, bodies, [("segment", state, k % 4, 240 + radius * math.cos(k * step), 257 + radius * math.sin(k * step), turn_of(-math.sin(k * step), math.cos(k * step))) for k in range(count)])
            alpha = np.asarray(canvas)[..., 3]
            solid, holes = len(islands(alpha > 0)), len(islands_4(alpha == 0))
            if (solid, holes) != (1, 2):
                faults.append(f"anneau {state} de {radius} px : {solid} morceaux, {holes} zones vides au lieu de 1 et 2")
    return faults


def publish(bodies, lips):
    weight = 0
    for piece, (cell, anchor, actions) in PIECES.items():
        cornue.CELL = cell
        (ASSETS / piece).mkdir(parents=True, exist_ok=True)
        regions = {}
        for action, (count, _f, _l, turns) in actions.items():
            sheet, spots = cornue.pack({(action, turn, i): bodies[piece, action, turn, i] for turn in TURNS[:turns] for i in range(count)})
            sheet.save(ASSETS / piece / f"{action}.png", optimize=True)
            weight += sheet.width * sheet.height * 4
            regions |= spots
        blocks = []
        for turns in sorted({v[3] for v in actions.values()}, reverse=True):  # une seule direction pour certaines actions
            cornue.LABELS = TURNS[:turns]
            cornue.variants = lambda turns=turns: ((name, name, 0, count, fps, loop) for name, (count, fps, loop, t) in actions.items() if t == turns)
            text = cornue.frames_resource(f"assets/enemies/ouroboros/{piece}", regions, [n for n, v in actions.items() if v[3] == turns])
            head, tail = text.split("\n[resource]\nanimations = [")
            blocks.append((head.split("\n", 2)[2], tail.rstrip()[:-1]))
        lines = [line for head, _ in blocks for line in head.split("\n")]
        links = [v for v in lines if v.startswith("[ext_resource")]
        rest = "\n".join(v for v in lines if not v.startswith("[ext_resource")).strip()
        (FRAMES / f"ouroboros_{piece}.tres").write_text('[gd_resource type="SpriteFrames" format=3]\n\n' + "\n".join(links) + "\n\n" + rest + "\n\n[resource]\nanimations = [" + ", ".join(t for _, t in blocks) + "]\n", encoding="utf-8", newline="\n")
    ax, ay = PIECES["tete"][1]
    mouths = {action: {turn: [[round(lips["tete", action, turn, i][0] - ax), round(lips["tete", action, turn, i][1] - ay)] for i in range(count)] for turn in TURNS} for action, (count, *_r) in PIECES["tete"][2].items()}
    (ASSETS / "gueule.json").write_text("{\n" + ",\n".join(f' "{n}": {json.dumps(v)}' for n, v in mouths.items()) + "\n}\n", encoding="utf-8", newline="\n")
    return mouths, weight


def ring(count, radius, cx, cy, spin, tick=0, states=("idle",) * 3):
    return chain(circle(cx, cy, radius, spin, NECK + SPACING * (count + 1) + 20), count, tick, states)


def friends():
    athanor = Image.open(ROOT / "assets/enemies/athanor/idle.png").convert("RGBA").crop((0, 192, 192, 384))
    text = (FRAMES / "cornue.tres").read_text(encoding="utf-8")
    spot = text[text.index('id="idle_south_east_2"'):]
    region = [int(v) for v in spot[spot.index("Rect2(") + 6:].split(")")[0].split(",")]
    still = Image.open(ROOT / "assets/enemies/cornue/idle.png").convert("RGBA").crop((region[0], region[1], region[0] + region[2], region[1] + region[3]))
    return [cornue.neighbour("assets/player/attack/south/0.png"), athanor.crop(athanor.getbbox()), still]


FULL = (24, 122)  # segments et rayon de l'anneau de demonstration


def lineup(bodies):
    """L'anneau a l'echelle des deux autres boss."""
    canvas = Image.new("RGBA", (760, 350), PAPER)
    x = 16
    for image in friends():
        canvas.alpha_composite(image, (x, 300 - image.height))
        x += image.width + 26
    draw(canvas, bodies, ring(*FULL, 580, 185, 2.5))
    return canvas


def board(bodies):
    rows = [(piece, action, *spec) for piece, (_c, _a, actions) in PIECES.items() for action, spec in actions.items()]
    top = lineup(bodies)
    heights = [PIECES[r[0]][0] for r in rows]
    sheet = Image.new("RGBA", (1700, 730 + 3 * 160 + sum(heights)), PAPER)
    pen = ImageDraw.Draw(sheet)
    pen.text((8, 4), "L'OUROBOROS DE MERCURE - meme grille de pixels que le heros, L'Athanor et La Cornue", fill="white")
    sheet.alpha_composite(top, (0, 16))
    lone = Image.new("RGBA", top.size)
    draw(lone, bodies, ring(*FULL, 580, 185, 2.5))
    sheet.alpha_composite(cornue.silhouette(lone).crop((400, 0, 760, 350)), (760, 16))
    for k, (state, title) in enumerate(((("ouvre", 5), "fissure"), ("brisee", "a_nu"))):
        part = Image.new("RGBA", (260, 260))
        draw(part, bodies, chain(circle(130, 140, 62, .9, 420), 10, 0, (state, title, title)))
        sheet.alpha_composite(part, (1200 + 230 * k, 60))
    y = 380
    for piece, action in (("tete", "idle"), ("tete", "ouvre"), ("tete", "brisee"), ("segment", "idle"), ("queue", "idle")):
        cell = PIECES[piece][0]
        pen.text((6, y + 40), f"{piece}\n16 dir.", fill="white")
        for k, turn in enumerate(TURNS):
            body = Image.fromarray(bodies[piece, action, turn, 5 if action == "ouvre" else 0])
            half = min(cell, 104)
            cx, cy = PIECES[piece][1][0], PIECES[piece][1][1] - 16
            left, up = max(0, cx - half // 2), max(0, cy - half // 2)
            sheet.alpha_composite(body.crop((left, up, left + half, up + half)), (70 + k * 101, y))
        y += 104
    for piece, action, count, fps, _l, turns in rows:
        cell = PIECES[piece][0]
        pen.text((6, y + cell // 2 - 10), f"{piece}\n{action}\n{count} a {fps}/s", fill="white")
        for i in range(count):
            sheet.alpha_composite(Image.fromarray(bodies[piece, action, "02" if turns > 1 else "00", i]), (80 + i * cell, y))
        y += cell
    CAPTURES.mkdir(parents=True, exist_ok=True)
    sheet.crop((0, 0, 1700, y)).convert("RGB").quantize(200, dither=0).save(CAPTURES / "ouroboros_planche.png", optimize=True)


def game_size(bodies):
    """Ecran 1920 x 1080 au zoom du jeu (1,5) : boss a 2,6 unites par pixel, heros a 2."""
    screen, zoom = Image.new("RGBA", (1920, 1080), (62, 56, 53, 255)), 1.5
    hero, *bosses = friends()
    body = Image.new("RGBA", (270, 270))
    draw(body, bodies, ring(16, 88, 135, 148, 2.5))
    x = 24
    for image, scale, floor in ((hero, 2, 1000), (bosses[0], 2.6, 560), (bosses[1], 2.6, 1040), (body, 2.6, 1070)):
        big = image.resize((round(image.width * scale * zoom), round(image.height * scale * zoom)), 0)
        if image is bosses[1]:
            x = 230
        screen.alpha_composite(big, (x, max(0, floor - big.height)))
        x += big.width + 20
    screen.convert("RGB").quantize(128, dither=0).save(CAPTURES / "ouroboros_taille_jeu.png", optimize=True)


def advance(trail, centre, radius, pace):
    """Avance la tete vers un cercle, virage borne ; un point par pixel."""
    for _ in range(pace):
        (x, y), (px, py) = trail[0], trail[4]
        a = math.atan2(y - py, x - px)
        out = math.atan2(y - centre[1], x - centre[0])
        gap = math.hypot(x - centre[0], y - centre[1]) - radius
        wish = out - math.pi / 2 - max(-1.2, min(1.2, gap / 25))
        turn = (wish - a + math.pi) % (2 * math.pi) - math.pi
        a += max(-1 / 36, min(1 / 36, turn))
        trail.insert(0, (x + math.cos(a), y + math.sin(a)))
    del trail[1100:]


def film(bodies):
    count, radius = FULL
    wide, high = 640, 370
    frames = []
    trail = circle(320, 195, radius, 1.2, 1100)
    half = count // 2 - 1
    second, burst = None, None
    for tick in range(170):
        canvas = Image.new("RGBA", (wide, high), PAPER)
        if tick < 58:
            advance(trail, (320, 195), radius, 5)
            look = ("ouvre", min(5, (tick - 46) // 2)) if tick >= 46 else ("crache", tick - 20) if 20 <= tick < 28 else "idle"
            parts = chain(trail, count, tick, (look, "fissure" if tick >= 40 else "idle", "fissure" if tick >= 40 else "idle"))
        else:
            if second is None:  # le segment du milieu eclate : le suivant devient une tete, le precedent une queue
                cut = NECK + SPACING * half
                burst = trail[cut]
                second = trail[cut + SPACING:] + [trail[-1]] * 400
                snap = tick
            if tick > snap + 3:
                advance(trail, (165, 190), 46, 8)
                advance(second, (475, 190), 46, 8)
            look = ("mord", tick - snap) if tick - snap < 5 else "idle"
            parts = chain(trail, half - 1, tick, (look, "fissure", "fissure")) + chain(second, half - 1, tick, ("brisee", "a_nu" if tick > 110 else "fissure", "a_nu" if tick > 110 else "fissure"))
            age = tick - snap
            state = ("segment", "eclate", age) if age < 8 else ("flaque", "boucle", (age // 2) % 4) if age < 60 else ("flaque", "disparition", (age - 60) // 1) if age < 65 else None
            if state:
                parts.append((*state, *burst, "00"))
        draw(canvas, bodies, parts)
        frames.append(canvas.convert("RGB").resize((wide * 2, high * 2), 0).quantize(48, dither=0))
    frames[0].save(CAPTURES / "ouroboros_anim.gif", save_all=True, append_images=frames[1:], duration=80, loop=0, optimize=True)


def main():
    bodies, lips, faults = cells(Path(sys.argv[1]))
    faults += continuity(bodies)
    if (bodies["segment", "eclate", "00", 7] != bodies["flaque", "boucle", "00", 0]).any():
        faults.append("segment eclate ne finit pas sur la premiere image de flaque boucle")
    if faults and "--essai" not in sys.argv:
        raise SystemExit("REFUS, {} defauts :\n{}".format(len(faults), "\n".join(faults[:40])))
    if faults:
        print("\n".join(faults[:40]))
    mouths, weight = publish(bodies, lips)
    board(bodies)
    game_size(bodies)
    film(bodies)
    print(f"{'ESSAI' if faults else 'OK'} {len(faults)} defaut, {len(bodies)} images, {weight / 2 ** 20:.1f} Mio de textures en memoire")
    for turn in TURNS:
        print(f"| {turn} | " + " | ".join("{}, {}".format(*mouths[a][turn][i]) for a, i in (("idle", 0), ("ouvre", 5), ("mord", 1), ("crache", 4))) + " |")


if __name__ == "__main__":
    main()
