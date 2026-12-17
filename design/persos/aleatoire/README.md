# Aléatoire dans Blender et Godot

Ouvrir [la source](aleatoire.blend) ou lancer l’atelier depuis la racine du dépôt.

```sh
/snap/bin/blender design/persos/aleatoire/aleatoire.blend
godot --path goo-goo-kart res://tests/atelier_aleatoire_rig.tscn
```

**1 à 5** sélectionnent T-pose, marche, conduite, gauche et droite. **S** affiche les articulations, **K** masque le kart, **Espace** fige le mouvement et **R** recadre. Glisser pour tourner et utiliser la molette pour zoomer.

## Édition

L’armature `Aleatoire` est sélectionnée au repos. Le pilote regarde vers −Y dans Blender. La scène Godot lui applique un demi-tour pour regarder vers −Z. Utiliser **Ctrl+Tab** pour poser l’armature et choisir une action sous la vue 3D. Les images 1 à 25 couvrent une seconde à 24 i/s.

| Action | Utilisation |
| --- | --- |
| Aucune | T-pose, pieds au sol. Dissocier l’action et réinitialiser les poses avec A, Alt+G, Alt+R et Alt+S. |
| Conduite | Bassin dans le siège, mains sur la jante et semelles sur la barre d’appui. |
| Gauche et Droite | Braquage progressif depuis la conduite. Godot lit la pose suivant l’inclinaison de `Driver`. |
| Marche-loop | Cycle sur place importé sous le nom `Marche` dans Godot. |

Animer les chaînes `Bras → AvantBras → Main` et `Cuisse → Tibia → Pied` avec leurs suffixes `.L` et `.R`. Les os masqués de la collection **Plis automatiques** suivent la moitié des flexions aux coudes et aux genoux. L’os `Ourlet` dégage les cuisses. Les doigts et l’expression sont fixes.

La tête `Portrait` est un volume en relief. Sa grille reprend les pixels opaques du bûcheron de face, avec une profondeur pour le crâne et le nez. Le corps utilise les huit gris de la planche, des carreaux sur les manches et le torse, et le point d’interrogation du brouillage au dos. Garder les sommets du portrait dans le groupe `Tete`. L’exporteur les isole dans le maillage `Relief`.

Dans Godot, **V** alterne entre ce volume et la tête animée par défaut. `karts/visual/tete_aleatoire_rig.gd` prolonge le script historique. Il découpe en mémoire les huit visages de `assets/pilotes/aleatoire/pilote.png`, garde leurs phases de respiration et de parasites et les place sur le pivot du crâne. Pour changer le dessin visible en course, modifier la planche en conservant ses 8 colonnes et ses 15 lignes de cases de 96 px. Les contours de découpe sont dans `CONTOURS`. Le relief du GLB se modifie séparément dans Blender.

## Réexporter

Enregistrer le fichier, puis lancer les commandes suivantes. Le même exporteur sert à Hmigo, Carbo-man et Aléatoire.

```sh
/snap/bin/blender -b design/persos/aleatoire/aleatoire.blend -t 3 --python-exit-code 1 -P outils/blender/hmigo/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock godot --headless --path goo-goo-kart --import
```

Conserver les noms d’os et d’actions, le modificateur d’armature et au plus quatre poids normalisés par sommet. Pour les aplats, modifier **Base Color** du Principled BSDF. Une rugosité inférieure à 0,45 sélectionne la finition brillante. La fusion des objets et la conversion en palette se font en mémoire. Seul `goo-goo-kart/assets/pilotes/aleatoire/pilote_rig.glb` est remplacé par l’exporteur.

La commande ci-dessous sert à construire une source initiale. Elle refuse de remplacer un fichier existant sans l’option explicite `-- --remplacer-source`, qui effacerait les modifications manuelles.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 -P outils/blender/aleatoire/modele_rig.py
```

Voir le [rapport de validation](../../../captures/aleatoire-rig/validation.md).
