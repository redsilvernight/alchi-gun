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

## Combat

`scenes/enemies/boss_03.tscn`, `scripts/enemies/boss_03.gd` (attaques), `ouroboros_pilot.gd` (choix des trajectoires, serveur seulement), `ouroboros_path.gd` (trace), `ouroboros_body.gd` (un serpent), `ouroboros_piece.gd` (une pièce). Étage 11 et plus (`bosses.tres`). 12 tonneaux, puis deux fois 6, puis 12.

| Attaque | Phase | Annonce | Dégâts | Réponse |
|---|---|---|---|---|
| Étreinte : l'anneau s'enroule en 1,4 s environ (sans danger), puis se resserre de 265 à 181 unités | 1, 3 | 1,6 puis 1,45 s, disque de 148 | 14 | sortir entre la gueule et la queue |
| Morsure : couloir de 72 de large de chaque côté, du crâne à la gueule | 1, 2, 3 (deux de suite) | 0,72 puis 0,62 s | 12 | pas de côté |
| Morsures croisées : une par serpent, la seconde 0,35 s après | 2 | 0,72 s chacune | 12 | quitter le croisement |
| Crachat : 3, 4 puis 5 flaques de 70, une par joueur, posées 3 s | 1, 2, 3 | 0,70 s | 6 | marcher entre les flaques |
| Traînée : flaque de 34 derrière la queue, 1,2 s | 3 | 0,40 s | 6 | ne pas suivre la queue |
| Noyau à nu après chaque attaque, 2 s | 3 | cercle doré | aucun | tirer dessus : dégâts doublés ; les balles traversent les pièces à moins de 320 unités |

- Phases à 66 % et 33 %. Entrée 2,45 s : flaque, sortie pièce par pièce, anneau fermé. Mort : tonneaux de la queue à la tête, puis la tête ; aucune zone dès la première image.
- Corps traversable partout, sauf pendant le resserrement : il fait mur, mais rien ne bloque entre le crâne et la queue. L'ouverture donne toujours sur la salle. Joueur dans un coin : l'étreinte est refusée, une autre attaque part.
- Une morsure ou une flaque qui ne laisserait aucun point libre à portée d'un joueur visé n'est pas lancée (`_leaves_way_out`).
- La salle est figée à l'apparition. Une trace ne quitte jamais son aire : à chaque pas, un virage serré (rayon 110) doit y tenir en entier, à gauche ou à droite, et sert de secours. Une morsure peut finir plus près d'un mur : l'élan suivant recule d'abord sur la trace.
- Phase 2 : chaque serpent garde sa moitié de salle et n'en sort que le temps d'une morsure. Avant de cracher, la tête se tourne vers la cible (action `aim`).
- Le bord des zones est répété au-dessus du corps (`GroundZone.show_contour`).
- Le corps seul ne blesse jamais. Zones : `GroundZone`, argent par `set_mercury` ; `set_ratio(1.0)` donne le disque de l'étreinte, rond à l'écran comme l'anneau.
- Une seule `Hurtbox` pour tout le corps : une balle, une touche. Chaque pièce est dans le groupe `Enemies` pour que les zones des mixtures l'atteignent ; plusieurs pièces touchées dans la même image comptent pour un seul coup.
- Réseau : aucune position envoyée en continu. À chaque élan, le serveur envoie tête, direction, but, longueur et durée ; chacun refait la même trace. Trace complète envoyée à l'arrivée d'un client, à la scission et à la réunion.

| Son | Repli actuel |
|---|---|
| `boss_ouroboros_intro` | `boss_cornue_intro` |
| `boss_ouroboros_constrict` | `boss_athanor_charge` |
| `boss_ouroboros_bite` (morsure et fermeture de l'anneau) | `boss_cornue_peck` |
| `boss_ouroboros_spit` | `boss_cornue_lob` |
| `boss_ouroboros_split` | `boss_cornue_burst` |
| `boss_ouroboros_phase` | `boss_athanor_phase` |
| `boss_ouroboros_death` | `boss_cornue_death` |

## Durée du combat
Vraies balles d'eau du pistolet de base, sans interface, tir continu, 5 parties par ligne, même script pour les trois boss. Vie 95, comme La Cornue.

| Boss, étage | Durée |
|---|---|
| L'Athanor, 11 | 13,5 s |
| La Cornue, 11 | 19,4 s |
| L'Ouroboros, 11 | 19,4 s (18,4 à 20,9), noyau visé quand il est à nu |

Dans `game.tscn`, étage 11, 4 tirs par seconde, 36 parties (angles, murs, immobile, esquive, au hasard) : 23 à 32 s, toutes finies.

Coût (mesuré avant les contours de zones), 2 serpents et 10 zones : 0,43 ms de script par image ; image complète en fenêtre 1,47 ms (médiane), contre 0,88 ms sans boss.

## État
- Fait : 1244 images, planche `captures/ouroboros_planche.png`, film assemblé `captures/ouroboros_anim.gif`, comparaison `captures/ouroboros_taille_jeu.png` (images assemblées hors du jeu).
- En jeu : film `captures/ouroboros_jeu.gif`. Tests : `tools/tests/boss_ouroboros_test.sh`, `boss_ouroboros_net_test.sh`.
- Reste à faire : sons propres `boss_ouroboros_*`, accord humain sur le modèle et le combat.
