# Effets de mixture : reprise

## Fait
- Base dans `scripts/effects/mixtures/` : `MixtureFamilyStyle` (`resources/vfx/*.tres`, palette des 8 familles), `MixtureSignature` (motif, matiere, hauteur sonore ; champs `Ingredient` ou derivation), `PixelSprites` (planche indexee, blocs de 3 unites).
- Ingredients et type dominant transmis par `to_dict` / `from_dict` ; un champ malforme vaut 0, un type inconnu est ignore.
- Le serveur annonce chaque impact (`Bullet._rpc_show_impact`) : avant, la balle disparaissait chez le client avant sa propre collision et l'impact manquait.
- Feu : tir, projectile, trainee, impact, zone au rayon reel, statut sur la cible, extinction. Signatures : huile_enflammee, flamme_follette, coulee_de_lave. Melange feu + glace : accent de cristaux.

## Ajouter une famille
1. Planche : copier `tools/sprites/vfx/make_fire.py`, garder les cases de `PixelSprites.SPRITES` (memes positions, tailles, nombres d'images), dessiner en indices de palette 0 a 9. Sortie `assets/effects/mixtures/<famille>.png`.
2. Palette dans `resources/vfx/<famille>.tres` : 8 couleurs (0 transparent, 1 contour, 2 sombre a 6 clair, 7 fumee). Les indices 8 et 9 (matiere de l'ingredient, claire) sont ajoutes par `MixtureSignature`.
3. Shader de zone : copier `zone_feu.gdshader`, garder les uniformes (`palette`, `blobs`, `radius`, `grow`, `life`, `age`, `motif`, `ring_only`, `noise_offset`) et `PIXEL` ; une fonction par motif.
4. Remplir dans le `.tres` : `sheet`, `zone_shader`, `fire_sfx` (tir), `impact_sfx` (impact sans zone), `status_loop_sfx` (fichier en boucle, porte par `attach_loop`), `zone_sfx`, `zone_loop_sfx`. Son vide : ancien son ou silence. `mixture_data_test.sh` verifie les cles. `sheet` active la famille ; sans elle, l'ancien visuel reste.
5. SOIN et ATTRACTION : `impact_heal.gd` et `impact_pull.gd` n'appellent pas encore les effets communs ; imiter `spawn_visual` de `impact_area.gd`. REBOND n'a pas d'effet dans `MixtureToEffect` : seulement un nombre de rebonds.
6. Formes propres au feu a adapter si besoin : langues dressees de `MixtureZoneVfx` et de `MixtureStatusVfx`.

## Ajouter une signature
1. Dans `resources/Ingredients/<id>.tres`, groupe Signature : `motif` (1 eclats, 2 coulant, 3 dansant, 4 massif), `couleur_matiere`, `hauteur_son`.
2. Champ vide : valeur derivee de la zone, de la duree et des degats. Le premier ingredient de la famille donne motif principal et matiere ; les suivants se melent aux particules.
3. Ne jamais toucher `degats_base`, `duree_base`, `zone_base` : `mixture_data_test.sh` compare a main.
4. Capturer, regarder les images extraites, puis relancer les deux tests.

## Mesures (RTX 3060, fenetre 1920x1080, rendu interne 1152x648 agrandi, sans vsync, 40 ennemis actifs)
| Scene | Moyenne | 99e centile | Images/s |
|---|---|---|---|
| Sans zone | 2,5 a 4,0 ms | 5,6 a 8,3 ms | 248 a 394 |
| 15 zones entretenues (20 avec les extinctions) | 5,1 a 5,9 ms | 11,1 a 16,6 ms | 169 a 194 |

Pics isoles : 27 ms sans zone, 52 ms avec (5 zones relancees dans la meme image).

## Connu
- Un tir touche deux fois un ennemi (`CollisionArea` et `Hurtbox`), comme sur main : degats, impact et zone sont doubles. Corriger changerait l'equilibrage.
- Sol a z -10 (branche des creatures) ou 0 : zones au-dessus du sol et sous les creatures dans les deux cas.

## Commandes
- Planches : `python tools/sprites/vfx/make_fire.py [apercu.png]`, puis import Godot `--headless --path . --import` (reecrit `project.godot` : ne pas le commiter).
- Donnees : `bash tools/tests/mixture_data_test.sh` (`reference` : recalcule les valeurs de main).
- Reseau : `bash tools/tests/mixture_net_test.sh`
- Performance : `bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf` ; ordre d'affichage : `... mixture_game.sh order <dossier>`
- Capture : `bash tools/capture/gpu_lock.sh bash tools/capture/capture.sh sortie.gif mixture=huile_enflammee target=melee [zoom=2]`
