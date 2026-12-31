# L'Ouroboros de mercure : contrat d'art

Serpent en anneau fait de pièces indépendantes, posées par le code le long d'une courbe. Tête aveugle cornue, mâchoire à dents de laiton, tonneaux gris cerclés de laiton gravé ; le mercure est la seule matière claire.

- `resources/sprite_frames/ouroboros_{tete,segment,queue,noyau,flaque}.tres`, planches rognées dans `assets/enemies/ouroboros/<piece>/<action>.png` : chaque `AtlasTexture` porte sa marge, taille et ancrage ne changent jamais. `texture_filter = 1` (Nearest), échelle conseillée 2,6 unités par pixel, comme L'Athanor et La Cornue.
- Noms : `<action>-<00..15>`. 00 = est, puis sens horaire à l'écran par pas de 22,5° : `"%02d" % posmod(roundi(angle / (TAU / 16)), 16)` avec l'angle Godot. Pièces sans direction : `-00` seul. Aucun miroir, la lumière reste en haut à gauche.

| Pièce | Image | Ancrage au sol | `offset` (sprite centré) | Dessin |
|---|---|---|---|---|
| tete | 160 x 160 | (80, 100) | (0, -20) | crâne d'environ 65 px, 100 px avec les cornes |
| segment | 96 x 96 | (48, 62) | (0, -14) | 42 px de diamètre |
| queue | 160 x 160 | (80, 90) | (0, -10) | 60 px derrière l'ancrage |
| noyau | 96 x 96 | (48, 70) | (0, -22) | bulle d'environ 50 px |
| flaque | 96 x 96 | (48, 62) | (0, -14) | environ 68 x 38 px |

## Assembler le corps
- Le long de la courbe, en pixels **à l'écran** et dans toutes les directions : tête, 30 px, premier segment, puis 26 px entre segments et avant la queue (78 et 68 unités à l'échelle 2,6). Ne pas dépasser 26.
- Direction d'une pièce : tangente de la courbe vers la tête, mesurée sur 9 px de chaque côté. Rayon de virage conseillé : 60 px (156 unités) au moins.
- Ordre d'affichage : tri par y de l'ancrage ; la tête gagne 10 px ; flaque sous tout le corps.
- Décaler l'image de départ d'une pièce à l'autre (`frame = k % 4`) : le mercure ondule le long du corps.
- Anneau fermé montré sur la planche : 24 segments, rayon 122 px (317 unités). Il fait 740 unités de haut, plus que l'écran (720 au zoom du jeu) : pour le voir entier, 16 segments au plus, rayon 88 px (`captures/ouroboros_taille_jeu.png`). Après scission dans le film : 10 segments par moitié.

| Pièce, action | Images | Vitesse | Durée | Boucle | Image de contact (dès 0) |
|---|---|---|---|---|---|
| tete idle | 4 | 6/s | 0,67 s | oui | |
| tete ouvre | 6 | 12/s | 0,50 s | non | annonce ; pose tenue possible sur 5 |
| tete mord | 5 | 14/s | 0,36 s | non | 1 : mâchoire fermée, tête en avant |
| tete crache | 8 | 12/s | 0,67 s | non | 0 à 3 annonce ; 4 : départ du jet (4 à 6) |
| tete hit | 3 | 14/s | 0,21 s | non | |
| tete brisee | 4 | 6/s | 0,67 s | oui | phase 3, repos |
| tete ouvre_p3, mord_p3, crache_p3, hit_p3 | 6, 5, 8, 3 | comme la version intacte | | non | phase 3 : mêmes images de contact et même gueule |
| segment, queue : idle, fissure, a_nu | 4 | 6/s | 0,67 s | oui | phases 1, 2, mercure sans carapace |
| segment eclate | 8 | 12/s | 0,67 s | non | 1 : la carapace part ; 7 est identique à `flaque boucle` 0 |
| noyau idle | 6 | 8/s | 0,75 s | oui | |
| flaque apparition / boucle / disparition | 5 / 4 / 5 | 12 / 6 / 10 par s | 0,42 / 0,67 / 0,50 s | boucle seule | apparition 3 : pleine taille |

## Gueule, en pixels depuis l'ancrage de la tête (x à droite, y vers le bas)
`assets/enemies/ouroboros/gueule.json` : `[action][direction][image] = [x, y]`. Le jet dessiné ne sort que d'une vingtaine de pixels ; la suite, l'ombre portée et la poussière restent aux effets.

| Direction | idle 0 | ouvre 5 | mord 1 | crache 4 |
|---|---|---|---|---|
| 00 | 42, -15 | 30, -33 | 56, -4 | 47, -14 |
| 01 | 34, -6 | 24, -27 | 46, 8 | 38, -4 |
| 02 | 21, 0 | 15, -23 | 28, 16 | 23, 3 |
| 03 | 10, 2 | 7, -21 | 13, 19 | 11, 5 |
| 04 | 0, 3 | 0, -21 | 0, 20 | 0, 6 |
| 05 | -10, 2 | -7, -21 | -13, 19 | -11, 5 |
| 06 | -21, 0 | -15, -23 | -28, 16 | -23, 3 |
| 07 | -34, -6 | -24, -27 | -46, 8 | -38, -4 |
| 08 | -42, -15 | -30, -33 | -56, -4 | -47, -14 |
| 09 | -34, -35 | -24, -47 | -46, -31 | -38, -36 |
| 10 | -21, -41 | -15, -52 | -28, -39 | -23, -43 |
| 11 | -10, -44 | -7, -54 | -13, -42 | -11, -46 |
| 12 | 0, -44 | 0, -54 | 0, -43 | 0, -46 |
| 13 | 10, -44 | 7, -54 | 13, -42 | 11, -46 |
| 14 | 21, -41 | 15, -52 | 28, -39 | 23, -43 |
| 15 | 34, -35 | 24, -47 | 46, -31 | 38, -36 |

## Sources et licences
- `tools/sprites/ouroboros/build.sh <dossier de travail>` refait tout (environ 2 min, processeur seul). `ouroboros_poses.py` (pièces, tailles, mouvements), `ouroboros_render.py` (modèle Blender 5.3), `ouroboros_pixels.py` (palettes), `build.py` (planches, SpriteFrames, contrôle). Volumes, caméra, fissures, grille et rangement importés de `athanor/` et `cornue/`.
- `build.py` refuse : bord touché, demi-transparence, couleur hors palette, pièce en plusieurs morceaux (sauf gouttes et éclats), morceau de moins de 12 px, trou de moins de 4 px, corps de moins de 30 px de large dans une des 16 directions, anneau de 60, 80, 110 ou 160 px de rayon qui s'ouvre, fin de `eclate` différente de `flaque boucle`.
- L'axe des segments et de la queue est allongé dans le modèle pour garder la même longueur à l'écran dans toutes les directions. Les profils de la tête (00 et 08) sont tournés de 14° vers la caméra pour montrer la gueule.
- Part d'IA : modèle, poses et rampes écrits en code par Claude. Les concepts (FLUX.2 local) n'ont servi que de référence de forme. Aucun asset tiers.

## État
- Fait : 1244 images, planche `captures/ouroboros_planche.png`, film assemblé `captures/ouroboros_anim.gif`, comparaison `captures/ouroboros_taille_jeu.png` (images assemblées hors du jeu).
- Reste à faire : scène et combat, capture en jeu, accord humain sur le modèle.
