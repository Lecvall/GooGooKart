# Margeniol-Gardenwarfer II

[Source Blender](margeniol.blend) · [Fiche originale](fiche.png) · [Contrôles et captures](../../../captures/margeniol-rig/validation.md)

Depuis la racine du dépôt, ouvrir la source ou lancer l’atelier.

```sh
/snap/bin/blender design/persos/margeniol/margeniol.blend
godot --path goo-goo-kart res://tests/atelier_margeniol_rig.tscn
```

Dans l’atelier, **1 à 5** choisissent la T-pose, la marche, la conduite, la gauche et la droite. **S** affiche les articulations, **K** masque le kart en conduite et **Espace** suspend ou reprend le mouvement. Faire glisser la souris pour tourner, zoomer à la molette et presser **R** pour revenir au cadrage initial.

## Modifier le personnage

Le fichier s’ouvre en T-pose de face, pieds au sol. L’armature `Margeniol` est sélectionnée. Passer en mode Pose avec **Ctrl+Tab**, puis choisir une action dans l’éditeur sous la vue 3D. Pour retrouver le repos, dissocier l’action et réinitialiser les transformations des os avec **A**, **Alt+G**, **Alt+R** et **Alt+S**.

Les 19 maillages séparent notamment la tunique, la cage thoracique, les médailles, les épaulettes, le crâne au képi incliné et le verre des trois bouteilles. L’avant-bras contient deux os visibles autour du vide central. La gourde suit le poignet droit. Pour éditer une pièce du képi ou une dent, survoler sa géométrie en mode Édition et appuyer sur **L**.

Les os `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` portent les suffixes `.L` et `.R`. Les os de la collection masquée **Plis automatiques** suivent la moitié de la flexion pour maintenir le volume des coudes et des genoux. Garder les groupes de sommets, le modificateur d’armature et un maximum de quatre poids normalisés par sommet. Peindre les teintes dans l’attribut de couleur actif `Color` sur les coins des faces. Godot applique les finitions `email.tres` et `verre.tres`.

Les actions couvrent les images 1 à 25 à 24 i/s. `Conduite` fixe la position au centre. `Gauche` et `Droite` progressent du centre au braquage maximal. `Marche-loop` devient `Marche` en boucle à l’import dans Godot. Le visage et les doigts restent fixes par rapport à leurs os.

## Réexporter le fichier enregistré

```sh
/snap/bin/blender -b design/persos/margeniol/margeniol.blend -t 3 --python-exit-code 1 -P outils/blender/margeniol/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock godot --headless --path goo-goo-kart --import
```

L’exporteur commun à Margeniol et Vinaigre identifie l’armature par son nom. Il fusionne les pièces en mémoire et remplace uniquement `goo-goo-kart/assets/pilotes/margeniol/pilote_rig.glb`. Il conserve les éditions enregistrées dans le fichier Blender.

## Reproduire la source initiale

```sh
/snap/bin/blender -b -t 3 --factory-startup --python-exit-code 1 -P outils/blender/margeniol/modele_rig.py
```

Cette commande recrée la première version à partir du portrait contenu dans `pilote.glb` et des nouvelles pièces en T-pose. Elle refuse d’écraser une source existante. Ajouter `-- --remplacer-source` uniquement pour reconstruire volontairement la source et abandonner ses modifications. Les fonctions communes se trouvent dans `outils/blender/margeniol/base_rig.py`, qui importe les primitives et le calcul des flexions de GooGoo.
