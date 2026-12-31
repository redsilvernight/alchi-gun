# Effets de mixture : reprise

## Fait
- Base dans `scripts/effects/mixtures/` : `MixtureFamilyStyle` (`resources/vfx/*.tres`, palette des 8 familles), `MixtureSignature` (motif, matiere, hauteur sonore ; champs `Ingredient` ou derivation), `PixelSprites` (planche indexee, blocs de 3 unites).
- Ingredients et type dominant transmis par `to_dict` / `from_dict` ; un champ malforme vaut 0, un type inconnu est ignore.
- Le serveur annonce chaque impact (`Bullet._rpc_show_impact`) : avant, la balle disparaissait chez le client avant sa propre collision et l'impact manquait.
- Huit familles, 52 signatures : planche unique `captures/mixtures_toutes.png` (tir, impact, zone, statut, et les huit familles en gris) ; detail par famille `captures/<famille>_signatures.png`, une ligne par famille `captures/familles_comparees.png`.
- Soin : l'impact fleurit sur l'ennemi, le statut (anneau au sol qui se referme, fleurs qui montent) se pose sur le tireur, seul soigne. Un mur touche ne soigne personne, donc rien ne s'affiche sur lui.
- Rebond : anneau net a chaque choc ; la bille s'ecrase 0,09 s contre l'obstacle puis s'etire 0,15 s. Dans un melange domine par un autre type, le rebond ajoute son accent au projectile et a l'impact.
- Attraction : zone au rayon reel ; dallage tordu, spirale et eclats aspires, dessines dans le shader de sol (aucune lecture de l'ecran).
- Feu : tir, projectile, trainee, impact, zone au rayon reel, statut sur la cible, extinction. Melange feu + glace : accent de cristaux.

## Ordre d'affichage
Decor -10, sol des mixtures -5 (accents -4), alertes ennemies -1, creatures et flammes 0, impacts 1. Une alerte s'inscrit au groupe `PixelEffect.ALERTS` et repond a `warns_at(point)` : la zone y retire ses flammes et assombrit son sol (`captures/feu_alerte_sous_zone.png`). Pour les huit familles, une forme dressee qui passerait devant un ennemi ou un heros, dedans ou juste derriere le bord, n'est pas dessinee (`_hides_body`, mesure a 25 % au plus par le test), et `captures/familles_alertes.png` montre quatre zones sous des alertes. Le statut entoure le corps, dans son tri, et le couvre a 25 % au plus.

## Ajouter une famille
1. Planche : copier `tools/sprites/vfx/make_ice.py` (outils dans `vfx_common.py`), garder les cases de `LAYOUT`, identiques a `PixelSprites.SPRITES`, dessiner en indices de palette 0 a 9. Sortie `assets/effects/mixtures/<famille>.png`. `body_N` est le projectile de l'ingredient de particule N : 9 dessins differents. `particle_3` est aussi l'element commun de la famille.
2. Palette dans `resources/vfx/<famille>.tres` : 8 couleurs (0 transparent, 1 contour, 2 sombre a 6 clair, 7 fumee). Les indices 8 et 9 (matiere de l'ingredient, claire) sont ajoutes par `MixtureSignature`. Pas de rouge vif : reserve aux alertes.
3. Shader de zone : `#include "zone_common.gdshaderinc"`, `int rim(float edge, float angle, float dither)` pour le bord, `int pattern(vec2 cell, float depth, float angle, float dither)` pour le sol, puis `#include "zone_fragment.gdshaderinc"`. `motif` et `variant` (particule de l'ingredient) separent les sols. Modele : `zone_glace.gdshader`.
4. Remplir dans le `.tres` : `sheet`, `zone_shader`, `fire_sfx` (tir), `impact_sfx` (impact sans zone), `status_loop_sfx` (fichier en boucle, porte par `attach_loop`), `zone_sfx`, `zone_loop_sfx`. Son vide : ancien son ou silence. `mixture_data_test.sh` verifie les cles. `sheet` active la famille ; sans elle, l'ancien visuel reste.
5. Aucun code : tir, impact, zone et statut viennent de `ImpactEffect.spawn_visual` pour les 8 types, REBOND dominant compris. SOIN pose un statut visuel de 0,8 s sur le tireur (`get_status_target`).
6. Mouvement : champ `motion` du `.tres`, seule option ajoutee a la base, car le feu montait en boucle partout. `RISE` monte (feu), `FREEZE` pousse, se fige, se brise et neige (glace), `OOZE` gonfle, creve et coule (poison), `JUMP` saute par a-coups (electrique), `BLAST` pulse, detone et fume (explosif), `BLOOM` fleurit et s'envole (soin), `BOUNCE` s'ecrase et s'etire (rebond), `SPIRAL` aspire vers le centre (attraction). Les suites d'images, la densite et le rythme sont dans les tables de `MixtureFamilyStyle` ; une famille de plus y ajoute une ligne.

## Ajouter une signature
1. Dans `resources/Ingredients/<id>.tres`, groupe Signature : `motif` (1 eclats, 2 coulant, 3 dansant, 4 massif), `particule` (1 a 9, lignes `particle_N` de la planche), `couleur_matiere` (indices 8 et 9), `hauteur_son`.
2. Champ vide : valeur derivee du rang dans la famille, du plus leger (aigu) au plus lourd (grave), au moins un demi-ton d'ecart. Avec 4 motifs pour 9 ingredients, le motif seul se repete : la particule, la hauteur et la couleur, jamais (`mixture_visual_test.sh`). Le premier ingredient donne motif principal et matiere.
3. Ne jamais toucher `degats_base`, `duree_base`, `zone_base` : `mixture_data_test.sh` compare a main.
4. Capturer, regarder les images extraites, puis relancer les trois tests.

## Mesures (RTX 3060, fenetre 1920x1080, rendu interne 1152x648 agrandi, sans vsync, 40 ennemis actifs)
| Scene | Moyenne | 99e centile | Images/s |
|---|---|---|---|
| Sans zone | 2,8 a 3,2 ms | 6,1 a 7,7 ms | 309 a 360 |
| 15 zones, impacts de soin et de rebond en plus, huit familles (17 avec les extinctions) | 3,8 a 4,7 ms | 8,3 a 9,3 ms | 213 a 263 |

Mesure du 2026-12-31, avec les nouveaux corps et les attaques annoncees. Pics isoles : 22 a 48 ms sans zone, 18 a 20 ms avec. Premier tir : 1,4 a 2,2 ms avec `MixtureSignature.preload_all`.

## Sons souhaites
Branches aujourd'hui, avec les cles existantes : `zone_sfx` des quatre familles, `zone_loop_sfx` de la glace (`impact_area_glace_grip`), du poison et de l'electrique. A creer, puis a remplir dans le `.tres` :
| Famille | `fire_sfx` | `impact_sfx` | `status_loop_sfx` (boucle) |
|---|---|---|---|
| Glace | `fire_mixture_glace` : tintement sec | `impact_glace` : verre qui se brise | `status_glace_loop` : craquements lents |
| Poison | `fire_mixture_poison` : crachat epais | `impact_poison` : poche qui creve | `status_poison_loop` : bulles, coulures |
| Electrique | `fire_mixture_electrique` : claquement | `impact_electrique` : decharge breve | `status_electrique_loop` : gresillement par a-coups |
| Explosif | `fire_mixture_explosif` : meche et souffle | `impact_explosif` : detonation courte | `status_explosif_loop` : meche qui fuse |
| Soin | `fire_mixture_soin` : souffle clair | `impact_soin` : carillon doux qui monte | aucune, 0,8 s seulement |
| Rebond | `fire_mixture_rebond` : ressort lache | `impact_rebond` : choc de caoutchouc, court | aucune |
| Attraction | `fire_mixture_attraction` : souffle inverse | `zone_sfx` `impact_area_attraction` : aspiration grave | aucune |

## Connu
- Un tir touche deux fois un ennemi (`CollisionArea` et `Hurtbox`), comme sur main : degats, impact et zone sont doubles. Corriger changerait l'equilibrage.
- A l'impact d'un motif massif ou explosif, l'eclair couvre la cible pendant environ 0,15 s, comme pour le feu.
- Egalite de types : le premier type verse domine.
- L'ancien effet `scripts/effects/area_effect_vfx.gd` (z 0) n'est plus joue : les huit familles ont leur planche et la flaque explosive utilise l'effet Explosif. Il reste comme repli d'un style sans planche ; suppression a valider.
- Contre un ennemi, la bille consomme ses ricochets en quelques images (double contact, comme sur main) : le rebond se voit surtout contre les murs.
- Soin et Rebond n'ont pas de zone en jeu, meme si deux ingredients de soin portent une `zone_base`.
- `cendre_ardente.tres` s'appelle « Centre Ardente » en jeu : faute de frappe probable, nom laisse tel quel.

## Commandes
- Planches : `python tools/sprites/vfx/make_fire.py [apercu.png]` (`make_ice.py`, `make_poison.py`, `make_electric.py`, `make_blast.py`, `make_heal.py`, `make_bounce.py`, `make_pull.py`), puis import Godot `--headless --path . --import` (reecrit `project.godot` : ne pas le commiter).
- Donnees : `bash tools/tests/mixture_data_test.sh` (`reference` : recalcule les valeurs de main).
- Reseau : `bash tools/tests/mixture_net_test.sh` (port 47829 ; ne pas le lancer dans deux worktrees a la fois)
- Affichage, signatures et base commune : `bash tools/tests/mixture_visual_test.sh [base | numero de type...]` (toutes les parties en parallele, environ 45 s)
- Performance : `bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf` ; premier tir : `first` ; alertes : `alert <dossier> [ingredient]` ; planche des signatures : `board <dossier> <type>` (0 feu, 1 glace, 2 poison, 3 electrique, 4 soin, 5 explosif, 6 rebond, 7 attraction) ; familles comparees : `compare <dossier>`
- Planche des 52 ingredients : `bash tools/capture/gpu_lock.sh bash tools/capture/mixture_sheet.sh <dossier temporaire> docs/refonte_visuelle/captures/mixtures_toutes.png` (environ 2 min 30)
- Capture : `bash tools/capture/gpu_lock.sh bash tools/capture/capture.sh sortie.gif mixture=huile_enflammee target=melee [zoom=2]` ; ricochets sur les murs : `mixture=bille_rebondissante,bille_rebondissante target=none shift=420 aim=38 zoom=0.8`
