# Validation de Rémy Gerbe-bille

Blender 5.3.1 et Godot 4.7.2 stable, GL Compatibility sous Xvfb avec Mesa llvmpipe. [Guide d’édition et d’import](../../design/persos/remy/README.md).

## Géométrie

| Mesure | Source Blender | GLB réimporté |
| --- | ---: | ---: |
| Armature | 24 os | 24 os |
| Maillages | 17 | 1 (1 surface) |
| Sommets | 7 599 | 7 865 |
| Sommets à influences multiples | 1 518 | 1 450 |
| Triangles | 14 870 | 14 870 |

Les bras sont horizontaux à 0,789 m et les pieds à 0 m, pour une hauteur de 1,487 m. Tous les sommets sont pondérés, avec une à quatre influences normalisées. La séparation des surfaces et des attributs modifie le nombre de sommets après export.

La comparaison porte sur 17 états, repos compris. La distance maximale d’un sommet déformé du GLB au sommet le plus proche de la source est inférieure à 0,001 mm. Sur le GLB, 6 787 sommets se déplacent de plus de 3 cm pendant le premier quart de la marche et 5 918 entre les deux braquages maximaux.

Les neuf échantillons de marche restent à moins de 0,6 mm du sol. Le cycle se referme et chaque virage commence dans la pose de conduite. Les chevilles gardent leurs appuis et les deux mains rencontrent la zone de la jante, modélisée pour le contrôle par un cercle de rayon 11,5 cm incliné à 22°. Le test d’intersection des triangles ne détecte aucun croisement du bras ou de la main avec la jambe du même côté sur les poses vérifiées.

## Inspection et intégration

Les captures ont été examinées après correction de la trajectoire de la queue au-dessus du dossier. Ouvrir la [source dans Blender](10-blender.png), la [face](01-face.png), le [dos](02-dos.png), le [squelette](03-squelette.png), la [marche](04-marche.png), la [conduite](05-conduite.png), le [volant](06-volant.png), les virages [gauche](07-gauche.png) et [droite](08-droite.png), ou la [flexion sans kart](09-flexion.png).

Le test Godot passe avec KartRig, de la conduite aux deux braquages puis au retour au centre. Il contrôle les liaisons du skin, la boucle, les matériaux externes, les appuis, les poignets et la transformation de tête avec un casque à 104 %. Le médaillon est présent sur le kart. Un second export reproduit les mêmes sommes SHA-256 du GLB et de la source. Le générateur initial refuse de remplacer la source sans option explicite.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 design/persos/remy/remy.blend -P outils/blender/remy_dj/verifier_rig.py
/home/tomda/.local/bin/godot --headless --path goo-goo-kart -s ../outils/blender/remy_dj/verifier_rig.gd
xvfb-run -a -s '-screen 0 1600x1000x24' /home/tomda/.local/bin/godot --path goo-goo-kart --display-driver x11 --audio-driver Dummy --resolution 1280x800 --fixed-fps 30 -s ../outils/blender/remy_dj/capturer_rig.gd -- remy "$PWD/captures/remy-rig"
```

## Limites

Le visage et les doigts sont fixes. La souris et la toque suivent la tête. La queue est animée par clés. Les doigts enveloppent la jante fixe du châssis avec un recouvrement local. Les appuis peuvent glisser pendant les amplitudes supplémentaires de danse. Il n’y a pas de validation de transfert vers un autre squelette.

La copie `modele_remy_rigide.tscn` est identique à la scène antérieure et conserve `Head/Tete` sous `Body/Driver`. Le [contrôle commun de Vénérarbre](../pilotes-rigs/validation.md) confirme le raccord au mode à pied indépendant.
