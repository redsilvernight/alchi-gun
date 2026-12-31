"""Grille de pixels de L'Ouroboros : le traitement de La Cornue, avec ses propres matieres."""
import sys
from pathlib import Path

import numpy as np

sys.path.append(str(Path(__file__).resolve().parents[1] / "cornue"))
import cornue_pixels as base  # noqa: E402
from cornue_pixels import OUTLINE, hexa, islands, islands_4  # noqa: E402,F401

# Le gris reste sourd : le mercure est la seule matiere claire.
base.RAMPS = RAMPS = {
    1: hexa("15171c 272a31 3b3f47 535860 6e7376 8d918d"),  # metal gris
    2: base.RAMPS[base.BRASS],  # laiton de La Cornue
    3: hexa("12080c 260e14 3f171c 5a2326 763634 8f4d45"),  # gueule
    4: hexa("1d2838 40536b 7388a0 a9bccb dbe8ee ffffff"),  # mercure
    5: hexa("40536b 7388a0 a9bccb a9bccb dbe8ee ffffff"),  # mercure dans une fissure
}
base.SHARD = 99  # aucun eclat de verre : les separations s'appliquent partout


def load(path: Path, cell):
    base.CELL = base.kit.CELL = cell
    with np.load(path) as raw:
        return base.pixelate(raw)[0], raw["lip"]
