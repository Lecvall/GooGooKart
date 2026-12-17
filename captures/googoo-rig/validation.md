# Vérification du pilote GooGoo

Blender 5.3.1 et Godot 4.7.2 stable, rendu GL Compatibility sous Xvfb avec Mesa llvmpipe. Les commandes partent de la racine du dépôt.

## Géométrie et déformations

- [Source ouverte dans Blender](11-blender.png) en T-pose, bras horizontaux à 0,906 m et semelles à 0 m. Hauteur de 1,646 m, 22 os et 21 maillages. Les 10 624 sommets ont des poids normalisés dont 1 200 avec plusieurs influences.
- GLB réimporté dans une scène vierge avec une armature, un maillage, deux surfaces et 21 008 triangles. Les coutures de la palette portent le nombre de sommets à 11 356. Aucun sommet sans poids.
- Comparaison de la géométrie déformée sur 17 états, repos compris. La distance maximale d’un sommet du GLB au sommet le plus proche de la source est inférieure à 0,001 mm. Sur le GLB, 10 245 sommets se déplacent de plus de 3 cm pendant le premier quart de la marche et 8 722 entre les deux braquages maximaux.
- La marche boucle sur la même géométrie et le pied d’appui reste à moins de 2 mm du sol sur les neuf échantillons. Aucun croisement bras ou main avec la jambe du même côté sur les poses vérifiées. Les virages commencent en conduite et les chevilles restent fixes.

```sh
/snap/bin/blender -b design/persos/googoo/googoo.blend --python-exit-code 1 -P outils/blender/googoo/verifier.py
godot --headless --path goo-goo-kart -s ../outils/blender/googoo/verifier.gd
```

## Jeu et atelier

Le test Godot a enchaîné conduite, gauche, droite et retour au centre avec KartRig. Les liaisons, la boucle, les appuis, la distance des poignets à la jante et l’alignement du jet avec le pivot de tête passent, y compris avec un casque à 104 %. La barre d’appui est propre à ce kart. Les images montrent la [face](01-face.png), le [dos](02-dos.png), le [squelette](03-squelette.png), la [marche](04-marche.png), la [conduite](05-conduite.png), le [volant](06-volant.png), les virages [gauche](07-gauche.png) et [droite](08-droite.png), la [flexion](09-flexion.png) et [l’accueil du jeu](10-accueil.png).

```sh
godot --path goo-goo-kart res://tests/atelier_googoo.tscn
xvfb-run -a -s '-screen 0 1600x1000x24' godot --display-driver x11 --audio-driver Dummy --path goo-goo-kart --resolution 1280x800 --fixed-fps 30 -s ../outils/blender/googoo/capturer.gd -- "$PWD/captures/googoo-rig"
for test in essai_livrees_medailles essai_animation_venerarbre essai_navigation_menu essai_kart
do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless --path goo-goo-kart -s "res://tests/$test.gd"
done
```

Les quatre essais se terminent sans échec, avec 550 vérifications de livrées, les huit pilotes à pied, 199 contrôles de navigation et un kart restant au sol sur 18,67 m.

## Limites

Le visage, les doigts repliés et la forme du jet sont fixes et suivent leurs os respectifs. Les gouttes de la vitrine restent animées. Les mains sont calées sur le volant intégré au châssis, dont les branches restent fixes. La danse peut dépasser l’amplitude des virages et décaler les appuis. Les contrôles portent sur ce personnage et ce kart, sans validation du transfert vers un autre squelette.
