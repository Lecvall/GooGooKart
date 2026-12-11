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

Pour un maillage ou une branche purement décorative, ajouter `audit_exception` sur le nœud avec un motif précis. Cela convient à l’eau, aux effets, aux marquages et aux éléments en dehors de l’espace accessible. Pour un MultiMesh créé en code, fournir ses transformations locales dans `audit_instances` en mode headless, où le serveur de rendu factice ne les restitue pas.

Le test contrôle le sol tous les mètres, les gardes tous les deux mètres, les repères, la collision des maillages et les trajectoires déclarées. Il lance le vrai kart à 28 m/s pour mettre les volumes à l’épreuve à deux fois la vitesse standard, face aux volumes dont il trouve un accès terrestre dégagé, vérifie le recul après choc, puis appelle le test de collision de la caméra en production. Une forme masquée par un autre volume ou visible seulement depuis un autre étage peut demander un contrôle dédié. Les tests de Docks et de Mine gardent les mesures de profil des rampes et, pour la Mine, les rayons de caméra vers les lisses.

### Toits du néon et Lac gelé

Tracer le contour de Toits autour des plateformes réellement conduisibles et vérifier les raccords du plateau de départ aux passerelles. Déclarer les sorties vers le vide et tester leur replacement depuis une trajectoire roulante. Fixer la hauteur des rayons autour des planchers des toits.

Pour Lac, inclure la glace dans le contour et donner aux îlots, rives, rochers et gardes leurs volumes propres. Sonder les transitions glace/berge. Si la glace modifie l’adhérence, mesurer son rayon séparément avant de retenir la même largeur de couloir que sur route sèche.
