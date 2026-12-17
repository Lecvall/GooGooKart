# Vinaigre Balzamik en T-pose et en kart

Le [guide de modification](../../design/persos/vinaigre/README.md) décrit le fichier Blender et l’atelier. Contrôles effectués avec Blender 5.3.1 et Godot 4.7.2 stable en GL Compatibility sous Xvfb et Mesa llvmpipe.

## Géométrie

| Mesure | Source Blender | GLB réimporté |
| --- | ---: | ---: |
| Maillages | 13 | 1 |
| Sommets | 10 160 | 12 832 |
| Sommets à plusieurs influences | 1 544 | 1 692 |
| Triangles | 18 808 | 18 808 |
| Os | 21 | 21 |

Les pieds touchent le sol au repos. Les bras sont horizontaux à 0,810 m et la hauteur totale atteint 1,412 m. Chaque sommet a un à quatre poids normalisés. Le GLB a deux surfaces et des sommets supplémentaires aux discontinuités des attributs.

Le test compare 77 états, soit le repos, la conduite et les 25 images de chaque virage et de la marche. La distance maximale d’un sommet du GLB au sommet de la source le plus proche atteint 0,00074 mm. Sur le GLB, 11 419 sommets se déplacent de plus de 3 cm pendant le premier quart de la marche et 9 912 entre les deux braquages maximaux.

La marche revient à sa première géométrie et le pied en appui reste à moins de 2 mm du sol. Les virages démarrent en conduite et les chevilles restent fixes. Le test d’intersection sur la source ne relève aucun croisement des bras ou mains avec la jambe ou le pied du même côté sur les images vérifiées.

Le générateur refuse la réécriture sans option explicite. Une reconstruction dans un dossier séparé et un réexport de la source livrée produisent le même GLB octet pour octet. La somme SHA-256 du fichier Blender reste inchangée après export.

## Rendu et conduite

Les captures ont été examinées de [face](01-face.png), de [dos](02-dos.png), avec le [squelette](03-squelette.png), en [marche](04-marche.png), en [conduite](05-conduite.png), au [volant](06-volant.png), en virages [gauche](07-gauche.png) et [droite](08-droite.png), en [flexion sans kart](09-flexion.png), en [portrait](10-portrait.png), dans [Blender](11-blender.png) et depuis [l’arrière du kart](12-poursuite.png).

Les poignets saisissent le haut de la jante, avec les coudes relevés et les bottines écartées du train de roulement. Les UV de la chapka, le duvet et le relief de la laine sont conservés. Le test vérifie les deux textures et le défilement du morphing `Avance` en simulant la vitesse dans le vrai kart. `chenilles.glb` et `kart_vinaigre.gd` restent inchangés.

Le test Godot commun aux deux pilotes termine sans échec. Il vérifie les liaisons, la boucle, les couleurs de sommets, les matériaux, les braquages complets et intermédiaires, le retour au centre, les prises et le suivi de la tête avec un casque à 104 %. Le script `pilote_margeniol_vinaigre.gd` compense le roulis déjà encodé dans les clips et applique le regard du marqueur `Body/Driver/Head` à l’os `Tete`.

## Rejouer les contrôles

Depuis la racine, après réexport et import Godot.

```sh
/snap/bin/blender -b design/persos/vinaigre/vinaigre.blend -t 3 --python-exit-code 1 -P outils/blender/margeniol/verifier_rig.py
godot --headless --path goo-goo-kart -s ../outils/blender/margeniol/verifier_rig.gd
xvfb-run -a -s '-screen 0 1600x1000x24' godot --display-driver x11 --audio-driver Dummy --path goo-goo-kart --resolution 1280x800 --fixed-fps 30 -s ../outils/blender/margeniol/capturer_rig.gd -- vinaigre "$PWD/captures/vinaigre-rig"
```

## Limites et compatibilité

Le visage et les doigts sont fixes. La carapace rigide limite l’amplitude des épaules vers l’arrière et la chapka frôle les épaules en virage. Le contact avec le siège et la prise du volant utilisent des volumes qui se recouvrent. Les branches du volant restent solidaires du châssis. Les poses extrêmes de danse et le transfert vers un autre personnage n’ont pas été validés.

La seule extraction externe de la tête identifiée concerne `effets/pilote_a_pied.gd`. La scène `karts/visual/modele_vinaigre_rigide.tscn` reprend à l’identique la version initiale avec `Buste` et `Head/Visage`. La scène de conduite utilise désormais un marqueur de tête. Le raccord de la scène rigide et la validation du mode à pied relèvent de l’intégration commune.
