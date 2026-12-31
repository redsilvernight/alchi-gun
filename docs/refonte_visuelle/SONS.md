# Sons du lot témoin

Fichiers : `assets/audio/sfx/<clé>.ogg`. Gains, variation de hauteur, intervalle minimal et baisse de musique : `audio_mix.gd`.
« En jeu » : niveau perçu maximal sur 100 ms (pondération K approchée), gain compris, avant atténuation par la distance.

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

Refaire : `python tools/audio/gen_refonte_sfx.py <dossier temporaire>` ; contrôler : `--check`. Origine : synthèse par script écrit par Claude, aucun échantillon tiers.
À écouter en jeu par un humain : grognement et rugissement (voix de synthèse), métal de l'impact, tirs de feu répétés, boucle avec 4 cibles en feu.

## La Cornue : sons à créer
Appelés par `boss_02.gd` dès que le fichier existe ; sinon le son de repli est joué. Gains à ajouter dans `audio_mix.gd`.

| Clé | Moment d'appel | Repli |
|---|---|---|
| `boss_cornue_intro` | image 0 de `intro` ; premier jet à 1,1 s | `boss_phase` |
| `boss_cornue_sweep` | image 0 de `spray_windup` ; jet de 0,7 à 1,7 s (0,6 à 1,6 s en phase 2) | `boss_attack_ranged` |
| `boss_cornue_peck` | bec au sol | `enemy_attack_melee` |
| `boss_cornue_lob` | image 0 de `lob` ; départ à 0,07 s | `boss_attack_ranged` |
| `boss_cornue_phase` | image 0 de `phase2` (rupture à 0,6 s) et `phase3` (à 0,5 s) | `boss_phase` |
| `boss_cornue_burst` | image 0 de `burst` ; départ à 0,07 s | `boss_attack_ranged` |
| `boss_cornue_death` | image 0 de `death` ; chute à 0,77 s | `boss_death` |
