# Rapport de la refonte visuelle

Branche locale `roadmap/refonte-visuelle`, solo et multijoueur (hôte autoritaire). Rien n'est poussé. Décisions : [JOURNAL.md](JOURNAL.md).

## Lancer le jeu
Dans la sandbox : projet « Alchi'Gun refonte ». Sinon, en PowerShell, depuis la racine de ce worktree :

```powershell
& (Get-Item "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine*\Godot_v4.7.2-stable_win64.exe").FullName --path .
```

## Ce qui a changé

### Ennemis et héros
Même corps dans toutes les actions, marches sans glissement, attaques annoncées puis frappe synchronisée. Détails : [CORPS.md](CORPS.md), [ATTAQUES.md](ATTAQUES.md).

| Avant | Après |
|---|---|
| ![brute avant](captures/brute_avant.gif) | ![brute après](captures/brute_apres.gif) |

Héros, avant et après dans le même film : ![héros](captures/heros_avant_apres.gif)

Autres attaques en jeu : `captures/attaque_*.gif`.

### Boss
| L'Athanor, avant | L'Athanor, après |
|---|---|
| ![boss 1 avant](captures/boss1_avant.gif) | ![L'Athanor](captures/athanor_jeu.gif) |

| La Cornue (pas de film « avant ») | L'Ouroboros de mercure (nouveau) |
|---|---|
| ![La Cornue](captures/cornue_jeu.gif) | ![L'Ouroboros](captures/ouroboros_jeu.gif) |

Détails : [ATHANOR.md](ATHANOR.md), [CORNUE.md](CORNUE.md), [OUROBOROS.md](OUROBOROS.md).

### Mixtures
Huit familles, une signature par ingrédient. Dégâts inchangés. Détails : [MIXTURES.md](MIXTURES.md).

| Feu, avant | Feu, après (huile enflammée) |
|---|---|
| ![feu avant](captures/feu_avant.gif) | ![feu après](captures/feu_huile_enflammee.gif) |

![toutes les mixtures](captures/mixtures_toutes.png)

### Décors et interface
![contraste](captures/decors_contraste.png)
![menus](captures/decors_menus.png)

Détails : [DECORS.md](DECORS.md).

### Sons et réseau
100 sons générés, alertes au-dessus des mixtures ([SONS.md](SONS.md)). Un joueur figé moins de 20 s n'est plus déconnecté.

## Mesures sur la version réunie
RTX 3060, fenêtre 1920 x 1080, 2026-12-31. Objectif : 60 images/s, soit 16,7 ms.

| Scène | Moyenne | 99e centile | Pire image |
|---|---|---|---|
| 40 ennemis, 17 zones, deux passages | 3,3 et 3,7 ms | 7,1 et 8,5 ms | 17,1 ms |
| 40 ennemis en attaque, deux passages | 2,9 et 3,3 ms | 6,1 et 5,6 ms | 82,6 ms, une seule fois, au premier passage |

Commande : `bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf` (ou `attacks`).

## Tests sur la version réunie
Suite complète relancée le 2026-12-31 sur `fc38549`, tests lancés en parallèle : import, export Windows, démarrage et partie sans affichage sans erreur de script ; 15 tests sur 17 en code 0. Les deux échecs, sur l'Ouroboros :
- `boss_ouroboros_test` (attraction) : vrai défaut, corrigé ensuite ; groupe vert 12 fois sur 12.
- `boss_ouroboros_net_test` : le client a manqué une pose brève de l'entrée. Vert 3 fois sur 3 lancé seul ; attribué à la charge, sans preuve formelle.

## Sous le niveau visé
- Héros : en marchant, l'arme disparaît dès le départ de la balle ; visée vers le haut et le bas peu lisible.
- Ouroboros : les deux têtes se chevauchent environ 1 s pendant une morsure croisée ; balles sans retour visuel quand elles traversent la tête, noyau à nu ; étreinte évitable près d'un mur ; un robot qui esquive finit sans être touché.
- Décors : un seul motif de sol par étage, police par défaut de Godot.
- Sol : scintillement encore possible pour un joueur mort qui regarde les autres, et pendant les secousses.
- Ouroboros attiré par une mixture : l'effet rate encore 2 fois sur 90, le temps d'un demi-tour.
- Écorce brûlante et coulée de lave : tirs presque identiques. Une image d'éclat (0,055 s) couvre encore la cible.
- Familles sonores proches : feu et explosif, électrique et feu, explosif et attraction, poison et rebond.
- Une image longue de 83 ms, vue une fois à la première vague d'attaques.
- Esquive : un pas de côté 0,25 s après l'annonce reste touché par swarm, shard, erratic et swift.
- Film du bomber : explosion jamais filmée (il s'éloigne), ancienne capture gardée avec une tache cyan.
- `player.gd` et `boss_03.gd` dépassent la longueur conseillée.

## Non vérifié
- Aucun son écouté par un humain : niveaux mesurés seulement.
- Deux vraies machines, partie à 3 ou 4 joueurs, latence, manette.
- Difficulté et plaisir de jeu. Bomber, phantom et swift ne blessaient jamais sur `main` ; ils infligent maintenant 12, 5 et 3.
- Option « Éclairage dynamique » coupée.
- Attraction de l'Ouroboros (dernière correction) : testée, sans nouvelle review. Portes : review finale sur lecture du code.

## À décider
1. Durée et difficulté des boss, après essai.
2. Un tir touche deux fois un ennemi ordinaire, comme sur `main` : garder, ou corriger et rééquilibrer (R.4).
3. « Centre Ardente » (`cendre_ardente.tres`) : corriger en « Cendre Ardente » ?
4. Renouveler ou non PixelLab.
5. Fusion dans `main` : `network_manager.gd` est aussi modifié, sans commit, dans le checkout principal. Fusion manuelle nécessaire.

## Suppressions à autoriser
Fichiers inutilisés :
- `scripts/effects/area_effect_vfx.gd`, `enemy_state_boss_melee.gd`
- `assets/enemies/boss_02_v2/`, `resources/sprite_frames/boss_02.tres`, `scenes/enemies/enemy_projectile_boss.tscn`
- `assets/player/{Idle,hit,death}` (garder `attack/`)
- `assets/tiles/dungeon_stone_metadata.json`, `assets/tiles/hub_shop_metadata.json`

Worktrees et branches des lots déjà fusionnés (`task/refonte-*`, `attaque-melee`), sauf `refonte-essai`, `refonte-visuelle` et `g1-encre`.
