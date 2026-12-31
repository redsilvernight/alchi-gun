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
- 2026-12-30, file locale terminée : 511 images, 0 échec technique. Retenus comme base : accessoires, icônes v2 (consignes en anglais, une description visuelle par ingrédient), sols v2, états de La Cornue. Écartés : icônes v1 et sols v1. Piège : une consigne de style qui cite des matières (« leather, brick ») les fait dessiner telles quelles.
- 2026-12-30, série lancée : marches de 10 ennemis (`refonte-ennemis`) et familles Glace, Poison, Électrique, Explosif (`refonte-familles`).
- 2026-12-31, marches et attaques acceptées par le reviewer (`584e96b`), fusionnées dans la branche commune. Corrigé ensuite : plus de frappe dans le dos, projectile ennemi ambre au lieu du rouge d'alerte, test réseau dont l'hôte se coupait trop tôt. Reste : gonflement du diviseur (0,5 s) non montré au client tardif, massue du swarm de face, GIF à refilmer.
- 2026-12-31, bomber, phantom et swift ne blessaient jamais (signal cassé sur main) ; ils infligent 12, 5 et 3, les valeurs déjà présentes dans leurs données. À confirmer par l'humain en jouant.
- 2026-12-30, Glace, Poison, Électrique et Explosif : une planche de 9 projectiles par famille et une seule option ajoutée à la base, `motion` (détails dans `MIXTURES.md`). Le gris de fumée de l'Explosif est éclairci, sinon il se confond avec le sol. Review à faire.
- 2026-12-31, Soin, Rebond et Attraction terminent les huit familles. Le soin s'affiche sur le tireur, seul soigné, et non sur l'ennemi touché. Corps dégagés au bord des zones pour toutes les familles, héros compris. Review à faire.
- 2026-12-31, 8 familles et 52 signatures acceptées par le reviewer (`5fc074a`), planche `captures/mixtures_toutes.png`.
- 2026-12-31, boss : une seule touche par tir, vie des deux boss ajustée pour retrouver la durée de combat d'origine (en cours). Réversible : remonter `max_lifepoint`.
- 2026-12-31, La Cornue et L'Athanor corrigés, acceptés par le reviewer (`7b6daf3`) et fusionnés. Vies 95 et 67, une touche par tir. Écarts de durée : -15 % (Athanor, Coulée de Lave) et +16 % (Cornue, étage 1).

## À décider par l'humain (suite)
- Un tir touche deux fois un ennemi (`CollisionArea` + `Hurtbox`), déjà le cas sur main : dégâts et zones doublés. Laissé tel quel, car le corriger diviserait les dégâts par deux (lien avec R.4).
- « Centre Ardente » (`cendre_ardente.tres`) : faute probable pour « Cendre Ardente ».
- `area_effect_vfx.gd`, `assets/enemies/boss_02_v2/`, `boss_02.tres`, `enemy_projectile_boss.tscn`, `enemy_state_boss_melee.gd` : inutilisés, suppression à autoriser.
- Réseau, hypothèse non prouvée : un objet créé avant que le client ait chargé `game.tscn` pourrait n'être jamais reçu (`network_manager.gd`, erreur `recv_nodes` vue une fois). À étudier.
- 2026-12-31, boss : une balle touche une fois et non deux ; vie ramenée à 67 (L'Athanor, 180 sur `main`) et 95 (La Cornue, 220) pour garder la durée d'origine. Tableaux dans `ATHANOR.md` et `CORNUE.md`. Double impact des ennemis ordinaires inchangé.
- 2026-12-31, héros caché derrière un boss : silhouette claire par-dessus le corps, sur chaque écran (`boss_base.gd`).
- Durée des boss en alternant tir et mixture : +8 à +43 % selon l'auteur, -2 à +13 % selon le reviewer (invulnérabilités de phase). À juger en jouant.
- 2026-12-31, sons acceptés par le reviewer (`481acb0`), puis corrigés : annonce coupée à la mort ou à l'interruption, parade, soin et explosion hors du bus d'alerte, son calé pour un client tardif. Reste : un coéquipier n'entend pas les tirs de mixture des autres (déjà le cas sur `main`).
- 2026-12-31, réseau : un joueur figé 6 s ou plus (chargement) était déconnecté par l'hôte, mesuré à chaque essai. Délai porté à 20 s et ennemis chargés avant de rejoindre (`network_manager.gd`, test `network_freeze_test.sh` avec 10 s de gel). Contrepartie : une vraie coupure se voit après environ 20 à 35 s au lieu de 6. Un départ volontaire est maintenant annoncé tout de suite, et la perte de l'hôte ramène chacun au menu. Fichier aussi modifié, sans commit, dans le checkout principal : fusion à faire à la main dans `_ready` et `joining`.
- 2026-12-31, héros accepté par le reviewer (`b766f88`) : un seul corps, mort jouée, client tardif corrigé. L'écran de fin attend 1,6 s et le mode spectateur 1 s. Images de `assets/player/{Idle,hit,death}` inutilisées, suppression à autoriser. Reste : balle de mixture partant du corps, arme absente dès le départ du tir en marchant.
- 2026-12-31, décors et interface fusionnés après deux reviews. Le dernier défaut bloquant (seuil de porte dessiné sur le héros) a été corrigé puis contrôlé en jeu par l'agent principal dans les quatre portes, sans troisième review. Salles affichées en Nearest (`room.gd`) : à surveiller, scintillement possible des lignes fines caméra en mouvement ; retour : retirer la ligne. Grotte gardée sombre (L 24, 21 à l'origine).
- 2026-12-31, finitions fusionnées après deux reviews (`e1aa286`). Restent à refilmer : bomber, turret, mine.
- 2026-12-31, Ouroboros fusionné (étage 11 et suivants). La seconde review refusait deux points, corrigés et contrôlés par l'agent principal sans troisième review : la garde ajoutée dans `bullet.gd` divisait par deux les dégâts sur les ennemis à `CollisionArea` (retirée, dégâts remesurés identiques sur 6 ennemis x 7 tirs) ; le test du noyau tirait depuis un mur ou depuis la queue (8 passages verts sur 8, seuil inchangé).
- 2026-12-31, retour de test : les lignes fines du sol scintillaient en marchant. Affichage Nearest des salles retiré et caméra calée sur les pixels entiers de l'écran (`PlayerCameraController.follow`).
- 2026-12-31, version d'essai seulement (`task/refonte-essai`) : F1, F2 et F3 mènent droit à chaque boss, en solo. En jeu normal, le boss est tiré au hasard parmi ceux de l'étage : L'Athanor dès le 1, La Cornue dès le 6 (1 chance sur 2), l'Ouroboros dès le 11 (1 chance sur 3).
- 2026-12-31, décision humaine : le boss est tiré au hasard entre les trois, à chances égales, quel que soit l'étage (`bosses.tres`). Vie, dégâts et cadence suivent l'étage pour les trois (`boss_base.gd`). Dans la version d'essai, F1, F2 et F3 mènent maintenant à l'étage 1.
- 2026-12-31, Ouroboros : 7 sons propres. Crachat de près corrigé : la tête prend du recul quand elle tourne autour de sa cible (9 crachats sur 160 à plus de 45° avant, 1 après). Test des annonces corrigé : il oubliait une zone qui frappe et disparaît dans l'image où le joueur y entre (72 combats de phase 3 sans coup non annoncé).
- 2026-12-31, review finale acceptée (Ouroboros, sons, portes, caméra). Ensuite, attraction corrigée : virage plus serré quand le serpent est attiré (échecs 8 sur 90 avant, 2 après).
- 2026-12-31, version d'essai validée par l'humain dans la sandbox (« Tout est nickel »).
- 2026-12-31, correction : `area_effect_vfx.gd` sert encore de repli à `impact_area.gd` et `impact_pull.gd` ; retiré de la liste des suppressions.
- 2026-12-31, travail LAN de l'humain (découverte de l'hôte sur le réseau local, UDP 31001) copié du checkout principal et réuni avec les changements réseau de la refonte. Ajouts : le message d'erreur précis n'est plus remplacé par « Connexion échouée. », une tentative ratée ferme sa liaison, test `lan_discovery_test.sh`.
