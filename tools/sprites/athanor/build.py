"""Assemble l'Athanor : planches PNG, SpriteFrames, planche de controle et GIF. build.py <brut> ; refuse toute image hors contrat."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from pixels import CELL, RAMPS, WARM, OUTLINE, load
from poses import ACTIONS

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "assets/enemies/athanor"
CAPTURES = ROOT / "docs/refonte_visuelle/captures"
LABELS = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]  # ordre de FacingDirection
PAPER = (96, 90, 82, 255)


def variants():
    for action, (count, fps, loop, _contact, phased) in ACTIONS.items():
        for phase in (1, 2, 3) if phased else ({"phase3": 2, "death": 3}.get(action, 1),):
            yield action + (f"_p{phase}" if phased and phase > 1 else ""), action, phase, count, fps, loop


def cells(raw):
    allowed = {OUTLINE} | {c for ramp in (*RAMPS.values(), *WARM.values()) for c in ramp}
    result, mouths = {}, {}
    for name, action, phase, count, *_ in variants():
        for label in LABELS:
            for i in range(count):
                image, mouth = load(raw / f"{action}_p{phase}_{label}_{i:02d}.npz")
                alpha = image[..., 3]
                if np.concatenate([alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]]).any():
                    raise SystemExit(f"REFUS : {name} {label} {i} touche le bord")
                if set(np.unique(alpha)) - {0, 255} or {tuple(int(v) for v in c) for c in np.unique(image[alpha > 0][:, :3], axis=0)} - allowed:
                    raise SystemExit(f"REFUS : {name} {label} {i} hors palette ou semi-transparent")
                result[name, label, i] = Image.fromarray(image)
                mouths[name, label, i] = mouth
    return result, mouths


def frames_resource(sheets):
    lines = ['[gd_resource type="SpriteFrames" format=3]', ""]
    lines += [f'[ext_resource type="Texture2D" path="res://assets/enemies/athanor/{name}.png" id="{name}"]' for name in sheets]
    animations = []
    for name, _action, _phase, count, fps, loop in variants():
        for row, label in enumerate(LABELS):
            entries = []
            for i in range(count):
                key = f"{name}_{label}_{i}".replace("-", "_")
                lines += ["", f'[sub_resource type="AtlasTexture" id="{key}"]', f'atlas = ExtResource("{name}")', f"region = Rect2({i * CELL}, {row * CELL}, {CELL}, {CELL})"]
                entries.append(f'{{\n"duration": 1.0,\n"texture": SubResource("{key}")\n}}')
            animations.append('{\n"frames": [' + ", ".join(entries) + f'],\n"loop": {str(loop).lower()},\n"name": &"{name}-{label}",\n"speed": {float(fps)}\n}}')
    return "\n".join(lines + ["", "[resource]", "animations = [" + ", ".join(animations) + "]", ""])


def neighbour(path, zoom):
    image = Image.open(ROOT / path).convert("RGBA")
    image = image.crop(image.getbbox())
    return image.resize((image.width * zoom, image.height * zoom), 0)


def silhouette(image):
    black = Image.new("RGBA", image.size, (12, 10, 14, 255))
    black.putalpha(image.getchannel("A"))
    return black


def board(images):
    crop, step = (8, 0, 184, 186), 176
    rows = list(variants())
    board_ = Image.new("RGBA", (14 * step + 130, 1010 + len(rows) * 186), PAPER)
    draw = ImageDraw.Draw(board_)
    draw.text((8, 6), "L'ATHANOR - meme grille de pixels que le heros et la brute (x2)", fill="white")
    floor, x = 400, 20
    row = [neighbour("assets/player/attack/south/0.png", 2), neighbour("assets/enemies/melee_brute_v2/walk/south/0.png", 2)]
    big = [images[key].crop(images[key].getbbox()) for key in (("idle", "south", 0), ("idle_p2", "south-east", 0), ("idle_p3", "south", 0), ("spit", "south-east", 1), ("idle", "north", 0), ("idle", "east", 0))]
    row += [image.resize((image.width * 2, image.height * 2), 0) for image in big]
    for image in row:
        board_.alpha_composite(image, (x, floor - image.height))
        x += image.width + 28
    x = 20
    for image in row[:2] + [images["idle", label, 0].crop(images["idle", label, 0].getbbox()).resize([2 * v for v in images["idle", label, 0].crop(images["idle", label, 0].getbbox()).size], 0) for label in ("south", "south-east", "east", "north", "north-west")]:
        board_.alpha_composite(silhouette(image), (x, 740 - image.height))
        x += image.width + 28
    for k, label in enumerate(LABELS):
        board_.alpha_composite(images["idle", label, 0].crop(crop), (130 + k * step, 790))
        draw.text((190 + k * step, 978), label, fill="white")
    for r, (name, _a, _p, count, fps, _l) in enumerate(rows):
        y = 1010 + r * 186
        draw.text((8, y + 90), f"{name}\n{count} im. a {fps}/s", fill="white")
        for i in range(count):
            board_.alpha_composite(images[name, "south-east", i].crop(crop), (130 + i * step, y))
    CAPTURES.mkdir(parents=True, exist_ok=True)
    board_.convert("RGB").quantize(200, dither=0).save(CAPTURES / "athanor_planche.png", optimize=True)


def film(images):
    story = [("intro", 1), ("idle", 1), ("walk", 2), ("charge_windup", 1), ("charge", 3), ("charge_recover", 1), ("spit_windup", 1), ("spit", 1), ("hit", 1), ("phase2", 1),
             ("walk_p2", 1), ("spit_windup_p2", 1), ("spit_p2", 1), ("phase3", 1), ("idle_p3", 1), ("charge_windup_p3", 1), ("charge_p3", 2), ("charge_recover_p3", 1), ("death", 1)]
    timing = {name: (count, fps) for name, _a, _p, count, fps, _l in variants()}
    frames, durations = [], []
    for name, times in story:
        count, fps = timing[name]
        for i in list(range(count)) * times:
            canvas = Image.new("RGBA", (3 * CELL, CELL), PAPER)
            for k, label in enumerate(("south", "south-east", "north-west")):
                canvas.alpha_composite(images[name, label, i], (k * CELL, 0))
            frames.append(canvas.resize((6 * CELL, 2 * CELL), 0).convert("RGB").quantize(96, dither=0))
            durations.append(round(1000 / fps / 10) * 10)
    durations[-1] = 900
    frames[0].save(CAPTURES / "athanor.gif", save_all=True, append_images=frames[1:], duration=durations, loop=0)


def main():
    images, mouths = cells(Path(sys.argv[1]))
    ASSETS.mkdir(parents=True, exist_ok=True)
    names = []
    for name, _action, _phase, count, *_ in variants():
        sheet = Image.new("RGBA", (count * CELL, 8 * CELL))
        for row, label in enumerate(LABELS):
            for i in range(count):
                sheet.paste(images[name, label, i], (i * CELL, row * CELL))
        sheet.save(ASSETS / f"{name}.png", optimize=True)
        names.append(name)
    (ROOT / "resources/sprite_frames/athanor.tres").write_text(frames_resource(names), encoding="utf-8", newline="\n")
    board(images)
    film(images)
    print("OK", len(images), "images,", len(names), "planches")
    for label in LABELS:
        rest, spit = (np.rint(mouths[key]).astype(int) - (CELL // 2, 138) for key in (("idle", label, 0), ("spit", label, 1)))
        print(f"| {label} | {rest[0]}, {rest[1]} | {spit[0]}, {spit[1]} |")


main()
