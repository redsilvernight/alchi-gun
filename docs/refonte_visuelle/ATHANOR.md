# L'Athanor : contrat d'art

Four d'alchimiste vivant sur quatre pattes de fonte. `resources/sprite_frames/athanor.tres`, planches dans `assets/enemies/athanor/` (une ligne par direction, ordre de `FacingDirection.LABELS`).

- Image : 192 x 192 px (créature d'environ 130 x 130 px, marge pour la charge et les flammes). `texture_filter = 1` (Nearest) sur le noeud.
- Ancrage au sol, sous le centre du corps : pixel (96, 138). Avec un `AnimatedSprite2D` centré : `offset = Vector2(0, -42)`.
- Échelle conseillée : 2,6 unités par pixel, racine comprise, comme la brute.
- Noms : `<action>-<direction>`. Phase 2 et 3 : `<action>_p2-<direction>`, `<action>_p3-<direction>`.

| Action | Images | Vitesse | Durée | Boucle | Image de contact (dès 0) | p2, p3 |
|---|---|---|---|---|---|---|
| idle | 6 | 7/s | 0,86 s | oui | | oui |
| walk | 8 | 10/s | 0,80 s | oui | pattes au sol : 0 et 4 | oui |
| charge_windup | 8 | 11/s | 0,73 s | non | tremblement dès 4 | oui |
| charge | 4 | 14/s | 0,29 s | oui | toute la course | oui |
| charge_recover | 5 | 11/s | 0,45 s | non | 0 : écrasement d'arrêt | oui |
| spit_windup | 8 | 11/s | 0,73 s | non | gueule ouverte dès 5 | oui |
| spit | 6 | 14/s | 0,43 s | non | 1 : départ des braises | oui |
| hit | 3 | 14/s | 0,21 s | non | | oui |
| phase2 | 10 | 10/s | 1,0 s | non | 6 : rupture, puis `idle_p2` | |
| phase3 | 10 | 10/s | 1,0 s | non | 6 : la cheminée casse, puis `idle_p3` | |
| death | 12 | 10/s | 1,2 s | non | 6 : chute au sol | |
| intro | 14 | 10/s | 1,4 s | non | 11 : rugissement, puis `idle` | |

`intro` commence en four éteint, posé au sol : l'image 0 peut servir de décor avant le réveil.
Flash blanc, poussière, braises, fumée, flaque au sol et ombre portée restent à la charge des effets.

## Gueule, en pixels depuis l'ancrage (x à droite, y vers le bas)

| Direction | Au repos | Au contact du crachat |
|---|---|---|
| east | 35, -26 | 51, -12 |
| south-east | 26, -18 | 38, 0 |
| south | 0, -12 | 0, 8 |
| south-west | -26, -18 | -38, 0 |
| west | -35, -26 | -51, -12 |
| north-west | -26, -47 | -38, -41 |
| north | 0, -52 | 0, -50 |
| north-east | 26, -47 | 38, -41 |

De dos, la gueule est cachée par le corps : dessiner la braise derrière le sprite au départ. Est et ouest sont tournés de 18 degrés vers la caméra pour montrer la gueule ; le tir, lui, part bien à l'horizontale.

## Sources et licences
- `tools/sprites/athanor/build.sh <dossier de travail>` refait tout (environ 4 min, processeur seul) : `poses.py` (mouvements), `render.py` (modèle Blender 5.3), `pixels.py` (grille, palettes, contour), `build.py` (planches, SpriteFrames, contrôle).
- Part d'IA : modèle, poses et rampes écrits en code par Claude. Aucune image générée par un modèle, aucun asset tiers. Blender (GPL) n'impose rien sur ses rendus.

## Durée du combat
Une balle touche une seule fois (l'ancien boss de `main` la comptait deux fois) ; la vie est ajustée pour garder la durée d'origine. Mesure : vraies balles dans `game.tscn`, joueur à 300 unités qui tire sans cesse, 3 à 8 parties par ligne.

| Étage, arme | `main` | Maintenant | Écart |
|---|---|---|---|
| 1, pistolet de base | 8,2 s | 8,2 s | 0 % |
| 6, pistolet de base | 12,4 s | 11,5 s | -7 % |
| 1, Coulée de Lave seule | 33,8 s (médiane 30,1) | 28,7 s | -15 % (médiane -5 %) : une recharge vaut 9 s, le palier suivant donne +15 % |
| 6, Coulée de Lave seule | 73,9 s | 73,6 s | 0 % |

Vie : 180 sur `main`, 200 à la première version, 67 maintenant.


## État
- Fait : 12 actions, 3 phases, 8 directions, SpriteFrames, planche `captures/athanor_planche.png`, film `captures/athanor.gif`.
- En jeu : `scenes/enemies/boss_01.tscn`, base `scripts/enemies/boss_base.gd`, film `captures/athanor_jeu.gif`. Tests : `tools/tests/boss_athanor_test.gd`, `boss_athanor_net_test.sh`.
- Reste à faire : accord humain sur le modèle et le combat.
- Régénérer : `bash tools/sprites/athanor/build.sh <dossier de travail>`, puis import Godot. L'import retire de `project.godot` un greffon absent du worktree : `git restore project.godot` ensuite.
