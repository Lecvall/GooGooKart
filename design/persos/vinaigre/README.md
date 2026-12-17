# Vinaigre Balzamik

[Source Blender](vinaigre.blend) · [Référence](reference.png) · [Contrôles et captures](../../../captures/vinaigre-rig/validation.md)

Depuis la racine du dépôt, ouvrir la source ou lancer l’atelier.

```sh
/snap/bin/blender design/persos/vinaigre/vinaigre.blend
godot --path goo-goo-kart res://tests/atelier_vinaigre_rig.tscn
```

Dans l’atelier, **1 à 5** choisissent la T-pose, la marche, la conduite, la gauche et la droite. **S** affiche les articulations, **K** masque le kart en conduite et **Espace** suspend ou reprend le mouvement. Faire glisser la souris pour tourner, zoomer à la molette et presser **R** pour revenir au cadrage initial.

## Modifier le personnage

Le fichier s’ouvre en T-pose de face, pieds au sol. L’armature `Vinaigre` est sélectionnée. Passer en mode Pose avec **Ctrl+Tab**, puis choisir une action dans l’éditeur sous la vue 3D. Pour retrouver le repos, dissocier l’action et réinitialiser les transformations des os avec **A**, **Alt+G**, **Alt+R** et **Alt+S**.

Les 13 maillages séparent notamment les pattes, les bottines, le plastron, l’encolure, la dossière et ses 19 plaques. La carapace suit la colonne. Le cou est avancé sous la tête. La marche transfère le poids latéralement sur des pas courts et la conduite relève les coudes pour passer au-dessus des cuisses. Les bras restent horizontaux et entièrement éditables au repos.

Le museau, les yeux, la moustache, l’étoile et la chapka forment des îlots éditables dans `Museau et chapka`. Survoler un îlot en mode Édition et appuyer sur **L**. Le mode Solide montre les teintes. Passer en aperçu des matériaux pour le duvet et le relief de la laine, dont les images sont intégrées. Conserver les UV et le matériau `Peau lainée`.

Les os `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` portent les suffixes `.L` et `.R`. Les os de la collection masquée **Plis automatiques** suivent la moitié de la flexion pour maintenir le volume des coudes et des genoux. Garder les groupes de sommets, le modificateur d’armature et un maximum de quatre poids normalisés par sommet. Peindre les teintes dans l’attribut de couleur actif `Color` sur les coins des faces. Godot utilise `palette.tres` pour le corps et les textures embarquées pour la laine.

Les actions couvrent les images 1 à 25 à 24 i/s. `Conduite` fixe la position au centre. `Gauche` et `Droite` progressent du centre au braquage maximal. `Marche-loop` devient `Marche` en boucle à l’import dans Godot. Le visage et les doigts restent fixes par rapport à leurs os.

## Réexporter le fichier enregistré

```sh
/snap/bin/blender -b design/persos/vinaigre/vinaigre.blend -t 3 --python-exit-code 1 -P outils/blender/margeniol/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock godot --headless --path goo-goo-kart --import
```

L’exporteur commun à Margeniol et Vinaigre identifie l’armature par son nom. Il fusionne les pièces en mémoire et remplace uniquement `goo-goo-kart/assets/pilotes/vinaigre/pilote_rig.glb`. Il conserve les éditions enregistrées dans le fichier Blender.

## Reproduire la source initiale

```sh
/snap/bin/blender -b -t 3 --factory-startup --python-exit-code 1 -P outils/blender/vinaigre/modele_rig.py
```

Cette commande recrée la première version à partir du portrait `visage.glb` et de `duvet.png` et des nouvelles pièces en T-pose. Elle refuse d’écraser une source existante. Ajouter `-- --remplacer-source` uniquement pour reconstruire volontairement la source et abandonner ses modifications. Les fonctions communes se trouvent dans `outils/blender/margeniol/base_rig.py`, qui importe les primitives et le calcul des flexions de GooGoo.
