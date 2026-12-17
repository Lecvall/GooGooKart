# Rémy Gerbe-bille dans Blender et Godot

Depuis la racine du dépôt, ouvrir la source ou lancer l’atelier.

```sh
/snap/bin/blender design/persos/remy/remy.blend
/home/tomda/.local/bin/godot --path goo-goo-kart res://tests/atelier_remy_rig.tscn
```

**1** montre la T-pose, **2** la marche, **3** la conduite et **4 / 5** les virages. **S** affiche le squelette et **K** masque le kart pour examiner les articulations. **Espace** fige le mouvement. Glisser pour tourner, utiliser la molette pour zoomer et **R** pour recadrer.

## Retoucher le pilote

L’armature `Remy` est sélectionnée au repos, pieds au sol et regard vers −Y. Le personnage est orienté vers −Z dans Godot par une rotation de 180° de l’instance. Les couleurs sont peintes dans l’attribut de coins `Color`. Conserver son nom et celui des matériaux pour le raccord aux ressources Godot.

La [fiche de dessin](fiche.webp) et les modèles debout et assis guident les proportions. Le visage, la toque et la souris sont repris de `tete.glb`, séparés en trois objets et liés à `Tete`. La veste croisée, les boutons, les manches à revers et les pattes se modifient séparément. `Queue1`, `Queue2` et `Queue3` animent la courbe de la queue et son pinceau. En conduite, sa base se redresse pour passer au-dessus du dossier. Godot lit les couleurs par `couleurs.tres`. Le médaillon reste sur le capot et le projectile conserve ses ressources historiques.

Passer en mode Pose avec Ctrl+Tab et choisir l’action dans l’éditeur sous la vue 3D. Les quatre actions couvrent les images 1 à 25 à 24 i/s. `Conduite` donne l’assise, `Gauche` et `Droite` progressent du centre au braquage maximal et `Marche-loop` devient `Marche` en boucle à l’import. Pour retrouver le repos, dissocier l’action et réinitialiser les poses avec A puis Alt+G, Alt+R et Alt+S.

Animer les chaînes `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` en rotation locale, suffixées `.L` ou `.R`. Les os de la collection masquée **Plis** suivent la moitié de la flexion aux coudes et aux genoux. Garder les groupes de sommets, les contraintes, le modificateur d’armature et jusqu’à quatre influences normalisées par sommet.

## Réexporter après enregistrement

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 design/persos/remy/remy.blend -P outils/blender/remy/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock /home/tomda/.local/bin/godot --headless --path goo-goo-kart --import
```

L’export fusionne les pièces en mémoire et remplace uniquement `goo-goo-kart/assets/pilotes/remy/pilote_rig.glb`. Le fichier Blender et les modèles historiques restent en place. Pour reconstruire la toute première source, la commande suivante refuse d’écraser un fichier existant sauf ajout explicite de `-- --remplacer-source`, qui efface les retouches.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 -P outils/blender/remy/modele_rig.py
```

## Dans le kart

La scène `modele_remy.tscn` instancie `pilote_remy_rig.tscn`. L’adaptateur `pilote_remy_dj.gd` compense le roulis déjà présent dans l’action et applique le regard et l’échelle de `Body/Driver/Head` à l’os de tête.

Pour le montage rigide indépendant à pied, instancier `res://karts/visual/modele_remy_rigide.tscn` et prélever `Body/Driver/Head`. Le nouveau `Head` de conduite est un repère. Voir le [rapport de validation](../../../captures/remy-rig/validation.md).
