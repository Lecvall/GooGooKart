# Modifier les maps de GooGooKart

Dans le gestionnaire de projets de **Godot 4.7.2**, clique sur **Importer** et choisis `goo-goo-kart/project.godot` depuis la racine du dépôt. Ouvre le projet et attends la fin de l’import. Dans le panneau **Système de fichiers**, `res://` désigne le dossier `goo-goo-kart/`. Double-clique sur une scène `.tscn` pour l’ouvrir.

## Circuit de course

Le script d’édition est [`res://modes/course/piste.gd`](goo-goo-kart/modes/course/piste.gd). Il tourne dans l’éditeur et se trouve sur la racine de type `Path3D`. Clique sur l’icône de script à droite du nœud pour le lire. Quand tu modifies la courbe ou l’espacement, il recalcule les repères. Tu peux aussi cliquer sur **Régénérer les repères** dans l’inspecteur. La ligne blanche marque le départ et l’arrivée. Les traits jaunes indiquent les checkpoints à franchir dans l’ordre. Le script place aussi les huit karts de la grille et les rangées de cubes configurées.

### Exemple · rapprocher les checkpoints

1. Ouvre `res://modes/course/piste_test.tscn`. Dans le menu **Scène**, choisis **Enregistrer la scène sous…** et nomme la copie `piste_essai.tscn` dans le même dossier.
2. Sélectionne la racine **Piste**. Dans l’inspecteur, remplace **Espacement** (24) par **12**, valide avec Entrée et clique sur **Régénérer les repères**. Tu dois voir davantage de traits jaunes dans la vue 3D.
3. Enregistre avec **Ctrl+S**. Depuis la racine du dépôt, lance la copie en solo avec un bot et roule un tour pour vérifier que les checkpoints puis l’arrivée comptent bien.

```sh
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/piste_essai.tscn --bots 1 --balade 0
```

Pour dessiner un circuit, pars de `res://modes/course/piste_base.tscn`. Sur la racine `Path3D`, édite les points de la `Curve3D` dans la vue 3D. Place le premier au départ, trace dans le sens de conduite et ferme la boucle. Rends la courbe unique si elle est partagée. Prévois une chaussée et ses collisions sur la couche 1. Dans la démo, `res://modes/course/sol_test.gd` dessine le ruban et le plateau `Sol` porte les karts.

| Scène | Où modifier le terrain |
| --- | --- |
| `res://modes/course/blocus_2/blocus_2.tscn` | `res://modes/course/blocus_2/campus.gd` reconstruit le décor, la route et les collisions à partir de la courbe dans l’éditeur. |
| `res://modes/course/googoo/googoo.tscn` | Les portes suivent les **Ancrages portes** de la racine. `res://modes/course/googoo/jardin.gd` construit le terrain et place les cubes en jeu. `res://modes/course/googoo/variante.gd` gère les phases. |
| `res://modes/course/voie_lardon/voie_lardon.tscn` | `res://modes/course/voie_lardon/generer_voie_lardon.gd` réécrit `trace.tres` et `chaussee.scn`. Le circuit utilise la gravité de piste pour les passages à l’envers. |
| `res://modes/course/hmigo/hmigo.tscn` | La maquette assemblée est dans `design/courses/hmigo/MaisonCourse.blend`. Le script Blender `design/courses/hmigo/construire.py` produit le GLB et la scène Godot. |
| `res://modes/course/alpinus/alpinus.tscn` | Le décor et les deux branches viennent de `design/courses/dj-alpinus/Club.blend`. Le script Blender `design/courses/dj-alpinus/club.py` exporte le GLB et la courbe Godot. |

Pour reconstruire la Voie Lardon depuis les réglages du script, lance depuis la racine du dépôt `godot --headless --path goo-goo-kart -s res://modes/course/voie_lardon/generer_voie_lardon.gd`. Les fichiers générés sont écrasés. Pour les sources Blender et le Bot or après une modification du tracé ou des collisions, voir le [guide Course](goo-goo-kart/modes/course/LISEZMOI.md), la [fiche Hmigo](design/courses/hmigo/README.md) et la [fiche Alpinus](design/courses/dj-alpinus/README.md).

## Arène de bataille

Les scènes suivent le chemin `res://arenes/<id>/<id>.tscn` avec les identifiants `docks`, `mine`, `lac`, `toits`, `palais` et `casino`. Par exemple, ouvre `res://arenes/docks/docks.tscn`, sélectionne `Pieces/Accessoires/Baril4` et déplace-le dans la vue 3D. Le modèle et ses collisions se déplacent ensemble. Les nœuds `Marker3D` comme `Depart1`, `Cube1` et `Bosquet1` placent les départs, cubes et emplacements du Vénérarbre. Enregistre avec **Ctrl+S**, puis lance les Docks et vérifie que le kart bute contre le baril à son nouvel emplacement.

```sh
godot --path goo-goo-kart -- --solo --arene docks --bots 1
```

Pour changer la **forme** d’une pièce importée, ouvre son GLB de `res://assets/arenes/<id>/` dans Blender. Ajuste aussi ses volumes de collision `-convcolonly`, puis réexporte le GLB au même endroit pour que Godot le réimporte. Le [guide Arènes](goo-goo-kart/arenes/LISEZMOI.md) détaille les particularités de chaque arène et leurs tests.

Le Casino a son propre générateur. Depuis la racine du dépôt, `godot --headless --path goo-goo-kart -s "$PWD/outils/generer_casino.gd"` réécrit la scène `res://arenes/casino/casino.tscn` et les ressources générées.
