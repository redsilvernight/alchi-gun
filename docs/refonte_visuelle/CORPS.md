# Corps en marche et corps en attaque

Planche : `captures/corps_ennemis.png` (face, profil, dos ; tailles réelles x2). Jugement à l'oeil sur ces trois directions et sur les images d'attaque de face et de profil ; les diagonales ne sont pas jugées.

| Ennemi | Même corps | Images d'attaque à surveiller | Marche à refaire |
|---|---|---|---|
| melee_brute | non | rien | **faite** (`walk_v3`) |
| melee | oui depuis `walk_v3` | éclat blanc de dos, images 2 à 5 | **faite** (`walk_v3`) |
| melee_juggernaut | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| melee_swarm | oui depuis `walk_v3` | objet blanc de profil est, images 2 à 5 | **faite** (`walk_v3`) |
| range_gunner | oui depuis `walk_v3` | canon visible de dos, nord-est | **faite** (`walk_v3`) |
| range | oui depuis `walk_v3` | éclats blancs : sud 1, 2, 3 et 5 ; est 1, 2 et 4 ; nord 1 à 5 | **faite** (`walk_v3`) |
| range_sniper | oui depuis `walk_v3` | tube nord-est, image 2 | **faite** (`walk_v3`) |
| erratic | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| erratic_bomber | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| erratic_phantom | oui depuis `walk_v3` | rien | **faite** (`walk_v3`) |
| erratic_swift | oui depuis `walk_v3` | halos et teinte jaune ou verte au sud-ouest, images 1 à 5 | **faite** (`walk_v3`) |
| charger | oui | image 0 de profil : pied déjà levé | non |
| healer | oui | main tendue dès l'image 0, halo de profil 3 à 5 | non |
| ranged_artillery | oui | rien | non |
| ranged_turret | oui | éclair, image 4 | non |
| shield | oui | arcs blancs de face, images 4 et 5 | non |
| splitter | oui (particules dans la source) | rien | non |
| boss, boss_02 | non | mains et fiole seulement en attaque | avec la refonte des boss |

À refaire : les 2 boss. Effets encore dessinés dans les images d’attaque : troisième colonne ; ils cachent le corps, il faut redessiner ces images. Planches : `captures/marche_<ennemi>.png`.

Glissement : la cadence est calée sur le profil ; de face, de dos et en diagonale le pas est plus court, un léger glissement reste.
