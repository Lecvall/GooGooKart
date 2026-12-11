# Construire et vérifier une arène

Le kart standard plafonne à 14 m/s. Sur sol sec, avec le volant à fond et sans dérapage, le rayon stabilisé vaut 3,64 m à 7 m/s et 8,51 m à 14 m/s. À pleine vitesse, le braquage stabilisé tombe à 94,30°/s, contre 110,22°/s à mi-vitesse. La mesure intègre la glisse latérale et le suivi du lacet du kart du jeu.

| Critère | Cible |
|---|---|
| Traversée à pleine vitesse | Entre 70 et 84 m sur une ligne libre, soit 5 à 6 s à 14 m/s. Une emprise d’environ 96 × 78 m laisse de la place aux départs et aux marges latérales. |
| Couloirs principaux entre couverts | 8 m dégagés au minimum. Les deux rayons à mi-vitesse occupent 7,28 m, et le kart a besoin d’une marge de part et d’autre. |
| Zone de rotation | Au moins 20 m de diamètre dégagé. Les deux rayons à pleine vitesse occupent 17,02 m. Répartir plusieurs espaces ouverts lorsque le plan le permet. |
| Rampes | Viser environ 10°, et vérifier au kart chaque raccord. Les nouveaux tabliers montent de 2 m en 12,5 m aux Docks et de 4 m en 16,7 m dans la Mine. Prévoir une approche plane. |
| Obstacles et gardes | Boîtes, cylindres ou convexes sur la couche décor 1. Épaisseur horizontale d’au moins 0,50 m pour les parois. Un trimesh convient au sol statique irrégulier. |

Déplacer les groupes de décor avec leurs collisions. Garder les accessoires à leur taille, élargir le terrain et ajuster les éléments longs comme les passerelles, clôtures et rails. Prévoir huit départs dégagés, six cubes, trois à quatre emplacements pour le Vénérarbre et au moins un trajet qui relie chaque secteur au centre.

## Modifier une arène

Une arène est un assemblage de pièces. Chaque pièce est un GLB de `assets/arenes/<arène>/` qui porte son modèle **et** ses collisions : conteneur, plateau et grue aux Docks, galerie, rampes et îlots de colonnes dans la Mine, blocs et tremplins au Lac, citernes, édicules et panneaux sur les Toits. La scène `arenes/<arène>/<arène>.tscn` ne fait que les placer. Le sol de chaque arène est lui aussi une pièce : `Quai`, `Cuvette`, `Paysage` ou `Pieces/Terrasses`.

### Dans Godot : placer, déplacer, supprimer

Ouvrir la scène de l'arène. Les pièces sont rangées sous le nœud `Pieces`.

- Déplacer, tourner, supprimer ou dupliquer (Ctrl+D) un nœud : ses collisions suivent.
- Ajouter une pièce : glisser son GLB depuis `assets/arenes/<arène>/` sur `Pieces`.
- Les départs, cubes et emplacements du Vénérarbre sont les `Marker3D` des groupes `points_reapparition`, `points_cubes` et `emplacements_venerarbre`.

Le nombre de pièces ne coûte rien en jeu : au chargement, `arenes/fusion.gd` regroupe tous les modèles en un maillage par matériau, soit de 3 à 6 appels de dessin par arène. Le serveur et l'audit, sans rendu, gardent les pièces séparées. Un nœud qui bouge porte la métadonnée `fusion_exclue`, comme la flèche de la grue des Docks, enfant de `Pieces/Grue`.

### Dans Blender : changer la forme d'une pièce

1. Fichier > Importer > glTF 2.0, puis choisir le GLB de la pièce.
2. Les objets dont le nom finit par `-convcolonly` sont les volumes de collision, invisibles en jeu. Chacun devient une forme convexe : une boîte, un cylindre ou un prisme. Découper une forme creuse ou en L en plusieurs volumes. Les ajuster quand le modèle change.
3. Les couleurs sont des couleurs de sommets. Garder le nom du matériau : Godot le remplace par le matériau de l'arène (tableau ci-dessous).
4. Garder l'origine au pied de la pièce, là où elle se pose.
5. Fichier > Exporter > glTF 2.0 (.glb), même nom et même dossier, réglages par défaut. Godot réimporte la pièce et sa nouvelle collision.

Les scripts `outils/blender/<arène>/` ont produit les pièces. Les relancer réécrit les GLB, jamais leur placement dans la scène. Pour ne régénérer que certaines pièces, ajouter leur nom : `/snap/bin/blender -b --python outils/blender/docks/modeliser.py -- baril grue`. Une pièce retouchée à la main dans Blender ne doit plus être régénérée par le script.

Pour une **nouvelle** pièce, l'exporter dans `assets/arenes/<arène>/`, laisser Godot l'importer, puis relier son matériau :

```sh
python3 outils/lier_materiau.py "Peinture mate=res://arenes/docks/peinture.tres" -- goo-goo-kart/assets/arenes/docks/ma_piece.glb
godot --headless --path goo-goo-kart --import
```

Dans l'éditeur, on obtient le même résultat en double-cliquant sur le GLB (importation avancée) : choisir le matériau, cocher « Utiliser externe », indiquer la ressource, puis Réimporter.

| Arène | Matériau dans Blender | Ressource Godot |
|---|---|---|
| Docks | `Peinture mate` | `res://arenes/docks/peinture.tres` |
| Mine | `Pigments` | `res://arenes/mine/pigments.tres` |
| Lac | `Palette`, `Glace` (patinoire) | `res://arenes/lac/palette.tres`, `res://arenes/lac/glace.tres` |
| Toits | `Peinture`, `Neons`, `chaussée` | `res://arenes/toits/peinture.tres`, `neons.tres`, `revetement.tres` |

### Ce qui reste dans la scène ou dans le code

- Docks : les zones mouillées des deux flaques sont créées par `docks.gd` (`FLAQUES`, `RAYONS`), et leur dessin fait partie de `quai.glb`.
- Mine : les wagonnets sont animés par `mine.gd` le long du rail, en x.
- Lac : la glace (groupe `sol_glace`), la neige, l'eau et le fond du bassin sont des nœuds de `lac.tscn`. Chaque bloc de `Blocs` garde son `Declencheur` en enfant : il se déplace avec le bloc. L'ordre des blocs sert à la synchronisation de leur casse.
- Toits et Lac : `contourner()` dans `toits.gd` et `lac.gd` guide les bots selon des positions écrites en dur (passerelles, trou). Les mettre à jour si on déplace ces structures.
- Les métadonnées d'audit de la racine (`audit_rampes`, `audit_chutes`, `audit_circulation`, `audit_contour`) sont en coordonnées du monde : les corriger quand on déplace une rampe ou le bord du sol. Une pièce composée, comme le plateau des Docks ou la galerie de la Mine, déclare plutôt `audit_sondes` dans son propre repère, et ses sondes la suivent.

## Audit du catalogue

Importer le projet Godot, puis lancer les vérifications depuis la racine du dépôt.

```sh
nice -n 10 godot --headless --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_arenes.gd
nice -n 10 godot --headless --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_arenes.gd -- braquage
nice -n 10 python3 outils/essai_arenes_reseau.py
```

Le test parcourt toutes les scènes disponibles dans le catalogue. Ajouter `-- toits` ou `-- lac` pour contrôler uniquement la scène en cours de construction.

Renseigner ces métadonnées sur la racine de la scène, dans le repère du monde lorsque l’arène est instanciée à l’origine.

| Métadonnée | Valeur |
|---|---|
| `audit_contour` | `PackedVector2Array` des sommets X/Z du sol jouable, dans l’ordre du périmètre. |
| `audit_altitudes` | `Vector2(min, max)` des altitudes de recherche de sol. Valeur par défaut `(-0.2, 12)`. |
| `audit_bords_ouverts` | Dictionnaire indexé par segment du contour. Chaque valeur donne des intervalles normalisés `Vector2(début, fin)` où l’on peut sortir. |
| `audit_chutes` | Liste de `PackedVector3Array`, chacun composé d’un départ sur le sol et d’un point au-delà du bord. Ajouter un trajet par passe dangereuse. |
| `audit_rampes` | Liste des trajets en `PackedVector3Array`, de l’approche plane jusqu’après le sommet. Donner la hauteur atteinte à l’extrémité. |
| `audit_lots` | Pour un GLB fusionné, dictionnaire par chemin de nœud. Donner des `sondes` aux coordonnées X/Y/Z des dessus physiques attendus, et un texte `exceptions` qui décrit les éléments traversables. Placer au moins une sonde par élément solide. |
| `audit_circulation` | Facultatif. `traversee` contient les deux extrémités X/Z du trajet, `couloir` donne un rectangle X/Z, et `rotation` un triplet X/Z/rayon. Le contrôle utilise une dalle qui affleure à Y=0. |
| `audit_sondes` | Sur une pièce composée de `Pieces`, à la place d'un lot. `PackedVector3Array` des dessus physiques attendus, dans le repère de la pièce. Ses modèles sont exemptés du contrôle d'emprise générique. |

Pour un maillage ou une branche purement décorative, ajouter `audit_exception` sur le nœud avec un motif précis. Cela convient à l’eau, aux effets, aux marquages et aux éléments en dehors de l’espace accessible. Pour un MultiMesh créé en code, fournir ses transformations locales dans `audit_instances` en mode headless, où le serveur de rendu factice ne les restitue pas.

Le test contrôle le sol tous les mètres, les gardes tous les deux mètres, les repères, la collision des maillages et les trajectoires déclarées. Il lance le vrai kart à 28 m/s pour mettre les volumes à l’épreuve à deux fois la vitesse standard, face aux volumes dont il trouve un accès terrestre dégagé, vérifie le recul après choc, puis appelle le test de collision de la caméra en production. Une forme masquée par un autre volume ou visible seulement depuis un autre étage peut demander un contrôle dédié. Les tests de Docks et de Mine gardent les mesures de profil des rampes et, pour la Mine, les rayons de caméra vers les lisses.

### Toits du néon et Lac gelé

Tracer le contour de Toits autour des plateformes réellement conduisibles et vérifier les raccords du plateau de départ aux passerelles. Déclarer les sorties vers le vide et tester leur replacement depuis une trajectoire roulante. Fixer la hauteur des rayons autour des planchers des toits.

Pour Lac, inclure la glace dans le contour et donner aux îlots, rives, rochers et gardes leurs volumes propres. Sonder les transitions glace/berge. Si la glace modifie l’adhérence, mesurer son rayon séparément avant de retenir la même largeur de couloir que sur route sèche.

### Palais d'injustice

Le disque au nord du tapis marque le coup du juge. Le saut part du milieu de l'estrade. Ses deux côtés descendent vers le marbre, et une rampe latérale relie le box du jury au disque. Le pupitre arrondi se trouve au bout du tapis rouge. Les quatre bancs du public laissent 8,8 m entre les deux rangées, avec un cube à chaque extrémité de l’allée transversale.

Le plan des volumes se trouve dans `outils/blender/palais/plan.py`. Depuis la racine du dépôt, `blender -b --python outils/blender/palais/modeliser.py` reconstruit les maillages et `volumes.tscn`. Les repères de jeu et les sondes d'audit sont dans `palais.tscn`. Le moteur de combat applique les dégâts du marteau sur le serveur. Les clients animent le même mouvement d'après le temps restant.

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_arenes.gd -- palais
godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_palais.gd
python3 outils/essai_arenes_reseau.py palais
godot --audio-driver Dummy --path goo-goo-kart --resolution 1280x720 -s "$PWD/outils/blender/palais/capturer.gd" -- /tmp/rendus-palais
```

[Mesures de circulation, de combat et de rendu](../../captures/arenes/palais/mesures.md)
