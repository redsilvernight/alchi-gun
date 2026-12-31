"""Planche d'essai : preview.py <brut> <sortie.png> <zoom> <colonnes> <piece> <motif...>"""
import sys
from pathlib import Path

from PIL import Image

from ouroboros_pixels import load
from ouroboros_poses import PIECES

zoom, columns, cell = int(sys.argv[3]), int(sys.argv[4]), PIECES[sys.argv[5]][0]
files = [f for pattern in sys.argv[6:] for f in sorted(Path(sys.argv[1]).glob(f"{sys.argv[5]}_{pattern}.npz"))]
sheet = Image.new("RGBA", (columns * cell, -(-len(files) // columns) * cell), (96, 90, 82, 255))
for k, f in enumerate(files):
    sheet.alpha_composite(Image.fromarray(load(f, cell)[0]), (k % columns * cell, k // columns * cell))
sheet.resize((sheet.width * zoom, sheet.height * zoom), 0).save(sys.argv[2])
