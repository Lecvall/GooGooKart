# Validation de DJ Alpinus

Blender 5.3.1 et Godot 4.7.2 stable, GL Compatibility sous Xvfb avec Mesa llvmpipe. [Guide d’édition et d’import](../../design/persos/dj_alpinus/README.md).

## Géométrie

| Mesure | Source Blender | GLB réimporté |
| --- | ---: | ---: |
| Armature | 21 os | 21 os |
| Maillages | 15 | 1 (4 surfaces) |
| Sommets | 10 293 | 13 513 |
| Sommets à influences multiples | 2 179 | 3 237 |
| Triangles | 18 854 | 18 854 |

Les bras sont horizontaux à 0,939 m et les pieds à 0 m, pour une hauteur de 1,457 m. Tous les sommets sont pondérés, avec une à quatre influences normalisées. La séparation des surfaces et des attributs modifie le nombre de sommets après export.

La comparaison porte sur 17 états, repos compris. La distance maximale d’un sommet déformé du GLB au sommet le plus proche de la source est inférieure à 0,008 mm. Sur le GLB, 13 052 sommets se déplacent de plus de 3 cm pendant le premier quart de la marche et 10 708 entre les deux braquages maximaux.

Les neuf échantillons de marche restent à moins de 0,5 mm du sol. Le cycle se referme et chaque virage commence dans la pose de conduite. Les chevilles gardent leurs appuis et les deux mains rencontrent la zone de la jante, modélisée pour le contrôle par un cercle de rayon 11,5 cm incliné à 22°. Le test d’intersection des triangles ne détecte aucun croisement du bras ou de la main avec la jambe du même côté sur les poses vérifiées.

## Inspection et intégration

Les captures ont été examinées après correction de la hauteur des coudes, du dégagement des genoux et de la lisibilité de la fourrure et des reflets. Ouvrir la [source dans Blender](10-blender.png), la [face](01-face.png), le [dos](02-dos.png), le [squelette](03-squelette.png), la [marche](04-marche.png), la [conduite](05-conduite.png), le [volant](06-volant.png), les virages [gauche](07-gauche.png) et [droite](08-droite.png), ou la [flexion sans kart](09-flexion.png).

Le test Godot passe avec KartRig, de la conduite aux deux braquages puis au retour au centre. Il contrôle les liaisons du skin, la boucle, les matériaux externes, les appuis, les poignets et la transformation de tête avec un casque à 104 %. Le déplacement initial du tic atteint 13,125 mm au premier quart de période puis revient au pivot. Le pelage triplanaire, les verres et l’or ont des surfaces dédiées. Le visage garde les valeurs peintes de l’original. Les trois bruns du corps sont dérivés du modèle historique pour retrouver les tons de [la référence](../../design/persos/dj_alpinus/reference.webp) et du [portrait](../../goo-goo-kart/ui/vitrine/pilotes/dj_alpinus.webp). Le test vérifie la référence à `pelage.png`, la projection triplanaire et la dominante brune des couleurs de sommets. Les dix captures ont été renouvelées après cette correction. Un second export reproduit les mêmes sommes SHA-256 du GLB et de la source. Le générateur initial refuse de remplacer la source sans option explicite.

```sh
/snap/bin/blender -b -t 3 --python-exit-code 1 design/persos/dj_alpinus/dj_alpinus.blend -P outils/blender/remy_dj/verifier_rig.py
/home/tomda/.local/bin/godot --headless --path goo-goo-kart -s ../outils/blender/remy_dj/verifier_rig.gd
xvfb-run -a -s '-screen 0 1600x1000x24' /home/tomda/.local/bin/godot --path goo-goo-kart --display-driver x11 --audio-driver Dummy --resolution 1280x800 --fixed-fps 30 -s ../outils/blender/remy_dj/capturer_rig.gd -- dj_alpinus "$PWD/captures/dj_alpinus-rig"
```

## Limites

Le visage et les doigts sont fixes. Le skateboard et les lunettes suivent la tête, le pendentif suit le buste sans simulation. Le tic est appliqué en jeu et dans la conduite de l’atelier. Les doigts enveloppent la jante fixe du châssis avec un recouvrement local. Les appuis peuvent glisser pendant les amplitudes supplémentaires de danse. Il n’y a pas de validation de transfert vers un autre squelette.

La copie `modele_dj_alpinus_rigide.tscn` est identique à la scène antérieure et conserve `Head/Lunettes` et `Bijou` sous `Body/Driver`. Le [contrôle commun de Vénérarbre](../pilotes-rigs/validation.md) confirme le raccord au mode à pied indépendant.
