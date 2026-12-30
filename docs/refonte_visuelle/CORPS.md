# Corps en marche et corps en attaque

Planche : `captures/corps_ennemis.png` (face, profil, dos ; tailles réelles x2). Jugement à l'oeil sur ces trois directions et sur les images d'attaque de face et de profil ; les diagonales ne sont pas jugées.

| Ennemi | Même corps | Images d'attaque à surveiller | Marche à refaire |
|---|---|---|---|
| melee_brute | non | rien | **faite** (`walk_v3`) |
| melee | non : bien plus large, engrenage au flanc | aiguille tenue de profil dès l'image 0 | oui |
| melee_juggernaut | non : presque deux fois plus large | rien | oui |
| melee_swarm | proche, membres noirs de dos en marche | objet blanc changeant de profil, images 2 à 5 | oui |
| range_gunner | non : bien plus massif, tête changée de dos | éclair de tir, images 3 à 5 | oui |
| range | proche de face, bulbes absents de dos en marche | éclat blanc sur presque toutes les images, image 0 comprise | oui, quadrupède |
| range_sniper | non de dos et de profil | projectile dessiné, images 2 et 4 de face | oui, quadrupède |
| erratic | proche, dos différent | rien | oui, quadrupède, essai fait |
| erratic_bomber | proche, plus gros de face et de dos | rien | oui, quadrupède |
| erratic_phantom | non : debout et haut, patte noire de dos en marche | éclat bleu de face, images 1 et 2 | oui, quadrupède |
| erratic_swift | non : bien plus haut de face et de dos | bras écartés comme un humain, images 3 à 5 | oui, quadrupède |
| charger | oui | image 0 de profil : pied déjà levé | non |
| healer | oui | main tendue dès l'image 0, halo de profil 3 à 5 | non |
| ranged_artillery | oui | rien | non |
| ranged_turret | oui | éclair, image 4 | non |
| shield | oui | arcs blancs de face, images 4 et 5 | non |
| splitter | oui (particules dans la source) | rien | non |
| boss, boss_02 | non | mains et fiole seulement en attaque | avec la refonte des boss |

À refaire : 10 ennemis, dont 6 quadrupèdes, plus les 2 boss. `range` : effacer l'éclat blanc de l'image 0 avant découpe. `melee` : décider si l'aiguille fait partie du corps.

Essai quadrupède : `captures/essai_marche_erratic.png` (première colonne = source), face, profil et dos, non branché en jeu.
