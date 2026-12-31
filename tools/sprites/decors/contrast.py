"""Contraste des zones, de l'alerte et du projectile sur chaque sol : python tools/sprites/decors/contrast.py <captures avant> <captures apres> <planche.png>.
Captures de tools/capture/decors_game.sh <dossier> sols. Ecart de couleur Lab median entre l'element (son quart le plus marque) et le sol nu sous lui."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

FLOORS = ["grotte", "crypte", "alchimie", "hub", "pierre"]
IDENTITY_GAP = 15
AREAS = {
    "feu": (110, 100, 290, 300), "glace": (380, 60, 580, 300), "poison": (660, 60, 860, 300), "electrique": (950, 30, 1250, 360),
    "explosif": (60, 360, 370, 660), "soin": (430, 390, 570, 570), "rebond": (630, 390, 770, 570), "attraction": (790, 400, 1300, 860),
    "alerte": (320, 700, 520, 830), "projectile": (90, 860, 400, 900),
}


def lab(image):
    c = np.array(image).astype(float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / [0.9505, 1, 1.089]
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.dstack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])])


def measure(folder, floor):
    bare, full = (lab(Image.open(folder / f"sol_{floor}{suffix}.png").convert("RGB")) for suffix in ("_nu", ""))
    gaps = np.linalg.norm(full - bare, axis=-1)
    result = {}
    for name, (x0, y0, x1, y1) in AREAS.items():
        area = gaps[y0:y1, x0:x1]
        element = area[area > 8]
        result[name] = float(np.median(element[element >= np.percentile(element, 75)])) if element.size > 40 else 0.0
    ground = bare[200:700, 200:1140]
    return result, float(ground[..., 0].mean()), float(np.hypot(ground[..., 1], ground[..., 2]).mean())


def identity(folder):
    """Lab median en jeu du sol et du dessus du mur ouest, hors halo du heros."""
    result = {}
    for floor in FLOORS[:3]:
        bare = lab(Image.open(folder / f"sol_{floor}_nu.png").convert("RGB"))
        result[floor] = [np.median(bare[y0:y1, x0:x1].reshape(-1, 3), axis=0) for x0, y0, x1, y1 in ((200, 200, 1140, 550), (2, 100, 18, 300))]
    return result


if __name__ == "__main__":
    before, after, board = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    print("sol | etat | clarte | saturation | " + " | ".join(AREAS))
    for name in FLOORS:
        for state, source in (("avant", before), ("apres", after)):
            values, light, chroma = measure(source, name)
            print(f"{name} | {state} | {light:.0f} | {chroma:.0f} | " + " | ".join(f"{v:.0f}" for v in values.values()))
    weak = False
    for state, source in (("avant", before), ("apres", after)):
        colors = identity(source)
        for floor, pair in colors.items():
            print(state, floor, *(f"{part} L{c[0]:.0f} a{c[1]:+.0f} b{c[2]:+.0f}" for part, c in zip(("sol", "mur"), pair)))
        for i, first in enumerate(FLOORS[:3]):
            for second in FLOORS[i + 1:3]:
                gaps = [float(np.linalg.norm(a - b)) for a, b in zip(colors[first], colors[second])]
                weak |= state == "apres" and min(gaps) < IDENTITY_GAP
                print(f"{state} {first} / {second} : dE sol {gaps[0]:.1f}, mur {gaps[1]:.1f}")
    sheet = Image.new("RGB", (2 * 680, len(FLOORS) * 500))
    pen = ImageDraw.Draw(sheet)
    for row, name in enumerate(FLOORS):
        for column, (state, source) in enumerate((("avant", before), ("apres", after))):
            shot = Image.open(source / f"sol_{name}.png").convert("RGB").resize((672, 480), Image.LANCZOS)
            sheet.paste(shot, (column * 680, row * 500 + 16))
            pen.text((column * 680 + 4, row * 500 + 2), f"{name} {state}", fill="white")
    sheet.save(board)
    sys.exit("etages trop proches" if weak else 0)
