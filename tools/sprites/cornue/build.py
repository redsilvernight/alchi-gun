"""Assemble La Cornue : planches, calque de liquide, SpriteFrames, positions du bec, planche de controle et GIF.

build.py <brut> ; refuse toute image hors contrat.
"""
import json
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from cornue_pixels import CELL, LEVEL_MAX, LEVEL_MIN, LINE, LIQUID, OUTLINE, RAMPS, SURFACE, islands, islands_4, load, pour
from cornue_poses import BREAK, SWEEP, variants

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "assets/enemies/cornue"
FRAMES = ROOT / "resources/sprite_frames"
CAPTURES = ROOT / "docs/refonte_visuelle/captures"
LABELS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]  # ordre de FacingDirection
ANCHOR = (144, 212)
PAPER = (96, 90, 82, 255)
SMALLEST = 12  # plus petit morceau detache admis, contour compris (eclat de verre)
WIDEST = 2048
ALLOWED = {OUTLINE} | {c for ramp in RAMPS.values() for c in ramp}
STEADY = ("idle", "spray_windup", "spray", "spray_recover", "slam", "lob_windup", "lob", "hit", "phase2", "phase3")  # pieds plantes


def prepare(job):
    """Une image : pixels, controle propre a l'image, position du bec et des pieds."""
    path, name, action, phase, label, i, count = job
    body, mask, lip, feet = load(path)
    faults, alpha = [], body[..., 3]
    if np.concatenate([alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]]).any():
        faults.append("touche le bord")
    if set(np.unique(alpha)) - {0, 255}:
        faults.append("semi-transparent")
    if {tuple(int(v) for v in c) for c in np.unique(body[alpha > 0][:, :3], axis=0)} - ALLOWED:
        faults.append("hors palette")
    pieces = sorted(len(g) for g in islands(alpha > 0))
    if (phase < 3 or (action == "phase3" and i < BREAK)) and len(pieces) != 1:
        faults.append(f"{len(pieces)} morceaux au lieu d'un")
    if pieces[0] < SMALLEST:
        faults.append(f"morceau de {pieces[0]} px")
    if min(len(g) for g in islands_4(alpha == 0)) < 4:
        faults.append("trou de moins de 4 px")
    if (mask[..., 3] & ~alpha).any() or (mask[..., 0] > mask[..., 1]).any():
        faults.append("calque de liquide hors du corps ou seuils inverses")
    if mask.any():
        filled = [int((pour(mask, k / 4)[..., 3] > 0).sum()) for k in range(5)]
        if filled[0] or any(b <= a for a, b in zip(filled, filled[1:])):
            faults.append(f"niveaux non croissants {filled}")
    return (name, label, i), body, mask, lip, feet, [f"{name} {label} {i} : {f}" for f in faults]


def cells(raw):
    jobs = [(raw / f"{action}_p{phase}_{label}_{i:02d}.npz", name, action, phase, label, i, count) for name, action, phase, count, *_ in variants() for label in LABELS for i in range(count)]
    with Pool(10) as pool:
        done = pool.map(prepare, jobs, chunksize=8)
    faults = [f for item in done for f in item[5]]
    feet = {item[0]: item[4] for item in done}
    for name, action, *_ in variants():
        for label in LABELS:
            rest = feet["idle", label, 0]
            for (n, l, i), here in feet.items():
                if (n, l) == (name, label) and action in STEADY and np.abs(here - rest).max() > 2:
                    faults.append(f"{name} {label} {i} : pieds deplaces {(here - rest).tolist()}")
    if faults:
        raise SystemExit("REFUS, {} defauts :\n{}".format(len(faults), "\n".join(faults[:40])))
    return {i[0]: i[1] for i in done}, {i[0]: i[2] for i in done}, {i[0]: i[3] for i in done}


def pack(arrays, whole=()):
    """Range des images rognees sur des etageres ; rend la planche et, par image, sa region et sa marge."""
    boxes = {}
    for key, array in arrays.items():
        ys, xs = np.nonzero(array[..., 3])
        boxes[key] = (0, 0, CELL, CELL) if key in whole else (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1) if len(xs) else (0, 0, 1, 1)
    x = y = shelf = 0
    spots = {}
    for key in sorted(boxes, key=lambda k: -(boxes[k][3] - boxes[k][1])):
        w, h = boxes[key][2] - boxes[key][0], boxes[key][3] - boxes[key][1]
        if x + w > WIDEST:
            x, y, shelf = 0, y + shelf + 1, 0
        spots[key] = (x, y)
        x, shelf = x + w + 1, max(shelf, h)
    sheet = Image.new("RGBA", (WIDEST, y + shelf))
    regions = {}
    for key, (px, py) in spots.items():
        x0, y0, x1, y1 = boxes[key]
        sheet.paste(Image.fromarray(arrays[key][y0:y1, x0:x1]), (px, py))
        regions[key] = (px, py, x1 - x0, y1 - y0), (x0, y0, CELL - (x1 - x0), CELL - (y1 - y0))
    sheet = sheet.crop((0, 0, max(r[0] + r[2] for r, _ in regions.values()), sheet.height))
    for key, ((px, py, w, h), (left, top, *_)) in regions.items():  # relecture : la planche rend bien l'image d'origine
        again = Image.new("RGBA", (CELL, CELL))
        again.paste(sheet.crop((px, py, px + w, py + h)), (left, top))
        if (np.asarray(again) != arrays[key]).any():
            raise SystemExit(f"REFUS : {key} mal rangee dans sa planche")
    return sheet, regions


def frames_resource(folder, regions, sheets):
    lines = ['[gd_resource type="SpriteFrames" format=3]', ""]
    lines += [f'[ext_resource type="Texture2D" path="res://{folder}/{name}.png" id="{name}"]' for name in sheets]
    animations = []
    for name, _action, _phase, count, fps, loop in variants():
        if name not in sheets:
            continue
        for label in LABELS:
            entries = []
            for i in range(count):
                region, margin = regions[name, label, i]
                key = f"{name}_{label}_{i}".replace("-", "_")
                lines += ["", f'[sub_resource type="AtlasTexture" id="{key}"]', f'atlas = ExtResource("{name}")', "region = Rect2({}, {}, {}, {})".format(*region)]
                if any(margin):
                    lines.append("margin = Rect2({}, {}, {}, {})".format(*margin))
                entries.append(f'{{\n"duration": 1.0,\n"texture": SubResource("{key}")\n}}')
            animations.append('{\n"frames": [' + ", ".join(entries) + f'],\n"loop": {str(loop).lower()},\n"name": &"{name}-{label}",\n"speed": {float(fps)}\n}}')
    return "\n".join(lines + ["", "[resource]", "animations = [" + ", ".join(animations) + "]", ""])


def write_material():
    color = lambda c: ", ".join(f"{v / 255:.6g}" for v in c)
    text = f"""[gd_resource type="ShaderMaterial" format=3]

[ext_resource type="Shader" path="res://assets/enemies/cornue/cornue_liquide.gdshader" id="1"]

[resource]
resource_local_to_scene = true
shader = ExtResource("1")
shader_parameter/niveau = 1.0
shader_parameter/tons = PackedColorArray({", ".join(color(c) + ", 1" for c in RAMPS[LIQUID][:5])})
shader_parameter/surface = Color({color(SURFACE)}, 1)
shader_parameter/menisque = Color({color(LINE)}, 1)
shader_parameter/flash = Vector4(0, 0, 0, 0)
shader_parameter/tint = Vector4(0, 0, 0, 0)
shader_parameter/stretch = Vector2(1, 1)
shader_parameter/recoil = Vector2(0, 0)
shader_parameter/feet = 30.0
"""
    (ASSETS / "cornue_liquide.tres").write_text(text, encoding="utf-8", newline="\n")


def level_of(name, i):
    """Niveau montre sur la planche et le film ; en jeu, c'est la vie qui le donne."""
    if name == "intro":
        return [0, 0, .12, .28, .45, .62, .8, .95][min(i, 7)] if i < 8 else 1.0
    return .30 if name == "phase3" else .55 if name.endswith("_p2") or name == "phase2" else .9


def compose(bodies, masks, key, level):
    image = Image.fromarray(bodies[key])
    image.alpha_composite(Image.fromarray(pour(masks[key], level)))
    return image


def neighbour(path):
    image = Image.open(ROOT / path).convert("RGBA")
    return image.crop(image.getbbox())


def double(image):
    image = image.crop(image.getbbox())
    return image.resize((image.width * 2, image.height * 2), 0)


def silhouette(image):
    black = Image.new("RGBA", image.size, (12, 10, 14, 255))
    black.putalpha(image.getchannel("A"))
    return black


def board(show):
    crop, high, step = (24, 30, 264, 262), 234, 242
    rows = list(variants())
    athanor = Image.open(ROOT / "assets/enemies/athanor/idle.png").convert("RGBA").crop((0, 192, 192, 384))
    sheet = Image.new("RGBA", (14 * step + 130, 1340 + len(rows) * high), PAPER)
    draw = ImageDraw.Draw(sheet)
    draw.text((8, 6), "LA CORNUE - meme grille de pixels que le heros et L'Athanor (x2)", fill="white")
    friends = [double(neighbour("assets/player/attack/south/0.png")), double(athanor)]
    big = [double(show(key)) for key in (("idle", "south-east", 2), ("idle", "south", 2), ("idle", "north-west", 2), ("idle_p2", "east", 2), ("slam", "east", 1), ("idle_p3", "south-east", 1), ("idle_p3", "south", 1))]
    for floor, shapes in ((400, friends + big), (800, [silhouette(v) for v in friends + big])):
        x = 20
        for image in shapes:
            sheet.alpha_composite(image, (x, floor - image.height))
            x += image.width + 30
    for k, level in enumerate((1, .75, .5, .25, 0)):
        sheet.alpha_composite(show(("idle", "south-east", 2), level).crop(crop), (130 + k * step, 832))
        draw.text((210 + k * step, 1064), f"niveau {level}", fill="white")
    for k, label in enumerate(LABELS):
        sheet.alpha_composite(show(("idle", label, 2)).crop(crop), (130 + k * step, 1084))
        draw.text((210 + k * step, 1316), label, fill="white")
    for r, (name, _a, _p, count, fps, _l) in enumerate(rows):
        y = 1340 + r * high
        draw.text((8, y + 100), f"{name}\n{count} im. a {fps}/s", fill="white")
        for i in range(count):
            sheet.alpha_composite(show((name, "south-east", i)).crop(crop), (130 + i * step, y))
    CAPTURES.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").quantize(200, dither=0).save(CAPTURES / "cornue_planche.png", optimize=True)


def film(show):
    story = ["intro", "idle", "walk", "walk", "spray_windup", "spray", "spray_recover", "slam_windup", "slam", "lob_windup", "lob", "hit", "phase2", "walk_p2", "spray_windup_p2", "spray_p2", "spray_recover_p2",
             "phase3", "idle_p3", "walk_p3", "burst_windup", "burst", "regroup", "hit_p3", "death"]
    timing = {name: (count, fps) for name, _a, _p, count, fps, _l in variants()}
    frames, durations = [], []
    for name in story:
        count, fps = timing[name]
        for i in range(count):
            canvas = Image.new("RGBA", (3 * 252, 252), PAPER)
            for k, label in enumerate(("south", "south-east", "north-west")):
                canvas.alpha_composite(show((name, label, i)).crop((18, 22, 270, 274)), (k * 252, 0))
            frames.append(canvas.resize((1512, 504), 0).convert("RGB").quantize(64, dither=0))
            durations.append(round(100 / fps) * 10)
    durations[-1] = 900
    frames[0].save(CAPTURES / "cornue.gif", save_all=True, append_images=frames[1:], duration=durations, loop=0)


def main():
    bodies, masks, lips = cells(Path(sys.argv[1]))
    (ASSETS / "liquide").mkdir(parents=True, exist_ok=True)
    regions, liquid_regions, sheets, liquids, beaks = {}, {}, [], [], {}
    for name, action, phase, count, *_ in variants():
        keys = [(name, label, i) for label in LABELS for i in range(count)]
        # SpriteShatter lit l'image sans sa marge : la derniere image de la mort reste entiere.
        sheet, spots = pack({k: bodies[k] for k in keys}, {k for k in keys if name == "death" and k[2] == count - 1})
        sheet.save(ASSETS / f"{name}.png", optimize=True)
        regions |= spots
        sheets.append(name)
        if any(masks[k].any() for k in keys):
            sheet, spots = pack({k: masks[k] for k in keys})
            sheet.save(ASSETS / "liquide" / f"{name}.png", optimize=True)
            liquid_regions |= spots
            liquids.append(name)
        beaks[name] = {label: [[int(v) for v in np.rint(lips[name, label, i] - ANCHOR)] for i in range(count)] for label in LABELS}
    (FRAMES / "cornue.tres").write_text(frames_resource("assets/enemies/cornue", regions, sheets), encoding="utf-8", newline="\n")
    (FRAMES / "cornue_liquide.tres").write_text(frames_resource("assets/enemies/cornue/liquide", liquid_regions, liquids), encoding="utf-8", newline="\n")
    (ASSETS / "bec.json").write_text("{\n" + ",\n".join(f' "{n}": {json.dumps(v)}' for n, v in beaks.items()) + "\n}\n", encoding="utf-8", newline="\n")
    write_material()
    show = lambda key, level=None: compose(bodies, masks, key, level_of(key[0], key[2]) if level is None else level)
    board(show)
    film(show)
    print("OK 0 defaut,", len(bodies), "images,", len(sheets), "planches,", len(liquids), "calques, balayage", SWEEP, "niveaux", LEVEL_MIN, LEVEL_MAX)
    for label in LABELS:
        print(f"| {label} | " + " | ".join("{}, {}".format(*beaks[a][label][i]) for a, i in (("idle", 0), ("spray", 0), ("spray", 5), ("spray", 9), ("slam", 1), ("lob", 1))) + " |")


if __name__ == "__main__":
    main()
