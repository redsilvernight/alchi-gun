"""Palette commune des decors et recoloration par rampe. Rampes du plus sombre au plus clair."""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
# Dernier commit portant les images d'avant la refonte des decors : la recoloration part toujours de lui.
ORIGIN = "fb5fd99"

RAMPS = {
    "contour": ["14111a"],
    "ardoise": ["1b1c24", "2b2e39", "3e434f", "555c68", "717a84", "939b9f"],
    "calcaire": ["28231f", "433c35", "605749", "7f7462", "a0947d", "c0b59b"],
    "lichen": ["191f1b", "27322a", "374637", "4a5d46", "617658", "819272"],
    "crypte": ["1c1b24", "2d2b39", "424052", "59566a", "757186", "9893a4"],
    "olive": ["1d1f19", "2e3226", "414735", "565c45", "6f7458", "8d9072"],
    "cuir": ["20131a", "3a2224", "57342c", "774a36", "986644", "b98a5e"],
    "noyer": ["1d1518", "31221f", "493228", "5f4332", "77563f", "93714f"],
    "laiton": ["2b1d18", "523a20", "7c5a2b", "a67f3c", "cda75a", "ecd48e"],
    "os": ["33291f", "5d4e3a", "8a7756", "b5a27a", "d6c79f", "ece3c4"],
    "terre": ["1c171c", "2b2327", "3a2f31", "4b3d3c", "5e4e49", "74635a"],
    "verre": ["1f262c", "38464c", "566a6e", "7c9292", "a6b8b2", "d4ded4"],
    "rouille": ["22141a", "44241f", "6b3a28", "8c5334", "a87148", "c29468"],
}


def rgb(code):
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


def original(path):
    """Image d'origine lue dans Git : relancer le script redonne le meme fichier."""
    data = subprocess.run(["git", "show", f"{ORIGIN}:{path}"], cwd=ROOT, capture_output=True, check=True).stdout
    import io
    return np.array(Image.open(io.BytesIO(data)).convert("RGBA"))


def luma(pixels):
    return pixels[..., :3] @ np.array([0.299, 0.587, 0.114])


def hsv(pixels):
    values = np.array(Image.fromarray(pixels[..., :3]).convert("HSV")).astype(float)
    return values[..., 0] * 360 / 255, values[..., 1] / 255, values[..., 2] / 255


def ramp_map(pixels, mask, ramp, low=None, high=None, first=0, last=None):
    """Remplace les pixels du masque par la rampe, selon leur luminance entre low et high (percentiles 2 et 98 par defaut)."""
    colors = np.array([rgb(code) for code in RAMPS[ramp]])[first:last]
    if not mask.any():
        return
    light = luma(pixels.astype(float))
    low = np.percentile(light[mask], 2) if low is None else low
    high = np.percentile(light[mask], 98) if high is None else high
    index = np.clip((light - low) / max(high - low, 1) * len(colors), 0, len(colors) - 1).astype(int)
    pixels[mask, :3] = colors[index[mask]]


def polygon_mask(size, polygons):
    image = Image.new("1", size)
    for points in polygons:
        ImageDraw.Draw(image).polygon([tuple(p) for p in points], fill=1)
    return np.array(image)


def save(pixels, path):
    pixels[pixels[..., 3] < 128] = 0
    pixels[pixels[..., 3] >= 128, 3] = 255
    Image.fromarray(pixels).save(ROOT / path)
    colors = len(np.unique(pixels[pixels[..., 3] > 0][:, :3], axis=0))
    print(f"{path} {pixels.shape[1]}x{pixels.shape[0]} {colors} couleurs")
