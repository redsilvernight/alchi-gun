# Générateur de sons d'ambiance (gen_area_sfx.py)

Ce script Python génère des sons d'ambiance spécifiques à différentes zones dans un jeu ou une application audio. Il utilise des techniques avancées de traitement du signal pour créer des effets sonores complexes à partir de composants simples comme le bruit, les oscillateurs et les filtres.

## Fonctionnalités

Le script génère plusieurs types d'effets sonores :
- Feu : whoosh d'embrasement avec un corps grave dominant
- Glace : craquement cristallin suivi d'un givre grave qui se fige
- Poison : relâchement gazeux sourd, sifflement étroit et bulles graves
- Électrique : décharge courte avec buzz clippe et crépitement contenu
- Explosif : transitoire large puis chute grave et queue de décombres

Il génère également des sons en boucle pour les zones actives :
- Feu (boucle)
- Poison (boucle)
- Électrique (boucle)

Et des effets spéciaux :
- Éclair électrique
- Prise du gel (glace)

## Comment exécuter

Pour exécuter le script, utilisez la commande suivante dans un terminal :

```bash
python gen_area_sfx.py
```

Assurez-vous d'avoir Python installé avec la bibliothèque `numpy` (`wave` fait partie de la bibliothèque standard, rien à installer).

## Fichiers audio générés

Le script génère les fichiers audio suivants dans le dossier `wav` :
- `impact_area_feu.wav`
- `impact_area_glace.wav`
- `impact_area_poison.wav`
- `impact_area_electrique.wav`
- `impact_area_explosif.wav`
- `impact_area_feu_loop.wav`
- `impact_area_poison_loop.wav`
- `impact_area_electrique_loop.wav`
- `impact_area_electrique_bolt.wav`
- `impact_area_glace_grip.wav`

Chaque fichier est un fichier audio WAV mono, à 44100 Hz, avec un niveau RMS spécifique selon le type d'effet.

## Sons de la refonte (gen_refonte_sfx.py)

Brute, Athanor et feu. Demande `numpy` et `ffmpeg`. Ecrit directement les `.ogg` dans `assets/audio/sfx/`, puis controle cretes, attaques, fins et raccord de boucle.

```bash
python tools/audio/gen_refonte_sfx.py <dossier temporaire> [cle ...]
python tools/audio/gen_refonte_sfx.py --check
```

Moments d'appel et niveaux : `docs/refonte_visuelle/SONS.md`.
