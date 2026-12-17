# Validation de Aléatoire

Blender 5.3.1 et Godot 4.7.2, rendu GL Compatibility sous Xvfb avec Mesa llvmpipe. [Guide d’édition](../../design/persos/aleatoire/README.md).

## Géométrie

| Mesure | Résultat |
| --- | --- |
| Repos | Hauteur de 1,4590 m, bras horizontaux à 0,889 m, semelles à 0 m |
| Source | 22 os, 14 maillages, 5 270 sommets dont 828 avec plusieurs influences |
| GLB réimporté | 22 os, 19 500 sommets, 10 016 triangles |
| Déplacement de plus de 3 cm dans le GLB | 14 434 sommets au premier quart de la marche, 15 281 entre les braquages maximaux |
| Écart maximal du GLB au sommet source le plus proche | 0,00045 mm sur 41 états |

Le contrôle couvre le repos, la conduite, sept poses par virage et les 25 images de marche. Les poids sont normalisés. Le pied d’appui reste à moins de 2 mm du sol. Les deux virages débutent en conduite et la marche boucle sur la même géométrie. Aucun croisement entre maillage du bras ou de la main et jambe du même côté dans les états testés. Le générateur a refusé la réécriture sans option et le SHA-256 de la source est resté identique après réexport.

## Contrôle visuel et jeu

[Face](01-face.png) · [dos](02-dos.png) · [squelette](03-squelette.png) · [marche](04-marche.png) · [conduite](05-conduite.png) · [volant](06-volant.png) · [gauche](07-gauche.png) · [droite](08-droite.png) · [flexion](09-flexion.png)

Le test Godot vérifie les liaisons, la boucle, les appuis et la prise du volant en ligne droite, à mi-course et en butée des deux côtés. L’os `Tete` suit le marqueur `Body/Driver/Head`, y compris avec un casque à 104 %. Le test des livrées a passé 549 vérifications sur les huit pilotes et le modèle par défaut.

Le GLB contient deux maillages. Le [portrait en relief](10-relief.png) reprend le bûcheron sur la face avant et un dos reconstitué en huit gris. La séparation des faces plates et des couleurs augmente le nombre de sommets du GLB. En course, le corps reste en 3D et la tête utilise les dessins détourés sur l’os du crâne. La première découpe laissait voir des épaules et des mains du sprite. Les contours suivent désormais chaque visage.

Le [portrait](11-portrait.png) et le [brouillage](12-brouillage.png) gardent la planche, les salves de 80 ms et le changement de personnage selon l’angle. Les huit vues sont [face](lac/00_avant.png), [avant droite](lac/01_avant_droite.png), [droite](lac/02_droite.png), [arrière droite](lac/03_arriere_droite.png), [dos](lac/04_arriere.png), [arrière gauche](lac/05_arriere_gauche.png), [gauche](lac/06_gauche.png) et [avant gauche](lac/07_avant_gauche.png).

Le corps à carreaux reste le même dans les huit secteurs et les parasites sont limités à la tête. Le regard peut maintenant changer le secteur en virage. Les dessins restent plans et se raccourcissent vus du dessus. Le chemin `Body/Driver/Pilote` fournit encore `faces` et `secteur` à l’outil du lac. Les huit orientations, puis 144 images du tour animé, ont été produites sans erreur.

```sh
xvfb-run -a godot --display-driver x11 --audio-driver Dummy --path goo-goo-kart --resolution 960x540 --fixed-fps 30 -s ../outils/aleatoire/capturer.gd -- /tmp/aleatoire-lac
xvfb-run -a godot --display-driver x11 --audio-driver Dummy --path goo-goo-kart --resolution 480x270 --fixed-fps 25 -s ../outils/aleatoire/capturer.gd -- /tmp/aleatoire-tour --brouillage
```

## Reproduire les contrôles

Après réexport et import depuis la racine du dépôt, lancer les commandes suivantes.

```sh
/snap/bin/blender -b design/persos/aleatoire/aleatoire.blend -t 3 --python-exit-code 1 -P outils/blender/hmigo/verifier_rig.py
godot --headless --path goo-goo-kart -s ../outils/blender/hmigo/verifier_rig.gd
godot --headless --path goo-goo-kart -s res://tests/essai_livrees_medailles.gd
godot --headless --path goo-goo-kart -s res://tests/essai_animation_venerarbre.gd
xvfb-run -a -s '-screen 0 1600x1000x24' godot --display-driver x11 --audio-driver Dummy --path goo-goo-kart --resolution 1280x800 --fixed-fps 30 -s ../outils/blender/hmigo/capturer_rig.gd -- aleatoire "$PWD/captures/aleatoire-rig"
```

## Périmètre

Le volant du châssis reste fixe. La danse peut dépasser l’amplitude des clips. Le transfert des animations sur un autre squelette n’a pas été testé. La marche de l’atelier est indépendante du mode à pied de Vénérarbre. Le raccord global prélève la tête et le nœud `Pilote` dans `karts/visual/modele_aleatoire_rigide.tscn`. Le test d’animation à pied est passé sur les huit pilotes après ce raccord, avec une hauteur de 1,750 m pour chacun.
