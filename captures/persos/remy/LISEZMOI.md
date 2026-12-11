# Rémy Gerbe-bille

La [planche de comparaison](comparaison.webp) reprend la caméra de poursuite et les trois vues de la [fiche originale](../../../design/persos/remy/fiche.webp). Les vues de face et de trois quarts reprennent les poses frontales de la fiche pour la comparaison. Le portrait du menu cadre le visage par-dessus le dos du personnage. La pose debout montre la veste croisée, les pieds à trois doigts, les tortillons d’odeur et la cuillère. Au volant, les bras se replient autour du volant et la queue contourne le dossier. Le médaillon du capot porte le chiffre 2 et une cuillère dessinés pour ce kart.

## Modèle et coût

| Pièce | Triangles du GLB au niveau le plus détaillé | Surfaces |
|---|---:|---:|
| Corps assis | 2 876 | 1 |
| Tête, toque et rat | 5 078 | 1 |
| Pilote complet au volant | **7 954** | **2** |
| Miniature entière pour les deux pouvoirs | **1 946** | **1** |

Blender assemble les volumes à partir de sections de maillage. Une même matière Godot lit la couleur des sommets de la fourrure, du tissu, du bois, des yeux et des dents. Le médaillon ajoute deux triangles au châssis et une texture de 128 × 128 px. Les portraits de 96 et 442 px reprennent le ciel, les collines et le cadre crème du menu.

Le pilote utilise le châssis commun et le décalage d’assise de GooGoo. La tête regarde en permanence derrière le kart. Une rotation de 180° sur le modèle de tête, sous le pivot animé du cou, conserve cette orientation même lorsque le rig incline le corps et anime le regard en virage. Les deux scènes d’effet partagent une miniature debout dont la tête est également retournée de 180°. Pendant le vol, le corps penche vers la trajectoire. Perché sur le kart adverse, Rémy regarde vers la caméra du conducteur. Le préchauffage existant instancie le kart sélectionné et les scènes de pouvoir.

## Interprétation du dessin

La fiche au crayon laisse les couleurs ouvertes. La fourrure est ocre, les oreilles et les doigts tirent sur le rose, et la toque et la veste sont blanc cassé. Le petit objet à la bouche est un cure-dent. Les trois vues montrent des ustensiles différents, la pose debout retient la cuillère en bois. Les jambes sont repliées pour rejoindre le pédalier du kart de l’équipe. Le petit rat passe le nez au bord de la toque et reste très discret à la distance de poursuite.

## Vérifications

La [poursuite](poursuite.png) utilise le même kart et la même caméra que la partie. Le [sélecteur de pilote](vitrine.png) affiche le portrait retourné. Le scénario réseau à deux clients a produit les captures du [projectile](missile.png) et de [Rémy perché](ordres_remy.png), avec un ordre reçu par la victime.

Godot 4.7.2, en OpenGL Compatibility sur Radeon Renoir via Zink, a mesuré un maximum de **8,80 ms** sur 120 images en poursuite à 1 152 × 648 px. Lors de la première passe sur le moteur de rendu logiciel llvmpipe, avant la reprise de la pose, le maximum était de 107,78 ms. Ces mesures dépendent donc du moteur et de la machine.

Le scénario Web `missile` a confirmé le préchauffage et la réception des ordres par la victime sous Chromium avec ANGLE Vulkan. Les deux passes ont mesuré respectivement 157 et 156 images, avec le même maximum de **16,8 ms** et aucune image au-dessus de 50 ms.

Après fusion de `mvp` à `4dd0876`, les sept scripts Godot de `tests/`, les essais réseau et partie et les 17 scénarios d’`essai_bonus.py` ont rendu le code 0. Le test manette valide ses actions mais Godot signale à sa fermeture 16 ressources encore utilisées. Le scénario de captures de Rémy se ferme sans cette erreur.

## Reproduire les images

Depuis la racine du dépôt, ces commandes régénèrent les maillages, les portraits et la comparaison. Le dernier script ouvre le sélecteur de pilote, puis photographie Rémy avec la caméra de poursuite de l’arène d’essai.

```bash
mkdir -p /tmp/remy-rendus
banc() { nice -n 10 "$@"; }
banc /snap/bin/blender -b --threads 4 --python outils/blender/remy/modeliser.py
python3 outils/blender/remy/medaillon.py
banc godot --headless --path goo-goo-kart --editor --import
banc xvfb-run -a godot --audio-driver Dummy --path goo-goo-kart -s ../outils/blender/remy/capturer.gd -- /tmp/remy-rendus
python3 outils/blender/remy/planches.py /tmp/remy-rendus
banc godot --headless --path goo-goo-kart --editor --import
banc xvfb-run -a env GALLIUM_DRIVER=zink godot --audio-driver Dummy --resolution 1152x648 --path goo-goo-kart -s ../outils/blender/remy/verifier.gd -- "$PWD/captures/persos/remy"
python3 outils/blender/remy/planches.py /tmp/remy-rendus
banc xvfb-run -a python3 outils/essai_bonus.py --cas missile --captures captures/persos/remy --distance-photo 2.5
```
