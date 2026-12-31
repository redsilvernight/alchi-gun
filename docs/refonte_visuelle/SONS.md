# Sons de la refonte

Fichiers : `assets/audio/sfx/<clé>.ogg`. Gains, variation de hauteur, intervalle minimal et baisse de musique : `audio_mix.gd`.
« En jeu » : niveau perçu maximal sur 100 ms (pondération K approchée), gain compris, avant atténuation par la distance.

## Lot témoin

| Clé | Durée | Crête | En jeu | Moment d'appel | Appel |
|---|---|---|---|---|---|
| `enemy_brute_windup` | 0,70 s | -9,1 | -16,9 | début de l'élan (`windup` = 0,72 s) | `play_sfx_at` |
| `enemy_brute_slam` | 0,75 s | -7,6 | -14,5 | contact au sol, à la place de `enemy_attack_melee` | `play_sfx_at` |
| `creature_shatter` | 0,40 s | -5,0 | -18,2 | le corps se brise | `play_sfx_at` |
| `boss_athanor_intro` | 1,95 s | -6,4 | -11,6 | image 0 de `intro` ; rugissement à 1,1 s = image 11 | `play_sfx` |
| `boss_athanor_charge` | 1,10 s | -6,1 | -13,8 | image 0 de `charge_windup` ; départ à 0,73 s | `play_sfx_at` |
| `boss_athanor_impact` | 0,95 s | -4,5 | -12,6 | choc contre le mur, image 0 de `charge_recover` | `play_sfx_at` |
| `boss_athanor_spit` | 0,55 s | -6,3 | -14,4 | image 1 de `spit`, à la place de `boss_attack_ranged` | `play_sfx_at` |
| `boss_athanor_phase` | 1,35 s | -7,3 | -11,5 | image 0 de `phase2` et `phase3` ; rupture à 0,6 s = image 6 | `play_sfx`, à la place de `boss_phase` |
| `boss_athanor_death` | 2,30 s | -7,9 | -11,4 | image 0 de `death` ; chute à 0,6 s = image 6 | `play_sfx`, à la place de `boss_death` |
| `fire_mixture_feu`, 3 variantes | 0,33 s | -1,6 | -15,2 | tir de la mixture de feu, à la place de `fire_mixture` | comme `fire_mixture` |
| `impact_feu`, 3 variantes | 0,39 s | -2,3 | -16,2 | impact, avec ou sans zone, à la place de `impact_mixture` | `play_sfx_at` |
| `status_feu_loop` | 2,40 s, boucle | -11,1 | -33,3 | tant que la cible brûle | `attach_loop` |

- `status_feu_loop` ne s'arrête jamais seul : ne pas le jouer avec `play_sfx_at`. `var p := AudioManager.attach_loop("status_feu_loop", cible)`, puis `if is_instance_valid(p): p.queue_free()` à la fin du statut. Renvoie `null` au-delà de 4 voix.
- Conservés : `impact_area_feu` (-19,5) et `impact_area_feu_loop` (-31,1), même matière et mêmes niveaux.

Repères, inchangés : `enemy_attack_melee` -15,9 ; `boss_phase` -11,5 ; `boss_attack_ranged` -14,8 ; `fire_mixture` -15,6 (crête 0,0) ; `impact_mixture` -16,6 ; `impact_area_explosif` -17,3.

## Mixtures

Clés remplies dans `resources/vfx/<famille>.tres`. Tir et impact : 3 variantes ; un seul niveau par variante, à 1,5 dB près.

| Clé | Durée | Crête | En jeu | Matière et rythme |
|---|---|---|---|---|
| `fire_mixture_glace` | 0,33 s | -2,8 | -15,2 | cristal sec, craquements |
| `impact_glace` | 0,48 s | -2,4 | -16,3 | idem |
| `status_glace_loop` | 2,40 s | -3,6 | -33,2 | boucle de statut |
| `fire_mixture_poison` | 0,35 s | -4,3 | -15,0 | bulles qui montent, crachat épais |
| `impact_poison` | 0,53 s | -4,0 | -16,4 | idem |
| `status_poison_loop` | 2,40 s | -12,2 | -33,3 | boucle de statut |
| `fire_mixture_electrique` | 0,25 s | -1,5 | -15,0 | claquements par à-coups, arc |
| `impact_electrique` | 0,39 s | -1,1 | -16,6 | idem |
| `status_electrique_loop` | 2,40 s | -4,7 | -33,1 | boucle de statut |
| `fire_mixture_explosif` | 0,43 s | -6,9 | -14,9 | souffle grave, mèche |
| `impact_explosif` | 0,63 s | -6,2 | -16,4 | idem |
| `status_explosif_loop` | 2,40 s | -12,6 | -33,3 | boucle de statut |
| `fire_mixture_soin` | 0,40 s | -4,5 | -15,0 | tintement chaud, tierce et quinte |
| `impact_soin` | 0,81 s | -4,9 | -16,4 | idem |
| `fire_mixture_rebond` | 0,35 s | -5,9 | -15,0 | ressort dont la hauteur oscille |
| `impact_rebond` | 0,33 s | -5,5 | -16,4 | idem |
| `fire_mixture_attraction` | 0,39 s | -4,4 | -14,9 | aspiration grave inversée, coupée net |
| `impact_attraction` | 0,45 s | -5,7 | -16,5 | idem |
| `impact_area_attraction` | 1,18 s | -5,5 | -19,0 | zone, à l'apparition |
| `impact_area_attraction_pull` | 0,93 s | -2,2 | -31,0 | zone, toutes les 1,2 s |

- Sans boucle de statut : Soin (0,8 s), Rebond et Attraction. Zones de glace, poison, électrique, explosif et feu : sons existants, conservés.
- Un impact joue `impact_<famille>`, puis le son de zone s'il y a une zone. `impact_mixture` ne reste que pour un style sans son.

## La Cornue

Fichiers et clés seuls : `boss_02.gd` (branche `task/refonte-cornue`) les joue s'ils existent. Verre, liquide, laiton.

| Clé | Durée | Crête | En jeu | Calage |
|---|---|---|---|---|
| `boss_cornue_intro` | 2,03 s | -4,9 | -12,0 | remplissage, jet à 1,1 s |
| `boss_cornue_sweep` | 1,87 s | -4,9 | -14,0 | début de l'élan ; jet à 0,7 s (0,6 s en phase 2 : 0,1 s de retard) |
| `boss_cornue_peck` | 0,78 s | -4,3 | -14,0 | contact du bec |
| `boss_cornue_lob` | 0,78 s | -5,9 | -13,9 | image du crachat, 6 gouttes |
| `boss_cornue_phase` | 1,63 s | -4,8 | -12,0 | le verre cède à 0,55 s, entre 0,6 et 0,5 s |
| `boss_cornue_burst` | 0,98 s | -5,0 | -14,0 | éclats à 0,07 s |
| `boss_cornue_death` | 2,53 s | -6,3 | -12,0 | effondrement à 0,77 s, puis le liquide se vide |

## L'Ouroboros

Joués par `boss_03.gd` avec `play_sfx_at`. Mercure qui glisse, cercles de laiton qui tintent un à un, coups graves.

| Clé | Durée | Crête | En jeu | Calage |
|---|---|---|---|---|
| `boss_ouroboros_intro` | 2,78 s | -4,9 | -12,0 | sortie de la flaque, un cercle par pièce ; cri à 2,1 s |
| `boss_ouroboros_constrict` | 1,69 s | -4,6 | -14,1 | début du resserrement ; fermeture à 1,6 s, accéléré pour 1,45 s en phase 3 |
| `boss_ouroboros_bite` | 1,33 s | -5,4 | -14,0 | gueule qui s'ouvre (-20 à -16) ; mâchoire à 0,72 s, accéléré pour 0,62 s en phase 3 ; une voix par gueule |
| `boss_ouroboros_spit` | 1,28 s | -4,1 | -14,1 | départ du jet ; flaques à 0,7 s |
| `boss_ouroboros_split` | 1,58 s | -5,3 | -12,0 | les cercles cèdent ; coupure à 0,6 s |
| `boss_ouroboros_phase` | 2,13 s | -6,0 | -12,0 | réunion ; la carapace éclate à 1,1 s |
| `boss_ouroboros_death` | 2,98 s | -6,2 | -12,0 | une pièce toutes les 75 ms ; tête à 1,2 s, puis un cercle finit de tourner |

- La fermeture de l'anneau joue `boss_ouroboros_bite` à partir de 0,72 s : la mâchoire seule.
- Tous sauf la mort sont coupés quand les zones le sont : changement de phase, mort, boss retiré.
- Écart de timbre le plus faible (480 premières ms) : 7,1 dB avec L'Athanor, 10,4 dB avec La Cornue ; 8,9 dB entre ces deux-là.

## Ennemis

| Clé | Durée | Crête | En jeu | Appel, son remplacé |
|---|---|---|---|---|
| `enemy_sniper_aim` | 0,81 s | -5,9 | -14,0 | `aim_sfx` ; cran à 0,5 s quand la ligne se fige ; muet avant |
| `enemy_gunner_aim` | 0,40 s | -1,6 | -13,8 | `aim_sfx`, une fois avant la rafale ; muet avant |
| `enemy_shell_fall` | 0,85 s | -6,8 | -14,0 | 0,8 s avant la chute de l'obus ; muet avant |
| `enemy_bomber_swell` | 0,89 s | -3,1 | -14,0 | `windup_sfx` ; muet avant |
| `enemy_blast` | 0,78 s | -6,7 | -13,5 | obus, bomber, mine ; `impact_area_explosif` ; 3 variantes |
| `enemy_phantom_fade` | 0,69 s | -5,7 | -14,0 | `windup_sfx`, retour à 0,45 s ; muet avant |
| `enemy_swift_leap` | 0,31 s | -4,0 | -14,0 | `lunge_sfx` ; `enemy_attack_melee` ; 2 variantes |
| `enemy_ranged_aim` | 0,45 s | -1,8 | -14,4 | `aim_sfx` ; claquement à 0,3 s quand la ligne se fige ; muet avant |
| `enemy_turret_aim` | 0,43 s | -4,4 | -14,0 | `aim_sfx`, une fois avant la rafale ; muet avant |
| `enemy_charger_windup` | 0,63 s | -2,6 | -14,1 | début de l'élan (0,6 s), coupé si la charge est annulée ; muet avant |
| `enemy_charger_dash` | 0,63 s | -3,6 | -14,0 | départ de la ruée ; `enemy_attack_melee` |
| `enemy_charger_crash` | 0,83 s | -5,3 | -13,5 | choc au mur ; `enemy_brute_slam` |
| `enemy_parry` | 0,45 s | -3,4 | -14,5 | `hit_enemy` accéléré ; 3 variantes |
| `enemy_heal_channel` | 0,81 s | -1,7 | -14,0 | début du flux ; muet avant |
| `enemy_heal_bloom` | 0,55 s | -4,9 | -15,5 | soin reçu ; `pickup_ingredient` |
| `enemy_split` | 0,55 s | -3,7 | -14,0 | gonflement avant scission ; muet avant |
| `enemy_mine_arm` | 0,12 s | -2,1 | -13,9 | chaque clignotement ; `ui_toggle` |

Conservés : tirs du sniper, du gunner, de la turret et de l'artilleur, déjà propres à chacun. Encore sur `enemy_attack_melee` : melee, swarm, shield, splitter, shard, erratic, phantom (bond).

## Mixage

- Variantes : `<clé>_2.ogg` et `<clé>_3.ogg` à côté de `<clé>.ogg`, tirées au hasard par `AudioManager`, sans déclaration.
- Bus : `enemy_*` et `boss_*` sur `Alerts` ; `fire_mixture*`, `status_*` et `impact_*` (sauf `impact_water`) sur `Mixtures`, compressé tant que `Alerts` sonne. Les deux passent par `SFX`, donc par le réglage du joueur. Limiteur à -1 dB sur `Master`.
- Voix : 24 en 2D ; 8 pour les mixtures, 8 boucles de statut en tout, 4 par clé. Seule une alerte peut couper une alerte.
- Mesuré par `audio_mix_test.sh` (moteur sans affichage, sons de 15 zones, 2 tirs par seconde, une alerte toutes les 0,1 s) : mixtures à -22,5 dB seules, -29,8 dB sous les alertes ; alertes à -22,9 dB ; crête générale -4,2 dB.

## Écoute

`captures/sons_apercu.ogg` (1 min 55) : gains du jeu ; boucles de statut et `impact_area_attraction_pull` relevées de 12 dB pour être jugées. `x3` : les trois variantes de suite.

| Instant | Groupe | Sons dans l'ordre |
|---|---|---|
| 0:00 | Feu | 0:00.5 `fire_mixture_feu` x3, 0:02.4 `impact_feu` x3, 0:04.5 `impact_area_feu`, 0:05.4 `status_feu_loop` |
| 0:08 | Glace | 0:09.0 `fire_mixture_glace` x3, 0:10.9 `impact_glace` x3, 0:13.2 `impact_area_glace`, 0:14.3 `status_glace_loop` |
| 0:17 | Poison | 0:17.9 `fire_mixture_poison` x3, 0:19.8 `impact_poison` x3, 0:22.3 `impact_area_poison`, 0:23.5 `status_poison_loop` |
| 0:27 | Electrique | 0:27.1 `fire_mixture_electrique` x3, 0:28.7 `impact_electrique` x3, 0:30.8 `impact_area_electrique`, 0:31.4 `status_electrique_loop` |
| 0:35 | Explosif | 0:35.0 `fire_mixture_explosif` x3, 0:37.2 `impact_explosif` x3, 0:40.0 `impact_area_explosif`, 0:41.2 `status_explosif_loop` |
| 0:44 | Soin | 0:44.8 `fire_mixture_soin` x3, 0:46.9 `impact_soin` x3 |
| 0:51 | Rebond | 0:51.1 `fire_mixture_rebond` x3, 0:53.0 `impact_rebond` x3 |
| 0:55 | Attraction | 0:55.8 `fire_mixture_attraction` x3, 0:57.9 `impact_attraction` x3, 1:00.1 `impact_area_attraction`, 1:01.6 `impact_area_attraction_pull` |
| 1:03 | La Cornue | 1:03.7 `boss_cornue_intro`, 1:06.1 `boss_cornue_sweep`, 1:08.2 `boss_cornue_peck`, 1:09.3 `boss_cornue_lob`, 1:10.4 `boss_cornue_phase`, 1:12.3 `boss_cornue_burst`, 1:13.6 `boss_cornue_death` |
| 1:17 | Ennemis | 1:17.3 `enemy_sniper_aim`, 1:18.4 `enemy_gunner_aim`, 1:19.1 `enemy_shell_fall`, 1:20.3 `enemy_bomber_swell`, 1:21.5 `enemy_blast` x3, 1:24.7 `enemy_phantom_fade`, 1:25.7 `enemy_swift_leap` x2, 1:26.9 `enemy_ranged_aim`, 1:27.7 `enemy_turret_aim`, 1:28.4 `enemy_charger_windup`, 1:29.3 `enemy_charger_dash`, 1:30.2 `enemy_charger_crash`, 1:31.4 `enemy_parry` x3, 1:33.6 `enemy_heal_channel`, 1:34.7 `enemy_heal_bloom`, 1:35.6 `enemy_split`, 1:36.4 `enemy_mine_arm` |
| 1:37 | L'Ouroboros | 1:37.7 `boss_ouroboros_intro`, 1:40.8 `boss_ouroboros_constrict`, 1:42.8 `boss_ouroboros_bite`, 1:44.4 `boss_ouroboros_spit`, 1:46.0 `boss_ouroboros_split`, 1:47.9 `boss_ouroboros_phase`, 1:50.3 `boss_ouroboros_death` |

## Refaire et contrôler

- Fabriquer : `python tools/audio/gen_refonte_sfx.py <dossier temporaire> [clé ...]` ; contrôler : `--check` ; piste d'écoute : `--preview <sortie.ogg>`. Une boucle neuve demande `loop=true` dans son `.import`.
- `--check` refuse : crête au-dessus de -1 dB, attaque après 20 ms, fin ou raccord audible, niveau à plus de 1,5 dB de la cible, famille à moins de 6 dB d'une autre ou plus proche d'elle que 1,3 fois l'écart entre ses propres variantes (timbre et rythme sur 480 ms).
- Moteur : `bash tools/tests/audio_mix_test.sh`. Origine : synthèse par script écrit par Claude, aucun échantillon tiers.

## À écouter par un humain

Personne n'a encore écouté ces sons ; seules des mesures existent.
1. Familles reconnues les yeux fermés, surtout électrique et feu, explosif et attraction (les plus proches).
2. Voix de synthèse : phantom, bomber, charger, scission ; grognement de la brute et rugissement de L'Athanor.
3. Fatigue : visée du sniper, bip de la mine, tirs de glace et d'électrique répétés.
4. En jeu : baisse des mixtures sous les alertes (effet de pompe ?), boucles de statut assez présentes.
5. Tir poison et rebond : 3,8 dB d'écart en moyenne simple. `--check` prouve une différence mesurée, pas que l'oreille reconnaît les familles.
6. L'Ouroboros : reconnu sans regarder face à L'Athanor (le plus proche) ; annonce de morsure assez forte sous les tirs ; cercles plus « laiton » que « clochette ».
