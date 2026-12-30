# Marche en marionnette de pixels

`python tools/sprites/walk/walk.py tools/sprites/walk/creatures/<creature>.json [--planche p.png] [--essai]`

Part de l'image debout de l'attaque, ecrit 6 ou 8 images par direction et met a jour `walk-*` dans le SpriteFrames. `--essai` n'ecrit que la planche. Rien n'est ecrit si un controle echoue : couleurs de la source, pixels detaches, trous, cadre, surface, hauteur, position du pied d'appui.

## Fiche d'une creature
- `tassement` : descente du corps sur un demi-cycle, en pixels. Lourd : `[1, 2, 1, 0]`.
- `vitesse`, `echelle` (sprite x scene), `appui` (part du cycle au sol, 0.5 par defaut) : cadence calculee sur la course de profil. Sans eux, `images_par_seconde` fait foi.
- `sources` : image debout retouchee par direction ; l'image 0 d'attaque y est redirigee. `retouche_range.py` produit celles de `range`.
- `attaque` : ordre des images d'attaque par direction, pour ecarter une image a projectile dessine.
- `reflets` : direction deduite de l'opposee, polygones retournes sur sa propre source. `de`, `decalage`, `pieces` (polygones a remplacer, ou `null`).
- `miroirs` : seulement si la source est deja symetrique.
- Par direction : `avant` (course du pied, x et y), `levee`, `flexion` du genou, `balancement` du bassin, `roulis` des epaules, `axe`, `demi_largeur`, `epaules`, `hanches`.
- `pieces`, la premiere qui contient un pixel le prend ; le reste est le corps :
  - `role` : `jambe`, `bras`, `tete` ; `z` negatif = derriere le corps.
  - `articulations` : hauteurs hanche, genou, cheville (ou epaule, main). Sous la derniere, la piece est rigide.
  - `phase` : 0 et 0.5 pour un bipede ; 0, 0.25, 0.5, 0.75 pour un quadrupede. Un bras prend la phase de la jambe du meme cote.
  - `fond` : `[y0, y1, x0, x1]`, zone a reboucher sous la piece.
  - `copie`, `decalage`, `ombre` : membre cache, refait depuis l'autre dans les tons sombres de la source.
  - nom `effacer` : pixels a retirer.

Planche avant, apres, attaque : `python tools/sprites/walk/planche.py <creature> <sortie.png>`.

Effets dessines dans les images d'attaque : `python tools/sprites/walk/nettoie_attaques.py [--planche p.png] [--essai] [dossier ...]` ecrit `attack_v3/` et change la reference. Une ligne de `OPS` par image ; rien n'est ecrit si une couleur est hors source ou un morceau detache.
