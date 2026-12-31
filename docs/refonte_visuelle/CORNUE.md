# La Cornue : contrat d'art

Alambic de verre vivant : panse remplie de vitriol, long col articulé, bec verseur de laiton, quatre pattes. Pas de tête : la vie passe par le balancement, le liquide et le col.

- Corps : `resources/sprite_frames/cornue.tres`. Liquide : `resources/sprite_frames/cornue_liquide.tres` et `assets/enemies/cornue/cornue_liquide.tres` (matériau). Bec : `assets/enemies/cornue/bec.json`.
- Image : 288 x 288 px (créature d'environ 110 x 160 px, marge pour le col et les éclats). Planches rognées : chaque `AtlasTexture` porte sa marge, la taille et l'ancrage ne changent jamais. `texture_filter = 1` (Nearest).
- Ancrage au sol, sous le centre du corps : pixel (144, 212). `AnimatedSprite2D` centré : `offset = Vector2(0, -68)`.
- Échelle conseillée : 2,6 unités par pixel, comme L'Athanor. Pieds : 66 x 28 px autour de l'ancrage ; panse : 62 px de large, centre à (0, -44).
- Noms : `<action>-<direction>`, `<action>_p2-<direction>` (verre fissuré), `<action>_p3-<direction>` (éclats). Huit directions rendues, sans miroir : la lumière reste en haut à gauche et le balayage garde son sens, pour environ 6 min de calcul.

| Action | Images | Vitesse | Durée | Boucle | Image de contact (dès 0) | Phases |
|---|---|---|---|---|---|---|
| idle | 8 | 8/s | 1,0 s | oui | | 1, 2, 3 |
| walk | 8 | 10/s | 0,80 s | oui | les pattes se lèvent l'une après l'autre | 1, 2, 3 |
| spray_windup | 6 | 12/s | 0,50 s | non | annonce : une boule remonte le col, au bec à 5 | 1, 2 |
| spray | 10 | 10/s | 1,0 s | non | jet de 0 à 9, balayage ci-dessous | 1, 2 |
| spray_recover | 4 | 12/s | 0,33 s | non | | 1, 2 |
| slam_windup | 7 | 12/s | 0,58 s | non | tremblement dès 4 | 1, 2 |
| slam | 6 | 14/s | 0,43 s | non | 1 : bec au sol (1 et 2) | 1, 2 |
| lob_windup | 6 | 12/s | 0,50 s | non | la panse se tasse et tremble | 1, 2 |
| lob | 6 | 14/s | 0,43 s | non | 1 : départ des gouttes | 1, 2 |
| hit | 3 | 14/s | 0,21 s | non | | 1, 2, 3 |
| phase2 | 10 | 10/s | 1,0 s | non | 6 : le verre se fend, puis `idle_p2` | |
| phase3 | 12 | 10/s | 1,2 s | non | 6 : la panse éclate, puis `idle_p3` | |
| burst_windup | 6 | 12/s | 0,50 s | non | les éclats se serrent | 3 |
| burst | 6 | 14/s | 0,43 s | non | 1 : départ ; dès 3 les éclats sont partis | 3 |
| regroup | 8 | 12/s | 0,67 s | non | 5 : éclats revenus, puis `idle_p3` | 3 |
| death | 14 | 10/s | 1,4 s | non | 9 : le cadre touche le sol | |
| intro | 14 | 10/s | 1,4 s | non | 11 : premier jet, puis `idle` | |

Entre `burst` et `regroup`, la dernière image de `burst` (noyau nu) peut être tenue le temps voulu.
Le jet dessiné ne fait qu'une vingtaine de pixels : la suite du jet, flaques, gouttes, éclats lancés, flash, poussière et ombre portée restent à la charge des effets.

## Liquide

Un `AnimatedSprite2D` enfant de `Sprite2D`, même `offset`, `sprite_frames = cornue_liquide.tres`, `material = cornue_liquide.tres`. Ses planches portent des seuils, pas des couleurs : sans le matériau, elles s'affichent faux.

- À chaque `frame_changed` et `animation_changed` du corps : si le calque possède l'animation, copier `animation` puis `frame` et l'afficher ; sinon le cacher. Seules les phases 1 et 2, `phase2`, `phase3` et `intro` en ont un.
- `niveau` va de 0 (vide) à 1 (plein) en continu : `material.set_shader_parameter("niveau", v)`. Pour des paliers : 1, 0,75, 0,5, 0,25, 0. La surface reste horizontale et ballotte d'elle-même.
- Conseil : `niveau = vie / vie_max` ; `intro` : 0 jusqu'à l'image 1, puis montée régulière jusqu'à 1 à l'image 8.
- `flash`, `tint`, `stretch`, `recoil` et `feet` sont ceux de `sprite_motion.gdshader` : les recopier depuis le matériau du corps pour que le calque suive un coup reçu.
- Phase 3 et mort : le noyau et sa vidange sont dessinés dans le corps.

## Bec, en pixels depuis l'ancrage (x à droite, y vers le bas)

`bec.json` donne toutes les images : `bec[action][direction][image] = [x, y]`, action avec son suffixe de phase. Extrait :

| Direction | idle 0 | spray 0 | spray 5 | spray 9 | slam 1 | lob 1 |
|---|---|---|---|---|---|---|
| east | 58, -110 | 60, -135 | 90, -91 | 58, -58 | 98, -4 | 24, -174 |
| south-east | 44, -88 | 94, -100 | 53, -59 | -10, -47 | 69, 33 | 17, -165 |
| south | 4, -77 | 73, -63 | -15, -50 | -72, -65 | 0, 49 | 0, -161 |
| south-west | -38, -84 | 9, -44 | -74, -70 | -91, -102 | -69, 33 | -17, -165 |
| west | -58, -106 | -60, -56 | -90, -107 | -58, -136 | -98, -4 | -24, -174 |
| north-west | -44, -128 | -94, -90 | -53, -139 | 10, -147 | -69, -42 | -17, -183 |
| north | -4, -139 | -73, -128 | 15, -148 | 72, -128 | 0, -58 | 0, -187 |
| north-east | 38, -132 | -9, -146 | 74, -128 | 91, -92 | 69, -42 | 17, -183 |

Angle du jet par image de `spray`, à ajouter à l'angle visé (degrés, sens horaire à l'écran) : -55, -52, -42, -28, -10, 10, 28, 42, 52, 55. Pour balayer dans l'autre sens, jouer `spray` à l'envers (`play_backwards`) ; `spray_windup` et `spray_recover` ne finissent alors pas du bon côté, à couper.
`slam 1` est aussi le centre de la zone frappée. Vers le nord, le bec est caché par la panse : montrer la zone au sol.

## Sources et licences
- `tools/sprites/cornue/build.sh <dossier de travail>` refait tout (environ 10 min, processeur seul) : `cornue_poses.py` (mouvements), `cornue_render.py` (modèle Blender 5.3), `cornue_pixels.py` (grille, palettes, seuils de liquide), `build.py` (planches, SpriteFrames, contrôle). Volumes et caméra repris de `tools/sprites/athanor/`.
- `build.py` refuse : bord touché, demi-transparence, couleur hors palette, corps en plusieurs morceaux tant que le verre existe, morceau de moins de 12 px, trou de moins de 4 px, pieds déplacés de plus de 2 px dans une action plantée, niveaux de liquide non croissants.
- Part d'IA : modèle, poses et rampes écrits en code par Claude. Les concepts (FLUX.2 local) n'ont servi que de référence de forme. Aucun asset tiers.

## Combat

`scenes/enemies/boss_02.tscn`, `scripts/enemies/boss_02.gd` (base commune `boss_base.gd`). Elle tourne autour de la cible et arrose, là où L'Athanor charge. Étage 6 et plus (`bosses.tres`).

| Attaque | Phase | Annonce | Dégâts | Réponse |
|---|---|---|---|---|
| Arrosage : secteur de 124°, de 125 à 490 unités, refermé par le jet en 1 s, laisse 3 ou 4 flaques annoncées 0,40 s | 1, 2 (deux sens) | 0,70 puis 0,60 s | 10, flaque 6 | sortir, passer derrière le jet, se coller aux pattes |
| Coup de bec : bond de 460 unités au plus, cercle de 105 ; sur une cible collée au corps, couloir du corps au bec, sans bond | 1, 2 | 0,75 puis 0,65 s | 12 | quitter le cercle, frapper pendant que le bec est au sol |
| Gouttes en cloche : une par joueur, 6 au moins, cercle de 64 | 2 | 0,62 à 0,82 s | 8 | marcher entre les cercles |
| Fuites : traînée derrière elle quand elle marche | 2, 3 | 0,40 s | 6 | ne pas la suivre |
| Rafale : 10 couloirs, le premier sur la cible | 3 | 0,57 s, puis 0,30 s de vol | 8 | se placer entre deux couloirs, puis 1,9 s de noyau nu |

- Traversable pendant toute attaque et toute récupération. Zones visées dans les huit directions des images ; l'autre sens du balayage est le miroir (`flip_h`) de la direction opposée, la lumière change donc de côté le temps de l'attaque.
- Secteur : `SweepZone`, recréé depuis `action` et `_action_time` (client tardif compris). Autres zones : `GroundZone`, acide par `set_acid`. Rouge : à venir ; vert : acide actif.
- Avant / après : vie 220 / 95 (voir durée) ; contact 10 / aucun ; projectile 8 (3 puis 5 d'un coup) / jet 10, bec 12, goutte et éclat 8, flaque 6 ; vitesse 100 / 150.

## Durée du combat
Une balle touche une seule fois (l'ancien boss de `main` la comptait deux fois) ; la vie est ajustée pour garder la durée d'origine. Mesure : vraies balles dans `game.tscn`, joueur à 300 unités qui tire sans cesse, 3 à 8 parties par ligne.

| Étage, arme | `main` | Maintenant | Écart |
|---|---|---|---|
| 1, pistolet de base | 10,8 s | 11,8 s | +9 % |
| 6, pistolet de base | 15,6 s | 15,8 s | +1 % |
| 1, Coulée de Lave seule | 51,2 s | 59,5 s | +16 % (La Cornue n’apparaît qu’à partir de l’étage 6) |
| 6, Coulée de Lave seule | 98,1 s | 90,3 s | -8 % |

## État
- Fait : 17 actions, 30 variantes, 8 directions, planche `captures/cornue_planche.png`, film `captures/cornue.gif`, comparaison `captures/cornue_taille_jeu.png`.
- En jeu : film `captures/cornue_jeu.gif`. Tests : `tools/tests/boss_cornue_test.sh`, `boss_cornue_net_test.sh`.
- Reste à faire : sons `boss_cornue_*` (voir `SONS.md`), accord humain sur le modèle et le combat.
