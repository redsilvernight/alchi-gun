# Attaques annoncées

Dégâts, portées, vitesses et vie des scènes inchangés. Seule la cadence nécessaire à l'annonce change.

| Ennemi | Avant | Maintenant |
|---|---|---|
| melee_swarm | dégât à l'entrée en contact | piqûre : élan 0,35 s, pause 0,35 s |
| melee_juggernaut | dégât à l'entrée en contact | onde au sol : élan 0,8 s, zone 104, pause 1,1 s |
| shield | dégât à l'entrée en contact | coup de bouclier : élan 0,5 s ; une parade remet la pause (1 s) à zéro, donc contre immédiat ; flanc ouvert pendant le contre |
| splitter, shard | dégât à l'entrée en contact ; scission en 0,2 s | élan 0,5 et 0,38 s ; gonfle 0,5 s, puis se scinde |
| erratic | dégât à l'entrée en contact | bond : élan 0,45 s |
| erratic_bomber | aucun dégât (signal relié à une méthode absente) | gonfle 0,8 s, explosion autour de lui, zone 100 ; il survit |
| erratic_phantom | aucun dégât (même cause) | fondu, retour en rouge, bond : élan 0,6 s |
| erratic_swift | aucun dégât (même cause) | tassement 0,42 s, bond de 125 px |
| ranged | 1 tir / 1,5 s | même cadence, visée 0,45 s comprise |
| ranged_gunner | 1 tir / 0,6 s | rafale de 3 (0,14 s) / 1,8 s, visée 0,4 s |
| ranged_turret | 1 tir / 0,45 s | rafale de 3 (0,16 s) / 1,35 s, visée 0,4 s |
| ranged_sniper | 1 tir / 2,5 s | même cadence, visée 0,8 s, ligne figée 0,3 s avant le tir |
| ranged_artillery | projectile droit / 3,2 s | même cadence ; obus en cloche, zone 84 affichée 0,8 à 1,6 s avant l'impact |
| charger | dégât au contact, à tout moment | mêmes temps ; dégât seulement dans le couloir (demi-largeur 46), arrêté au mur |
| healer | soin instantané / 3 s | même cadence, flux de 0,75 s compris ; perdu si le healer est attiré ou si la cible meurt |
| mine | explosion immédiate, cercle de 140 | armement 0,7 s, zone au sol de 140 (ellipse 0,6, comme toutes les zones) |

- Le joueur est invulnérable 1 s après un coup : une rafale ne le touche qu'une fois, gunner et turret font donc moins de dégâts par seconde qu'avant sur une cible immobile.
- Un obus déjà tiré tombe même si l'artilleur meurt : sa zone reste affichée jusqu'à l'impact.
- Images évitées par le code : éclats blancs de `range` (image 0 seule), arcs du shield (images 4 et 5), éclair de la turret (image 4).
- Images gênantes encore visibles : objet blanc de `melee_swarm` de profil, halos de `erratic_swift` au sud-ouest, lueur de la main du healer de profil. `enemy_bullet.png` est rouge orangé, proche de l'alerte.

Mesure (`mixture_game.sh attacks`, 40 ennemis de 18 sortes, 12 à 16 attaques en cours) : 5,9 et 7,5 ms par image, soit 170 et 134 images/s, contre 263 et 231 au repos ; 99e centile 12,3 ms, maximum 20,9 ms, poste chargé par d'autres processus. Tests : `enemy_attack_test.sh`, `enemy_attack_net_test.sh`.
