# Decors, icones et interface

Regle : le decor reste sombre et terne ; les couleurs vives sont laissees aux mixtures, aux alertes et aux tirs. Rampes de 6 tons dans `tools/sprites/decors/palette.py`.

| Matiere | Rampe | Emploi |
|---|---|---|
| Etages | `alchimie_*`, `crypte_*`, `grotte_*` | sol et dessus des murs, une teinte propre a chacun |
| Roche, fer | `ardoise` | rochers, ferrures |
| Bois | `noyer`, `cuir` | hub ; portes, tonneau, panneaux |
| Metal | `laiton`, `rouille` | serrures, sceau du boss, cadres ; alambic, cage |
| Autres | `os`, `calcaire`, `olive`, `verre` | ossements, pilier, mousse et taches, fioles et eau |

## Identite des etages
La lumiere d'ambiance de `scripts/game.gd` teinte le decor : les rampes des etages sont donc donnees en couleur Lab voulue EN JEU, puis divisees par cette lumiere (`GAINS`, `lit_ramp`). Changer l'ambiance dans le code oblige a mettre `GAINS` a jour et a relancer `floors.py`.

| Etage | Sol mesure en jeu | Dessus des murs mesure |
|---|---|---|
| Grotte | terre brun-rouge, L 24 a +9 b +5 | bleu ardoise, L 28 a -1 b -20 |
| Crypte | bleu-vert froid, L 34 a -5 b -8 | vert petrole sombre, L 14 a -11 b -3 |
| Alchimie | vert mousse, L 33 a -11 b +10 | brun-ocre sombre, L 16 a +3 b +14 |

Ecart entre deux etages : 18,3 au moins au sol, 22,7 aux murs. `contrast.py` sort en erreur sous 15.

## Change
- Sols : meme dessin, recolore par luminance ; dessus des murs assombri ; aplats des coins interieurs combles par le dallage.
- Accessoires : 14 recolores, 8 redessines par script, 4 reduits depuis les planches locales (sarcophage, statue, champignons, cristaux).
- `flaque_inflammable.png`, nouveau : `hazard_puddle.tscn`, qui explose au feu, partageait l'image de la flaque d'eau inoffensive.
- Portes : deux battants entre piliers ; ouvertes, battants replies de 10 px et seuil au sol, soit 300 px libres sur 320. Boss : fer, chaine, sceau de laiton et crane.
- Interface : `scrollbar_theme.tres` devient le theme commun (le nom reste, les scenes s'en servent deja) ; pieces dans `assets/ui/theme/`. Menus et pause : panneau centre au lieu du plein ecran, mur en fond des menus. Atelier d'arme : marges reprises, le titre etait coupe. Curseur et rail s'eclaircissent au focus. Le menu principal se masque derriere Options et Profils (`main_menu.gd`). Filtre Nearest pose sur la racine de chaque ecran (le projet est en lineaire) ; les icones et l'arme, redimensionnees, restent en lineaire.
- Collisions et occulteurs du sarcophage et de la statue retraces sur le dessin.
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
| Grotte | 21 / 24 | 11 / 11 | 76 / 70 | 88 / 75 | 73 / 62 |
| Crypte | 44 / 33 | 7 / 10 | 57 / 62 | 91 / 96 | 72 / 81 |
| Alchimie | 47 / 31 | 22 / 17 | 55 / 67 | 94 / 92 | 66 / 71 |
| Hub | 52 / 33 | 54 / 25 | 68 / 72 | 39 / 62 | 67 / 62 |

## Commandes
- `python tools/sprites/decors/floors.py`, `doors.py`, `ui.py` ; `props.py <planches props>`, `icons.py <planches icones>` (planches locales, hors Git). La source est lue dans le commit `fb5fd99` : relancer redonne les memes fichiers.
- `python tools/sprites/decors/check.py` : dimensions, transparence, raccords, collisions du sarcophage et de la statue.
- `bash tools/capture/gpu_lock.sh bash tools/capture/decors_game.sh <dossier> salles|sols|hub|accessoires|ecrans|menus`, puis `contrast.py <avant> <apres> <planche.png>`.

## Connu
- Police par defaut de Godot : aucune police dans le depot.
- Une seule tuile de sol par etage : la repetition se voit ; la varier demande du code.
- Portes a cheval sur deux salles : la lumiere d'ambiance les teinte fortement a l'etage alchimie.
- Option « Eclairage dynamique » coupee : le decor s'affiche sans la lumiere d'ambiance, en teintes plus vives (crypte bleue, alchimie verte) ; contraste non mesure dans ce mode.
