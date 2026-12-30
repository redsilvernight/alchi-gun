# Effets de mixture : reprise

## Fait
- Base dans `scripts/effects/mixtures/` : `MixtureFamilyStyle` (`resources/vfx/*.tres`, palette des 8 familles), `MixtureSignature` (motif, matiere, hauteur sonore ; champs `Ingredient` ou derivation), `PixelSprites` (planche indexee, blocs de 3 unites).
- Ingredients et type dominant transmis par `to_dict` / `from_dict`.
- Feu : tir, projectile, trainee, impact, zone au rayon reel, statut sur la cible, extinction.
- Signatures : huile_enflammee, flamme_follette, coulee_de_lave. Melange feu + glace : accent de cristaux.

## Reste a faire
- Relire les dernieres captures `captures/feu_*.gif` (densite des flammes reduite, non regardee) ; refaire celle de coulee_de_lave.
- Test headless `tools/tests/` : aller-retour, anciens dictionnaires, degats et rayon inchanges.
- Mesure : 40 ennemis, 15 zones, 1080p, moyenne et 99e centile.
- Essai a deux pairs, essai sans zone (braise seule), essai dans `game.tscn`.
- 7 autres familles : une planche au format de `LAYOUT` et un shader de zone chacune ; sans planche, l'ancien visuel reste actif.

## Commandes
- Planches : `python tools/sprites/vfx/make_fire.py [apercu.png]`, puis import Godot `--headless --path . --import` (reecrit `project.godot` : ne pas le commiter).
- Capture : `bash tools/capture/gpu_lock.sh bash tools/capture/capture.sh sortie.gif mixture=huile_enflammee target=melee`
