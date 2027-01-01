# Bible visuelle et contrats de la refonte

Référence validée : `Infos/refonte_pixel/melee_avant_apres.gif` (local, checkout principal). Style : pixel art PixelLab existant. L'encre est abandonnée.

## Image
- Grille nette, filtre Nearest, contour sombre 1 px, 3 à 4 tons par matière, lumière en haut à gauche. Ni flou, ni dégradé lisse, ni halo mou dessiné dans un sprite.
- Corps et décors : cuir, ardoise, olive, os, métal terne. Les couleurs vives sont réservées à l'alchimie active et aux alertes.
- Une silhouette par créature, reconnaissable en noir plein. Un seul corps par créature dans toutes ses actions.
- Densité de pixels homogène : un pixel d'effet vaut un pixel de sprite à l'écran (blocs de 2 à 4 unités monde).

## Mouvement
| Temps | Durée | Lecture |
|---|---|---|
| Élan | 0,35 à 0,8 s | recul, tassement, tremblement, teinte d'alerte sur la fin |
| Frappe | 0,08 à 0,15 s | étirement, traînée fantôme |
| Arrêt sur pose | 0,15 à 0,3 s | écrasement, poussière |
| Retour | 0,25 à 0,45 s | retour par paliers à la pose de repos |

- Dégâts décidés par le serveur, à la fin de la frappe, seulement si la cible est encore dans la zone annoncée.
- Coup reçu : recul de 6 à 10 px, flash blanc, écrasement, sans rouge (réservé à l'alerte ; seul le héros passe du blanc au rouge) ; ne coupe jamais une attaque annoncée.
- Mort : le corps de la créature elle-même se brise en morceaux de ses propres pixels. Pas d'image d'un autre corps.
- Apparition : montée étirée depuis le sol, poussière, tassement.

## Familles de mixture
| Type | Forme propre | Couleurs | Mouvement |
|---|---|---|---|
| Feu | langues dentelées | orange, jaune, braise | monte, vacille |
| Glace | cristaux anguleux | cyan, blanc | pousse, se fige, éclate |
| Poison | bulles et flaque | vert acide, olive | gonfle, crève, coule |
| Électrique | segments brisés | jaune pâle, bleu | saute par à-coups |
| Soin | fleurs, feuilles et gouttes | rose, blanc, vert tendre | monte ; anneau qui se referme sur le lanceur |
| Explosif | éclats et anneau | blanc, orange, fumée | onde sèche, retombée |
| Rebond | arcs et ressorts | turquoise | comprime, détend |
| Attraction | anneaux tournants | violet, noir | converge |

Lisible sans la couleur : la forme et le mouvement suffisent. Signature par ingrédient : motif, particule d'accent et hauteur sonore. Mélange : type dominant, plus un accent par autre type.

## Contrats de code
- `SpriteMotion` : coup reçu, mort, apparition, pour toute créature. Lié à `Sprite2D`, aucune logique de dégâts.
- `AnnouncedAttack` : socle de toute attaque annoncée (temps, annulation, pose, teinte, client tardif). Dérivés réglés par `@export` : `MeleeStrike` (contact, bond, explosion), `AimedShot` (tir, rafale, obus), `ChargeDash`, `HealChannel`. Réglages : `ATTAQUES.md`.
- Effets purement visuels, joués sur chaque pair par un RPC serveur ou par l'état répliqué. Jamais de dégât dans un effet.
- Plafonds : 24 particules par impact, 48 par zone. `CPUParticles2D` en rendu Compatibility.
- Boss : racine `EnemyBase`, attaques en données (élan, frappe, retour, zone annoncée).
- Capture : `tools/capture/capture.sh sortie.gif enemy=melee_brute` ou `mixture=braise,cendre_vive`.
