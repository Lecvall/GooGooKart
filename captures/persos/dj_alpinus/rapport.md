# DJ Alpinus

[Comparaison de face](comparaison.webp) · [Trois quarts](trois-quarts.png) · [Position des mains dans le kart](au-volant.png) · [Caméra de poursuite](poursuite.png) · [Sélection du pilote](vitrine.png) · [Portrait HUD](portrait-hud.webp) · [Portrait vitrine](portrait-vitrine.webp)

Le pilote utilise le châssis Skart et le point d'assise de Margeniol. La tête et ses accessoires suivent le regard en virage. Un tic latéral de deux oscillations dure 190 ms toutes les 4,7 secondes et déplace seulement le visuel de la tête, de moins de 1,5 cm.

Le dessous rouge-orangé de la planche et les trucks font face à la caméra de portrait. Le chant rouge et les roues débordent de la tête en poursuite. Les maillons alternent leur inclinaison autour du cou. La banane et la chaîne partagent le même matériau métallique. Les ombres de contact sont cuites dans les couleurs des sommets.

| Mesure | Résultat |
| --- | ---: |
| Triangles du pilote dans le GLB | 7 888 |
| Surfaces du pilote, hors châssis | 7 |
| Matériaux | 4 |
| Texture de pelage répétable | 192 × 192 px |
| Portraits HUD et vitrine | 96 × 96 et 442 × 442 px |
| Studio Godot, 640 × 640, 90 images | Médiane 16,67 ms, maximum 28,05 ms |
| Poursuite, 1 152 × 648, 120 images | Maximum 25,63 ms, 0 image au-delà de 50 ms |

Les mesures proviennent du rendu natif Godot 4.7.2 en mode Compatibilité, sur Radeon Renoir, après chargement. Le préchauffage existant du menu instancie le modèle du pilote sélectionné et attend son premier dessin. Les temps en navigateur restent à mesurer.

La pose assise ramène les index sur la jante et rapproche les pieds pour les loger dans le kart. Les mèches sculptées et la texture suggèrent le poil court de la référence. Le contour des épaules est plus compact et les reflets des lunettes plus graphiques.

L’essai rapide du kart donne 18,90 m parcourus en deux secondes, une altitude minimale de 0,000 m et un contact au sol en fin d’essai. Le lancement headless de 90 images s’est terminé sans erreur de script.

## Régénération

Depuis la racine du dépôt, après installation de Blender, Godot et Pillow pour Python 3, exécuter les commandes dans cet ordre. Les captures utilisent un affichage graphique.

```sh
nice -n 10 /snap/bin/blender -b --threads 4 --python outils/blender/dj_alpinus/modeliser.py
nice -n 10 godot --headless --path goo-goo-kart --import
nice -n 10 godot --path goo-goo-kart --resolution 1152x648 --script ../outils/blender/dj_alpinus/capturer.gd
nice -n 10 python3 outils/blender/dj_alpinus/portraits.py
nice -n 10 godot --headless --path goo-goo-kart --import
nice -n 10 godot --path goo-goo-kart --resolution 1152x648 --script ../outils/blender/dj_alpinus/capturer.gd -- --jeu
nice -n 10 godot --path goo-goo-kart --resolution 1152x648 --script ../outils/blender/dj_alpinus/capturer.gd -- --menu
```
