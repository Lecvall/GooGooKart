# Carbo-man dans Blender et Godot

Ouvrir [la source](carbo.blend) ou lancer l’atelier depuis la racine du dépôt.

```sh
/snap/bin/blender design/persos/carbo/carbo.blend
godot --path goo-goo-kart res://tests/atelier_carbo_rig.tscn
```

**1 à 5** sélectionnent T-pose, marche, conduite, gauche et droite. **S** affiche les articulations, **K** masque le kart, **Espace** fige le mouvement et **R** recadre. Glisser pour tourner et utiliser la molette pour zoomer.

## Édition

L’armature `Carbo` est sélectionnée au repos. Le pilote regarde vers −Y dans Blender. La scène Godot lui applique un demi-tour pour regarder vers −Z. Utiliser **Ctrl+Tab** pour poser l’armature et choisir une action sous la vue 3D. Les images 1 à 25 couvrent une seconde à 24 i/s.

| Action | Utilisation |
| --- | --- |
| Aucune | T-pose, pieds au sol. Dissocier l’action et réinitialiser les poses avec A, Alt+G, Alt+R et Alt+S. |
| Conduite | Bassin dans le siège, mains sur la jante et semelles sur la barre d’appui. |
| Gauche et Droite | Braquage progressif depuis la conduite. Godot lit la pose suivant l’inclinaison de `Driver`. |
| Marche-loop | Cycle sur place importé sous le nom `Marche` dans Godot. |

Animer les chaînes `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` avec leurs suffixes `.L` et `.R`. Les os masqués de la collection **Plis automatiques** suivent la moitié des flexions aux coudes et aux genoux. L’os `Ourlet` dégage les cuisses. Les doigts et l’expression sont fixes.

Le générateur initial relit `assets/pilotes/carbo/tete.glb`, oriente le visage vers −Y et répartit les couleurs de sommets en matériaux éditables. La tête est ensuite autonome dans le fichier Blender. Les bandes du sourire restent visibles des deux côtés. Le torse, les épaules nappées, les bras, les mains et les jambes sont construits en T-pose. Les coulures, les deux spaghettis et les dés de guanciale sont dans des objets séparés.

La glissade garde ses propres ressources `glissade.glb`, `tete.glb`, `lardon.gdshader` et `trainee.tres`. Une modification du pilote riggé ne se répercute donc pas sur le modèle de pouvoir. L’ancien générateur `modeliser.py` est indépendant.

## Réexporter

Enregistrer le fichier, puis lancer les commandes suivantes. Le même exporteur sert à Hmigo, Carbo-man et Aléatoire.

```sh
/snap/bin/blender -b design/persos/carbo/carbo.blend -t 3 --python-exit-code 1 -P outils/blender/hmigo/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock godot --headless --path goo-goo-kart --import
```

Conserver les noms d’os et d’actions, le modificateur d’armature et au plus quatre poids normalisés par sommet. Pour les aplats, modifier **Base Color** du Principled BSDF. Une rugosité inférieure à 0,45 sélectionne la finition brillante. La fusion des objets et la conversion en palette se font en mémoire. Seul `goo-goo-kart/assets/pilotes/carbo/pilote_rig.glb` est remplacé par l’exporteur.

La commande ci-dessous sert à construire une source initiale. Elle refuse de remplacer un fichier existant sans l’option explicite `-- --remplacer-source`, qui effacerait les modifications manuelles.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 -P outils/blender/carbo/modele_rig.py
```

Voir le [rapport de validation](../../../captures/carbo-rig/validation.md).
