# Decors, icones et interface

Regle : le decor reste sombre et terne ; les couleurs vives sont laissees aux mixtures, aux alertes et aux tirs. Rampes de 6 tons dans `tools/sprites/decors/palette.py`.

| Matiere | Rampe | Emploi |
|---|---|---|
| Pierre moussue | `lichen` | sol et murs de l'etage alchimie |
| Pierre de crypte | `crypte` | sol et murs de la crypte |
| Terre, roche | `terre`, `ardoise` | sol de la grotte ; ses murs, rochers, fers |
| Bois | `noyer`, `cuir` | hub ; portes, tonneau, panneaux |
| Metal | `laiton`, `rouille` | serrures, sceau du boss, cadres ; alambic, cage |
| Autres | `os`, `calcaire`, `olive`, `verre` | ossements, pilier, mousse et taches, fioles et eau |

La lumiere d'ambiance de chaque etage (code de jeu, inchangee) teinte ensuite ces couleurs : la pierre moussue parait grise en jeu.

## Change
- Sols : meme dessin, recolore par luminance ; dessus des murs assombri ; aplats des coins interieurs combles par le dallage.
- Accessoires : 14 recolores, 8 redessines par script, 4 reduits depuis les planches locales (sarcophage, statue, champignons, cristaux).
- `flaque_inflammable.png`, nouveau : `hazard_puddle.tscn`, qui explose au feu, partageait l'image de la flaque d'eau inoffensive.
- Portes : deux battants entre piliers. Boss : fer, chaine, sceau de laiton et crane.
- Interface : `scrollbar_theme.tres` devient le theme commun (le nom reste, les scenes s'en servent deja) ; pieces dans `assets/ui/theme/`. Menus et pause : panneau centre au lieu du plein ecran, mur en fond des menus. Atelier d'arme : marges reprises, le titre etait coupe.
- 11 icones confondues : `arc_voltaique`, `etincelle_vive`, `griffe_orage`, `nerf_foudre`, `statique_residuelle`, `bave_toxique`, `rosee_bienfaisante`, `essence_vitale`, `seve_de_vie`, `nectar_ambroisie`, `souffle_hivernal`.

## Garde
- 41 icones d'ingredients et toutes les pieces d'armes : lisibles et distinctes.
- `dungeon_stone` : deja terne ; ne sert qu'aux salles d'essai, les salles du jeu le remplacent.
- Torche et brasero : vraies lumieres. Etablis, coffres, portails, comptoir, marchand, etageres, sacoche et fioles du HUD : deja cuir, bois et laiton.
- Projectiles ennemis : lisibles sur les cinq sols, ambre inchange.

## Contraste
Ecart de couleur Lab median entre l'element et le sol nu sous lui (`captures/decors_contraste.png`). Une seule prise par sol : les zones sont animees, compter quelques points d'ecart d'une prise a l'autre.

| Sol | Clarte avant / apres | Saturation avant / apres | Plus faible des 8 zones avant / apres | Alerte avant / apres | Projectile ambre avant / apres |
|---|---|---|---|---|---|
| Grotte | 21 / 19 | 11 / 7 | 64 / 53 | 88 / 92 | 74 / 73 |
| Crypte | 44 / 35 | 7 / 3 | 57 / 63 | 91 / 88 | 72 / 74 |
| Alchimie | 47 / 31 | 22 / 4 | 55 / 68 | 94 / 88 | 66 / 73 |
| Hub | 52 / 32 | 54 / 25 | 65 / 71 | 39 / 62 | 67 / 62 |

## Commandes
- `python tools/sprites/decors/floors.py`, `doors.py`, `ui.py` ; `props.py <planches props>`, `icons.py <planches icones>` (planches locales, hors Git). La source est lue dans le commit `fb5fd99` : relancer redonne les memes fichiers.
- `python tools/sprites/decors/check.py` : dimensions, transparence, raccords.
- `bash tools/capture/gpu_lock.sh bash tools/capture/decors_game.sh <dossier> salles|sols|hub|accessoires|ecrans|menus`, puis `contrast.py <avant> <apres> <planche.png>`.

## Connu
- Police par defaut de Godot : aucune police dans le depot.
- Une seule tuile de sol par etage : la repetition se voit ; la varier demande du code.
- Portes a cheval sur deux salles : la lumiere d'ambiance les teinte fortement a l'etage alchimie.
