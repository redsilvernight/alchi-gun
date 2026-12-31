# Corps en marche et corps en attaque

Planche : `captures/corps_ennemis.png` (face, profil, dos ; tailles réelles x2). Jugement à l'oeil sur ces trois directions et sur les images d'attaque de face et de profil ; les diagonales ne sont pas jugées.

| Ennemi | Même corps | Images d'attaque à surveiller | Marche à refaire |
|---|---|---|---|
| melee_brute | non | rien | **faite** (`walk_v3`) |
| melee | oui depuis `walk_v3` | nettoyées (`attack_v3`) | **faite** (`walk_v3`) |
| melee_juggernaut | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| melee_swarm | oui depuis `walk_v3` | nettoyées (`attack_v3`) | **faite** (`walk_v3`) |
| range_gunner | oui depuis `walk_v3` | canon visible de dos, nord-est | **faite** (`walk_v3`) |
| range | oui depuis `walk_v3` | nettoyées (`attack_v3`) | **faite** (`walk_v3`) |
| range_sniper | oui depuis `walk_v3` | tube nord-est, image 2 | **faite** (`walk_v3`) |
| erratic | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| erratic_bomber | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| erratic_phantom | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| erratic_swift | oui depuis `walk_v3` | nettoyées (`attack_v3`) | **faite** (`walk_v3`) |
| charger | oui | image 0 de profil : pied déjà levé | non |
| healer | oui | nettoyées (`attack_v3`) | non |
| ranged_artillery | oui | nettoyées (`attack_v3`) | non |
| ranged_turret | oui | nettoyées (`attack_v3`) | non |
| shield | oui | nettoyées (`attack_v3`) ; bouclier tenu devant dans les huit directions (images 3 à 5 refaites au sud-ouest, à l'est et de dos) | non |
| splitter | oui (particules dans la source) | rien | non |
| boss, boss_02 | refaits | oui | `ATHANOR.md`, `CORNUE.md` |

Effets d’attaque retirés : `captures/attaques_nettoyees.png`. Planches de marche : `captures/marche_<ennemi>.png`.

Glissement : la cadence est calée sur le profil ; de face, de dos et en diagonale le pas est plus court, un léger glissement reste.


## Héros

- Un seul corps : `assets/player/hero_actions.png` (repos, mise en joue, visée, recul, mort, 8 directions), fabriqué par `python tools/sprites/gen_hero_actions.py` à partir des seuls pixels de `attack/` ; la marche garde `walk/`. Ouest, sud-ouest et nord-ouest sont le miroir de l'est.
- `HeroMotion` (dérivé de `SpriteMotion`) ajoute rebond, inclinaison, dash, recul et chute ; `HeroVfx` dessine flash, poussière, fioles et vapeur. Aucune règle de jeu.
- Tir : `attack-*` dure toujours 0,375 s et la balle part à sa fin ; `recoil-*` (0,19 s) suit sans retarder le tir suivant ; marcher l'interrompt. Recul, flash et son (-5 dB chez les coéquipiers) partent du RPC d'animation. La balle d'eau est dessinée au canon puis rejoint sa trajectoire ; sa collision ne bouge pas. Changer un sprite de visée : recopier les bouts de canon affichés par le script dans `HeroMotion.MUZZLES`.
- Mort : 1 s, le corps reste au sol là où il est tombé. La mort ne vient que de l'hôte : un client qui voit apparaître un héros demande son état, l'hôte répond par le lieu du corps. L'animation répliquée (`shown_animation`) est ignorée après la mort. L'écran de fin attend 1,6 s.
- Essai : `bash tools/tests/hero_test.sh`. Captures : `captures/heros_{marche,tir,coup,mort,avant_apres}.gif`, scénario `hero=marche|tir|coup|mort|resume`.
