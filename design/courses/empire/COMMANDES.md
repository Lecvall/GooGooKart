# Reconstruire Empire Balzamik

Depuis la racine du dépôt avec Blender 5.3 et Godot 4.7.2, ces commandes reconstruisent le circuit détaillé, le GLB, la courbe et la scène héritée de `piste_base.tscn`. Le fichier `massif.glb.import` associe le matériau aux couleurs de sommets. Les dix maillages de collision totalisent 10 910 triangles. Le GLB comprend 147 749 triangles visibles. `construire.py` charge `decor.py` pour les maillages du décor. `animation.gd` pilote les personnages et les inscriptions dans Godot, `danger.gd` programme les impacts. Le portrait est celui du pilote dans la vitrine du jeu.

```sh
blender -b --factory-startup --python-exit-code 1 -P "$PWD/design/courses/empire/construire.py"
godot --audio-driver Dummy --headless --path goo-goo-kart --import
```

La commande générique ci-dessous signale les vides et renvoie le code 1. La deuxième reprend le même audit en comptant à part les trois sauts et le puits. Si le tracé change, ajuster les limites des quatre ouvertures dans `audit.gd`, les coordonnées du puits dans `essai.gd`. L’essai du bot accepte `-- --details` pour afficher sa position chaque seconde. L’option `-- --passages` remplace le bot par des commandes directes pour tester la montée, le puits et les figures, y compris à pleine aura. L’option `-- --derapages` conserve le modèle en mode sans écran pour mesurer le dégagement des roues. `-- --pieges` teste chaque zone de danger avec un kart sur la cible puis à côté.

```sh
godot --audio-driver Dummy --headless --path goo-goo-kart --fixed-fps 60 -s tests/audit_sols.gd -- empire
godot --audio-driver Dummy --headless --path goo-goo-kart --fixed-fps 60 -s "$PWD/design/courses/empire/audit.gd" -- empire
godot --audio-driver Dummy --headless --path goo-goo-kart --fixed-fps 60 -s "$PWD/design/courses/empire/essai.gd"
godot --audio-driver Dummy --headless --path goo-goo-kart --fixed-fps 60 -s "$PWD/design/courses/empire/essai.gd" -- --passages
godot --audio-driver Dummy --headless --path goo-goo-kart --fixed-fps 60 -s "$PWD/design/courses/empire/essai.gd" -- --derapages
godot --audio-driver Dummy --headless --path goo-goo-kart --fixed-fps 60 -s "$PWD/design/courses/empire/essai.gd" -- --pieges
```
