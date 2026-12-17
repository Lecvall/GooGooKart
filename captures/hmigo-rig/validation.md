# Validation de Hmigo

Blender 5.3.1 et Godot 4.7.2, rendu GL Compatibility sous Xvfb avec Mesa llvmpipe. [Guide d’édition](../../design/persos/hmigo/README.md).

## Géométrie

| Mesure | Résultat |
| --- | --- |
| Repos | Hauteur de 1,7454 m, bras horizontaux à 0,906 m, semelles à 0 m |
| Source | 22 os, 18 maillages, 8 688 sommets dont 984 avec plusieurs influences |
| GLB réimporté | 22 os, 9 088 sommets, 17 196 triangles |
| Déplacement de plus de 3 cm dans le GLB | 8 363 sommets au premier quart de la marche, 6 934 entre les braquages maximaux |
| Écart maximal du GLB au sommet source le plus proche | 0,00049 mm sur 41 états |

Le contrôle couvre le repos, la conduite, sept poses par virage et les 25 images de marche. Les poids sont normalisés. Le pied d’appui reste à moins de 2 mm du sol. Les deux virages débutent en conduite et la marche boucle sur la même géométrie. Aucun croisement entre maillage du bras ou de la main et jambe du même côté dans les états testés. Le générateur a refusé la réécriture sans option et le SHA-256 de la source est resté identique après réexport.

## Contrôle visuel et jeu

[Face](01-face.png) · [dos](02-dos.png) · [squelette](03-squelette.png) · [marche](04-marche.png) · [conduite](05-conduite.png) · [volant](06-volant.png) · [gauche](07-gauche.png) · [droite](08-droite.png) · [flexion](09-flexion.png)

Le test Godot vérifie les liaisons, la boucle, les appuis et la prise du volant en ligne droite, à mi-course et en butée des deux côtés. L’os `Tete` suit le marqueur `Body/Driver/Head`, y compris avec un casque à 104 %. Le test des livrées a passé 549 vérifications sur les huit pilotes et le modèle par défaut.

Le premier essai faisait toucher le genou par la manche et le dossier traversait le pull. Le pilote avance de 10 cm, les coudes sont relevés et la prise des gants monte de 12 mm. Les segments de 22,6 et 23,2 cm conservent les longueurs de référence à moins d’un millimètre.

La [capture d’extension](10-extension.png) superpose la scène de pouvoir d’origine au kart avec une longueur de 2,45 m. Les mains de conduite restent sur le volant comme auparavant. Le contrôle automatique porte les deux manches à 1 m, 7 m puis 2 m et vérifie que les gants gardent leur volume. L’ancienne scène `pilote_hmigo.tscn` et sa sculpture procédurale restent accessibles dans la copie rigide.

## Reproduire les contrôles

Après réexport et import depuis la racine du dépôt, lancer les commandes suivantes.

```sh
/snap/bin/blender -b design/persos/hmigo/hmigo.blend -t 3 --python-exit-code 1 -P outils/blender/hmigo/verifier_rig.py
godot --headless --path goo-goo-kart -s ../outils/blender/hmigo/verifier_rig.gd
godot --headless --path goo-goo-kart -s res://tests/essai_livrees_medailles.gd
godot --headless --path goo-goo-kart -s res://tests/essai_animation_venerarbre.gd
xvfb-run -a -s '-screen 0 1600x1000x24' godot --display-driver x11 --audio-driver Dummy --path goo-goo-kart --resolution 1280x800 --fixed-fps 30 -s ../outils/blender/hmigo/capturer_rig.gd -- hmigo "$PWD/captures/hmigo-rig"
```

## Périmètre

Le volant du châssis reste fixe. La danse peut dépasser l’amplitude des clips. Le transfert des animations sur un autre squelette n’a pas été testé. La marche de l’atelier est indépendante du mode à pied de Vénérarbre. Le raccord global prélève la tête dans `karts/visual/modele_hmigo_rigide.tscn`. Le test d’animation à pied est passé sur les huit pilotes après ce raccord, avec une hauteur de 1,750 m pour chacun.
