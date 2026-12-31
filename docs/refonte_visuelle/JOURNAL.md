# Journal de décisions

| Date | Décision | Motif | Retour possible |
|---|---|---|---|
| 2026-12-30 | Accord humain « Tout » : 10 recommandations, autorisations A à G | Réponse dans le chat | - |
| 2026-12-30 | PixelLab non utilisé | Abonnement expiré le 2026-10-14, solde 0 ; la suite serait facturée en crédits, or aucun achat n'est autorisé | Renouveler l'abonnement, puis regénérer |
| 2026-12-30 | Coup reçu et mort animés par le code depuis le corps de la créature | Les images existantes changent de corps ; même méthode que la maquette (« mêmes images, mouvement par le code ») | Remettre les animations `hit-*` et `death-*` |
| 2026-12-30 | Boss construits en local (Blender ou pièces en pixels), FLUX.2 pour chercher les formes | FLUX.2 est écarté par le banc pour les sprites finaux et les suites d'images | Remplacer les images, contrat inchangé |
| 2026-12-30 | Commits signés avec l'identité déjà présente dans l'historique, passée à la commande | Aucune identité Git configurée sur le poste ; configuration laissée intacte | - |
| 2026-12-30 | Tâches G.1 et G.2 abandonnées dans Studio OS, worktree encre intact | Autorisation E | Rouvrir les tâches |

## À décider par l'humain
- Renouveler ou non PixelLab.
- 2026-12-30, consigne humaine : économiser le quota en enchaînant les générations locales. `tools/sprites/queue/run.sh` traite une file FLUX.2 reprenable (257 images : concepts, accessoires, sols, UI, projectiles, ingrédients) ; sorties hors Git dans `Infos/refonte_file/`, une planche par groupe. Tri humain ou Claude sur planche, rien n'entre dans le jeu sans réduction en grille et capture.
- 2026-12-30, review de la brute : refusée (dégât si attirée, corps différent entre marche et attaque, rouge ambigu). Corrections en cours. Le rouge plein est réservé à l'alerte.
- 2026-12-30, brute acceptée par le reviewer après un cycle de corrections (`b7344d9`). À refaire avant le rapport : `brute_face.gif`, `brute_dos.gif` (ancienne marche).
- 2026-12-30, L'Athanor : vie 180 → 200, plus de dégât de contact, charge 12, braise 10, métal fondu 6. Dans la marge autorisée (±20 %).
- 2026-12-30, impacts de mixture annoncés aux clients par RPC serveur (`bullet.gd`) : le client en manquait la plupart.
- 2026-12-30, concepts retenus dans la file locale (`concepts/`, références de forme, jamais livrés tels quels) : La Cornue = panse de verre sur pattes de laiton et bec verseur en laiton (`cornue_corps`), avec le long col courbé et les fissures de `cornue_col_fissures` mais SANS tête d'oiseau (trop littérale) ; L'Ouroboros = tête aveugle à dents de laiton, segments gris sourd cerclés de laiton gravé.
- 2026-12-30, L'Athanor refusé en première review (joueur coincé contre un mur, boss invisible pour un client tardif), corrigé en `0a30587`, seconde review en cours.
- 2026-12-30, L'Athanor accepté (`0a30587`). Fusion dans la branche commune différée : sa branche contient le Feu, refusé en première review (alertes cachées sous les zones, ennemis illisibles, signatures trop proches, base incomplète). Les deux entreront ensemble.
- 2026-12-30, lot témoin accepté et fusionné (`cd30750`). Sept tests de `tools/tests` verts sur la branche commune (lancés ensemble, `boss_athanor_test` prend environ 3 min). Grande flamme de lave réduite (taille 2 → 1) sur avis du reviewer.
- 2026-12-30, suite prévue : ennemis (`refonte-ennemis`), La Cornue, 7 familles, Ouroboros, décors et UI. Deux agents au plus à la fois pour ménager le quota ; captures par le verrou GPU.
- 2026-12-30, Glace, Poison, Électrique et Explosif : une planche de 9 projectiles par famille et une seule option ajoutée à la base, `motion` (détails dans `MIXTURES.md`). Le gris de fumée de l'Explosif est éclairci, sinon il se confond avec le sol. Review à faire.
- 2026-12-31, Soin, Rebond et Attraction terminent les huit familles. Le soin s'affiche sur le tireur, seul soigné, et non sur l'ennemi touché. Corps dégagés au bord des zones pour toutes les familles, héros compris. Review à faire.

## À décider par l'humain (suite)
- Un tir touche deux fois un ennemi (`CollisionArea` + `Hurtbox`), déjà le cas sur main : dégâts et zones doublés. Laissé tel quel, car le corriger diviserait les dégâts par deux (lien avec R.4).
