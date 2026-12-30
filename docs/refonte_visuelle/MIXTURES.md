# Effets de mixture : reprise

## Fait
- Base dans `scripts/effects/mixtures/` : `MixtureFamilyStyle` (`resources/vfx/*.tres`, palette des 8 familles), `MixtureSignature` (motif, matiere, hauteur sonore ; champs `Ingredient` ou derivation), `PixelSprites` (planche indexee, blocs de 3 unites).
- Ingredients et type dominant transmis par `to_dict` / `from_dict` ; un champ malforme vaut 0, un type inconnu est ignore.
- Le serveur annonce chaque impact (`Bullet._rpc_show_impact`) : avant, la balle disparaissait chez le client avant sa propre collision et l'impact manquait.
- Feu : tir, projectile, trainee, impact, zone au rayon reel, statut sur la cible, extinction. 9 signatures (`captures/feu_signatures.png`). Melange feu + glace : accent de cristaux.

## Ordre d'affichage
Decor -10, sol des mixtures -5 (accents -4), alertes ennemies -1, creatures et flammes 0, impacts 1. Une alerte s'inscrit au groupe `PixelEffect.ALERTS` et repond a `warns_at(point)` : la zone y retire ses flammes et assombrit son sol (`captures/feu_alerte_sous_zone.png`). Le statut entoure le corps, dans son tri, et le couvre a 25 % au plus.

## Ajouter une famille
1. Planche : copier `tools/sprites/vfx/make_fire.py`, garder les cases de `PixelSprites.SPRITES` (memes positions, tailles, nombres d'images), dessiner en indices de palette 0 a 9. Sortie `assets/effects/mixtures/<famille>.png`.
2. Palette dans `resources/vfx/<famille>.tres` : 8 couleurs (0 transparent, 1 contour, 2 sombre a 6 clair, 7 fumee). Les indices 8 et 9 (matiere de l'ingredient, claire) sont ajoutes par `MixtureSignature`.
3. Shader de zone : `#include "zone_common.gdshaderinc"`, une fonction `int pattern(vec2 cell, float depth, float angle, float dither)` qui rend un indice de palette, puis `#include "zone_fragment.gdshaderinc"`. Modele : `zone_feu.gdshader`.
4. Remplir dans le `.tres` : `sheet`, `zone_shader`, `fire_sfx` (tir), `impact_sfx` (impact sans zone), `status_loop_sfx` (fichier en boucle, porte par `attach_loop`), `zone_sfx`, `zone_loop_sfx`. Son vide : ancien son ou silence. `mixture_data_test.sh` verifie les cles. `sheet` active la famille ; sans elle, l'ancien visuel reste.
5. Aucun code : tir, impact, zone et statut viennent de `ImpactEffect.spawn_visual` pour les 8 types, REBOND dominant compris. SOIN pose un statut visuel de 0,8 s sur la cible.
6. Formes propres au feu a adapter si besoin : langues dressees de `MixtureZoneVfx` et de `MixtureStatusVfx`.

## Ajouter une signature
1. Dans `resources/Ingredients/<id>.tres`, groupe Signature : `motif` (1 eclats, 2 coulant, 3 dansant, 4 massif), `particule` (1 a 9, lignes `particle_N` de la planche), `couleur_matiere` (indices 8 et 9), `hauteur_son`.
2. Champ vide : valeur derivee du rang dans la famille, du plus leger (aigu) au plus lourd (grave), au moins un demi-ton d'ecart. Avec 4 motifs pour 9 ingredients, le motif seul se repete : la particule, la hauteur et la couleur, jamais (`mixture_visual_test.sh`). Le premier ingredient donne motif principal et matiere.
3. Ne jamais toucher `degats_base`, `duree_base`, `zone_base` : `mixture_data_test.sh` compare a main.
4. Capturer, regarder les images extraites, puis relancer les trois tests.

## Mesures (RTX 3060, fenetre 1920x1080, rendu interne 1152x648 agrandi, sans vsync, 40 ennemis actifs)
| Scene | Moyenne | 99e centile | Images/s |
|---|---|---|---|
| Sans zone | 2,1 a 2,3 ms | 4,6 a 4,8 ms | 433 a 481 |
| 15 zones entretenues (20 avec les extinctions) | 2,5 a 3,3 ms | 5,0 a 8,3 ms | 300 a 398 |

Pics isoles : 20 ms sans zone, 25 ms avec. Premier tir, shaders jamais compiles : 148 ms avant, 2 a 10 ms avec `MixtureSignature.preload_all`.

## Connu
- Un tir touche deux fois un ennemi (`CollisionArea` et `Hurtbox`), comme sur main : degats, impact et zone sont doubles. Corriger changerait l'equilibrage.
- Egalite de types : le premier type verse domine.
- Anciens visuels de zone des 7 autres familles : encore a z 0, donc par-dessus les alertes, jusqu'a leur planche.

## Commandes
- Planches : `python tools/sprites/vfx/make_fire.py [apercu.png]`, puis import Godot `--headless --path . --import` (reecrit `project.godot` : ne pas le commiter).
- Donnees : `bash tools/tests/mixture_data_test.sh` (`reference` : recalcule les valeurs de main).
- Reseau : `bash tools/tests/mixture_net_test.sh`
- Affichage, signatures et base commune : `bash tools/tests/mixture_visual_test.sh`
- Performance : `bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf` ; premier tir : `first` ; alertes : `alert <dossier>` ; planche des signatures : `board <dossier>`
- Capture : `bash tools/capture/gpu_lock.sh bash tools/capture/capture.sh sortie.gif mixture=huile_enflammee target=melee [zoom=2]`
