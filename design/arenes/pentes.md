# Montée des pentes, 12 décembre 2026

Branche : `kitoutou999/pentes`. Godot 4.7.2, Jolt, pas physique de 60 Hz,
kart standard du jeu, sans turbo. Référence avant correction : version de
`karts/kart.gd` à HEAD au début de la tâche, incluant c28955d.

## Capacité du kart

Le banc construit un plat, une rampe droite longue de 12 m et un plateau.
Il mesure chaque degré de 0 à 65, avec trois départs : arrêté 2 m avant le pied,
lancé à 14 m/s au même endroit, puis arrêté sur la pente à 35 % de sa longueur
après une réception de 1,5 s sans accélérer. Le franchissement demande de dépasser
la fin de 0,5 m et d'atteindre son altitude, avec une tolérance de 0,1 m.

| Mesure | Avant | Après |
|---|---:|---:|
| Limite physique, montée autorisée en prenant jusqu'à 30 s, arrêté et lancé | 55° | 55° |
| Plus grand angle franchi en 5 s, arrêté avant le pied | 43° | 54° |
| Plus grand angle franchi en 5 s, lancé à 14 m/s | 53° | 54° |
| Plus grand angle franchi en 5 s, reprise à l'arrêt sur la pente | 40° | 54° |
| Vitesse au franchissement sur le plat, départ arrêté | 13,85 m/s | 13,85 m/s |

À partir de 34°, la capsule horizontale porte par son nez alors que le rayon
central ne trouve plus le sol sous le pivot. Le kart alterne contact et chute,
subit de la gravité et perd sa vitesse. À 50°, le départ arrêté progresse encore
lentement : il ne faut donc pas confondre l'échec du délai de 5 s avec une limite
géométrique absolue. Un essai prolongé confirme 55° franchissables avant correction,
mais 56° infranchissables. La frontière exacte à 55° reste sensible aux arrondis ;
54° constitue la limite de fonctionnement rapide vérifiée après correction.

| Réglage ou comportement du kart | Avant | Après |
|---|---|---|
| Angle maximal de sol | 55° | 55°, inchangé |
| Sonde centrale / collage | 0,30 m / 0,35 m | Inchangés |
| Continuité d'appui quand le rayon manque le sol | Aucune | Test du volume à 0,05 m sous la capsule, seulement sur le même plan (produit des normales > 0,999) |
| Normale ignorée par les chocs contre les murs | Y > 0,6, soit environ 53,13° | Y > cos(55°), cohérent avec le sol |
| Accélération / vitesse maximale / adhérence standard | 17,5 m/s² / 14 m/s / 9 s⁻¹ | Inchangées |
| Gravité du saut / chute / poussée en descente | 60 / 30 / 20 m/s² | Inchangées |

Le test volumique ne peut prolonger qu'un appui existant et exige une normale
roulable presque identique. Il ne fait pas atterrir un kart déjà en vol, ne
franchit pas les murs et conserve la sortie des tremplins. Aucune règle réseau
ni attribution d'autorité n'est modifiée.

## Audit des six scènes réellement instanciées

Le mode `audit` triangule chaque `CollisionShape3D` statique actif de la couche
décor, applique sa transformation mondiale et mesure `acos(abs(normale.y))`.
Un rayon de contrôle au barycentre élimine les faces internes et les dessous.
Le CSV complet contient aussi les faces obliques des obstacles ; elles sont
distinguées des voies de circulation ci-dessous. Les positions sont en mètres,
dans le repère mondial de l'arène à l'origine.

| Arène | Surfaces de circulation et positions | Angle avant | Angle après | Surfaces au-delà de 55° |
|---|---|---:|---:|---|
| Essai | Rampe, pied (9 ; 0 ; 0), sommet (25 ; 2,6 ; 0) ; X de 9 à 25, Z de -4 à 4 | 9,23° | 9,23° | Aucune |
| Docks | Plateau à X=-38, de Z=-2,09 à -14,63, altitude 0 à 2 | 9,06° | 9,06° | Aucune voie ; flancs des cinq Jersey : 79,70 à 87,04° |
| Mine | Deux tabliers centrés à X=±31,578947, de Z=-6,9643 à -23,6786, altitude 0 à 4 | 13,46° | 13,46° | Aucune voie ; flancs des quatre lisses : 76,65° |
| Toits | Passerelles de (±20,0,4) à (±27,4,-14) ; tremplins de X=±8,5 à ∓2, aux Z=-21,6 et -31,4 | 12,53° / 17,95° | Inchangés | Aucune ; la coupole de parabole atteint 41,51°, hors circulation |
| Lac | Sols de glace et neige plans ; aucun tremplin instancié dans `lac.tscn` à cette révision | 0° | 0° | Aucune voie ; les quatre blocs destructibles ont des flancs et biseaux de 46,57 à 87,69° |
| Palais | Tribune droite, autour de (43,2,3) | Jusqu'à 16,60° | Jusqu'à 16,60° | Aucune sur ces accès |
| Palais | Nez frontal et épaules de l'estrade, X entre -9 et 9, près de Z=-27 à -23 | **81,43° maximum** | **38,18° maximum** | **84 triangles avant, aucun après** |

Les 84 triangles roulables excédant 55° sont tous dans `Volumes/Estrade`.
Leurs barycentres avant correction occupent X=[-7,66667 ; 7,66667],
Y=[0,11340 ; 2,88660], Z=[-26,91110 ; -22,91837], angles=[56,05559 ; 81,42994].
[pentes.csv](pentes.csv) donne chaque position et angle avant/après, sans
regrouper les triangles. Le maximum de l'ensemble de l'estrade après correction
est 38,18324°, en dessous même des 40° de reprise rapide mesurés avant correction.

Seuls la profondeur minimale du nez (0,8 -> 6 m), son visuel `salle.glb` et sa
collision générée ont changé. Hauteur de l'estrade : 3 m, inchangée. Le graphe du
Palais ne contient plus le segment artificiel (-9,-25) -> (9,-25) qui interdisait
aux bots la montée frontale. Aucun placement de scène n'a été déplacé et aucun
autre modèle d'arène n'a été réexporté.

Ces scènes ne contiennent pas d'escalier à contremarches physiques séparées.
Le platelage à 26 sections de chaque rampe de la Mine possède un tablier de
collision continu ; son franchissement reste vérifié. Aucun mécanisme générique
pour monter des marches ou grimper des parois n'a été ajouté.

## Preuves et commandes

```sh
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --import
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_pentes.gd
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_pentes.gd -- mesure
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_pentes.gd -- limite
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_pentes.gd -- audit /tmp/pentes-faces.csv
```

| Essai lancé | Résultat |
|---|---|
| Import, puis réimport après Blender | OK ; métadonnées parasites de la Mine restaurées fichier par fichier |
| `essai_pentes.gd` | **Code 0** : 21 cas synthétiques (7 angles, 3 départs), puis 54 montées sur les arènes |
| Modes `mesure`, `limite`, `audit` | Code 0 ; mesures avant/après, limite et totalité des collisions contrôlées |
| `essai_palais.gd` | **Code 0** : marteau, protections, réception du saut et sept accès historiques |
| `essai_docks.gd` | **Code 0** : rampe et flaque |
| `essai_kart.gd` | **Code 0** : 18,67 m en 2 s, altitude minimale 0, au sol |
| `essai_toits.gd` | Code 1, même résultat avec le kart original : un groupe de couverts encombre le centre ; les sauts léger/standard/lourd et 174 impacts passent |
| `essai_mine.gd` | Code 1 : 12 contrôles latéraux de lisses échouent ; ce test ne charge pas de Kart et aucune géométrie de la Mine n'a changé ; les hauteurs des rampes passent |
| `essai_arenes.gd -- palais` | Code 1, mêmes quatre erreurs avec les collisions originales : Depart3 obstrué, couloir à (32,18), deux anciennes sondes du maillage à (43,1,-14) et (43,1,20) ; 46 volumes percutés, accès parcourus |
| `git diff --check` | OK |

Les 54 montées utilisent les scènes du jeu et un kart avec accélérateur constant,
puis le véritable `bots/conduite.gd` dans une partie serveur, sans surcharger ses
décisions. Un seul cube cible est disponible à l'arrivée, les pouvoirs et dangers
dynamiques sont suspendus pour isoler la montée. Aucun saut, turbo ou replacement
n'est autorisé pour réussir. Au Palais, 13 lignes frontales (X=-9,-8,-7,-6,-5,-3,
0,3,5,6,7,8,9) et les sept accès latéraux passent avec les deux pilotes.
Les deux rampes de la Mine, celle des Docks, celle d'Essai et les deux passerelles
des Toits passent également avec les deux pilotes. Le pilote inactif est retiré
de la couche de collision pour ne pas stationner dans l'arrivée suivante.

Limites : les bots contournent volontairement les sauts entre toits ; seuls les
karts testent ces deux tremplins, et leur politique de navigation est conservée.
Le Lac actuel n'a pas d'accès incliné roulable à parcourir. Les défauts statiques
préexistants des essais plus larges sont laissés à leur tâche respective. Pas
d'export web, de déploiement, de push ou de fusion réalisés.
