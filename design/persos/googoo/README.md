# GooGoo dans Blender et Godot

Depuis la racine du dépôt, ouvrir la source ou lancer l’atelier avec ces commandes.

```sh
/snap/bin/blender design/persos/googoo/googoo.blend
/home/tomda/.local/bin/godot --path goo-goo-kart res://tests/atelier_googoo.tscn
```

L’atelier démarre en T-pose. Les boutons et les touches **1 à 5** donnent accès au repos, à la marche, à la conduite, puis aux virages gauche et droite. **S** affiche les principales articulations, **K** masque ou rétablit le kart, **Espace** fige ou relance le mouvement et **R** recadre la caméra. Faire glisser la souris pour tourner, utiliser la molette pour zoomer.

## Modifier le modèle

Le fichier s’ouvre de face, pieds au sol, armature `GooGoo` sélectionnée. L’éditeur d’actions se trouve sous la vue 3D. Choisir une action dans sa liste et passer en mode Pose avec Ctrl+Tab. Les actions couvrent les images 1 à 25 à 24 i/s.

| Action Blender | Usage |
| --- | --- |
| Aucune | T-pose de référence. Pour y revenir, dissocier l’action puis effacer les transformations de pose avec A, Alt+G, Alt+R, Alt+S. |
| Conduite | Pose fixe dans le siège, mains sur la jante, semelles sur la barre d’appui. |
| Gauche, Droite | Progression du centre au braquage maximal. Le jeu échantillonne chaque action selon l’inclinaison du pilote. |
| Marche-loop | Cycle sur place. Godot reconnaît le suffixe et importe la boucle sous le nom `Marche`. |

Animer les chaînes `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` en rotation locale, avec les suffixes `.L` et `.R`. Les os de la collection masquée **Plis automatiques** suivent la moitié de la flexion pour conserver le volume des coudes et genoux. L’os `Ourlet` soulève le devant du t-shirt en conduite.

Les 21 pièces sont modifiables séparément. Pour les couleurs, modifier **Base Color** du Principled BSDF. L’export retient les aplats et répartit les matériaux par rugosité, avec les finitions brillantes sous 0,45. Garder les noms des os et des actions, le modificateur d’armature et au maximum quatre poids normalisés par sommet. Le personnage regarde vers −Y dans Blender. La scène Godot tourne l’instance de 180° autour de Y pour regarder vers −Z.

## Réexporter après enregistrement

```sh
/snap/bin/blender -b design/persos/googoo/googoo.blend --python-exit-code 1 -P outils/blender/googoo/exporter.py
/home/tomda/.local/bin/godot --headless --path goo-goo-kart --import
```

L’exporteur fusionne les pièces en mémoire, embarque la palette et écrit uniquement `goo-goo-kart/assets/pilotes/googoo/pilote.glb`. Il conserve le fichier Blender. Les scripts `modele.py` et `poses.py` servent à reconstruire la toute première source. Cette opération est indépendante de l’export et refuse de remplacer un fichier existant sans l’option explicite `--remplacer-source`.

L’adaptateur `karts/visual/pilote_googoo.gd` remplace la rotation enregistrée de la tête par celle de `Body/Driver/Head`. Les gouttes de la vitrine suivent ainsi le jet. Le mode à pied de Vénérarbre et la statue conservent leurs pièces procédurales. Voir le [rapport de validation](../../../captures/googoo-rig/validation.md).
