"""Planche d'essai : preview.py <brut> <sortie.png> <zoom> <motif...>"""
import sys
from pathlib import Path

from PIL import Image

from pixels import load

files = [f for pattern in sys.argv[4:] for f in sorted(Path(sys.argv[1]).glob(pattern + ".npz"))]
zoom, columns = int(sys.argv[3]), 4 if int(sys.argv[3]) > 1 else 8
sheet = Image.new("RGBA", (columns * 192 * zoom, -(-len(files) // columns) * 192 * zoom), (96, 90, 82, 255))
for k, f in enumerate(files):
    im = Image.fromarray(load(f)[0]).resize((192 * zoom,) * 2, 0)
    sheet.alpha_composite(im, (k % columns * 192 * zoom, k // columns * 192 * zoom))
sheet.save(sys.argv[2])
