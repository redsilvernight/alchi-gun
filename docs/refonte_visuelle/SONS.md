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
| `fire_mixture_feu` | 0,30 s | -4,4 | -15,2 | tir de la mixture de feu, à la place de `fire_mixture` | comme `fire_mixture` |
| `impact_feu` | 0,36 s | -4,9 | -16,3 | impact direct sans zone, à la place de `impact_mixture` | `play_sfx_at` |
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

- Sans boucle de statut : Soin (0,8 s), Rebond et Attraction. Zones de glace, poison, électrique, explosif et feu : sons existants, conservés. Le feu garde un seul fichier par clé.
- Un impact avec zone joue `impact_mixture` puis le son de zone, comme avant ; `impact_<famille>` ne sert que sans zone.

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
| `enemy_charger_dash` | 0,63 s | -3,6 | -14,0 | départ de la ruée ; `enemy_attack_melee` |
| `enemy_charger_crash` | 0,83 s | -5,3 | -13,5 | choc au mur ; `enemy_brute_slam` |
| `enemy_parry` | 0,45 s | -3,4 | -14,5 | `hit_enemy` accéléré ; 3 variantes |
| `enemy_heal_channel` | 0,81 s | -1,7 | -14,0 | début du flux ; muet avant |
| `enemy_heal_bloom` | 0,55 s | -4,9 | -15,5 | soin reçu ; `pickup_ingredient` |
| `enemy_split` | 0,55 s | -3,7 | -14,0 | gonflement avant scission ; muet avant |
| `enemy_mine_arm` | 0,12 s | -2,1 | -13,9 | chaque clignotement ; `ui_toggle` |

Conservés : tirs du sniper, du gunner, de la turret et de l'artilleur, déjà propres à chacun. Encore sur `enemy_attack_melee` : melee, swarm, shield, splitter, shard, erratic, phantom (bond). Élan du charger et visée de la turret et de `ranged` : muets.

## Mixage

- Variantes : `<clé>_2.ogg` et `<clé>_3.ogg` à côté de `<clé>.ogg`, tirées au hasard par `AudioManager`, sans déclaration.
- Bus : `enemy_*` et `boss_*` sur `Alerts` ; `fire_mixture*`, `status_*` et `impact_*` (sauf `impact_water`) sur `Mixtures`, compressé tant que `Alerts` sonne. Les deux passent par `SFX`, donc par le réglage du joueur. Limiteur à -1 dB sur `Master`.
- Voix : 24 en 2D ; 8 pour les mixtures, 8 boucles de statut en tout, 4 par clé. Seule une alerte peut couper une alerte.
- Mesuré par `audio_mix_test.sh` (moteur sans affichage, sons de 15 zones, 2 tirs par seconde, une alerte toutes les 0,1 s) : mixtures à -22,5 dB seules, -29,8 dB sous les alertes ; alertes à -22,9 dB ; crête générale -4,2 dB.

## Écoute

`captures/sons_apercu.ogg` (1 min 33) : gains du jeu ; boucles de statut et `impact_area_attraction_pull` relevées de 12 dB pour être jugées. `x3` : les trois variantes de suite.

| Instant | Groupe | Sons dans l'ordre |
|---|---|---|
| 0:00 | Feu | 0:00.5 `fire_mixture_feu`, 0:01.1 `impact_feu`, 0:01.8 `impact_area_feu`, 0:02.7 `status_feu_loop` |
| 0:06 | Glace | 0:06.3 `fire_mixture_glace` x3, 0:08.2 `impact_glace` x3, 0:10.5 `impact_area_glace`, 0:11.6 `status_glace_loop` |
| 0:15 | Poison | 0:15.2 `fire_mixture_poison` x3, 0:17.1 `impact_poison` x3, 0:19.6 `impact_area_poison`, 0:20.8 `status_poison_loop` |
| 0:24 | Electrique | 0:24.4 `fire_mixture_electrique` x3, 0:26.0 `impact_electrique` x3, 0:28.1 `impact_area_electrique`, 0:28.7 `status_electrique_loop` |
| 0:32 | Explosif | 0:32.3 `fire_mixture_explosif` x3, 0:34.5 `impact_explosif` x3, 0:37.3 `impact_area_explosif`, 0:38.5 `status_explosif_loop` |
| 0:42 | Soin | 0:42.1 `fire_mixture_soin` x3, 0:44.2 `impact_soin` x3 |
| 0:48 | Rebond | 0:48.4 `fire_mixture_rebond` x3, 0:50.3 `impact_rebond` x3 |
| 0:53 | Attraction | 0:53.1 `fire_mixture_attraction` x3, 0:55.2 `impact_attraction` x3, 0:57.4 `impact_area_attraction`, 0:58.9 `impact_area_attraction_pull` |
| 1:01 | La Cornue | 1:01.0 `boss_cornue_intro`, 1:03.3 `boss_cornue_sweep`, 1:05.5 `boss_cornue_peck`, 1:06.6 `boss_cornue_lob`, 1:07.7 `boss_cornue_phase`, 1:09.6 `boss_cornue_burst`, 1:10.9 `boss_cornue_death` |
| 1:14 | Ennemis | 1:14.6 `enemy_sniper_aim`, 1:15.7 `enemy_gunner_aim`, 1:16.4 `enemy_shell_fall`, 1:17.6 `enemy_bomber_swell`, 1:18.7 `enemy_blast` x3, 1:22.0 `enemy_phantom_fade`, 1:23.0 `enemy_swift_leap` x2, 1:24.2 `enemy_charger_dash`, 1:25.1 `enemy_charger_crash`, 1:26.3 `enemy_parry` x3, 1:28.5 `enemy_heal_channel`, 1:29.6 `enemy_heal_bloom`, 1:30.5 `enemy_split`, 1:31.3 `enemy_mine_arm` |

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
