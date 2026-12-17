# Hmigo dans Blender et Godot

Ouvrir [la source](hmigo.blend) ou lancer l’atelier depuis la racine du dépôt.

```sh
/snap/bin/blender design/persos/hmigo/hmigo.blend
godot --path goo-goo-kart res://tests/atelier_hmigo_rig.tscn
```

**1 à 5** sélectionnent T-pose, marche, conduite, gauche et droite. **S** affiche les articulations, **K** masque le kart, **Espace** fige le mouvement et **R** recadre. Glisser pour tourner et utiliser la molette pour zoomer.

## Édition

L’armature `Hmigo` est sélectionnée au repos. Le pilote regarde vers −Y dans Blender. La scène Godot lui applique un demi-tour pour regarder vers −Z. Utiliser **Ctrl+Tab** pour poser l’armature et choisir une action sous la vue 3D. Les images 1 à 25 couvrent une seconde à 24 i/s.

| Action | Utilisation |
| --- | --- |
| Aucune | T-pose, pieds au sol. Dissocier l’action et réinitialiser les poses avec A, Alt+G, Alt+R et Alt+S. |
| Conduite | Bassin dans le siège, mains sur la jante et semelles sur la barre d’appui. |
| Gauche et Droite | Braquage progressif depuis la conduite. Godot lit la pose suivant l’inclinaison de `Driver`. |
| Marche-loop | Cycle sur place importé sous le nom `Marche` dans Godot. |

Animer les chaînes `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` avec leurs suffixes `.L` et `.R`. Les os masqués de la collection **Plis automatiques** suivent la moitié des flexions aux coudes et aux genoux. L’os `Ourlet` dégage les cuisses. Les doigts et l’expression sont fixes.

Les oreilles, les paupières, les joues et le museau reprennent les proportions de `modele_hmigo.gd`. Les 9° de biais sont dans le visage. Le cou reste vertical au repos. Les manches rayées, les poignets noirs, les gants blancs et les doigts repliés sont séparés du nœud papillon. Les os mesurent 22,6 cm du haut du bras au coude et 23,2 cm du coude au poignet.

La conduite place le pilote 10 cm plus en avant que l’ancienne sculpture pour dégager le dossier. Les avant-bras se replient vers la jante et les gros gants prennent le volant un peu plus haut. L’effet `effets/hmigo_bras.tscn` garde ses manches et ses gants indépendants. La longueur de pouvoir est pilotée par le jeu, sans étirer les os de la source.

## Réexporter

Enregistrer le fichier, puis lancer les commandes suivantes. Le même exporteur sert à Hmigo, Carbo-man et Aléatoire.

```sh
/snap/bin/blender -b design/persos/hmigo/hmigo.blend -t 3 --python-exit-code 1 -P outils/blender/hmigo/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock godot --headless --path goo-goo-kart --import
```

Conserver les noms d’os et d’actions, le modificateur d’armature et au plus quatre poids normalisés par sommet. Pour les aplats, modifier **Base Color** du Principled BSDF. Une rugosité inférieure à 0,45 sélectionne la finition brillante. La fusion des objets et la conversion en palette se font en mémoire. Seul `goo-goo-kart/assets/pilotes/hmigo/pilote_rig.glb` est remplacé par l’exporteur.

La commande ci-dessous sert à construire une source initiale. Elle refuse de remplacer un fichier existant sans l’option explicite `-- --remplacer-source`, qui effacerait les modifications manuelles.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 -P outils/blender/hmigo/modele_rig.py
```

Voir le [rapport de validation](../../../captures/hmigo-rig/validation.md).
