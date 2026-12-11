# Vinaigre Balzamik

Le pilote et son kart sont sculptés dans Blender à partir de la [référence de l’équipe](../../../design/persos/vinaigre/reference.png). La tête et le buste sont deux maillages distincts. Le pivot du cou reprend celui de Hmigo pour que la chapka, les yeux et la moustache suivent ensemble le regard en virage. Les extrémités des avant-bras rejoignent le volant à trois branches.

| Élément | Triangles du GLB | Surfaces à dessiner |
| --- | ---: | ---: |
| Tête et chapka | 3 200 | 2 |
| Buste, carapace et membres | 4 524 | 1 |
| **Pilote** | **7 724 / 8 000** | **3** |
| **Kart à chenilles** | **4 876 / 6 000** | **1** |

Les couleurs et l’occlusion de proximité sont peintes sur les sommets. Deux textures de 128 × 128 px ajoutent le grain du duvet et son relief en espace tangent. Une seule pose de déformation anime les 96 patins, calée sur la distance parcourue dans les deux sens.

La fiche de pilote accepte déjà une scène visuelle complète. Le kart garde donc le contrôleur, la capsule de collision et les statistiques du véhicule commun. La scène fournit les pivots du pilote et des quatre roues, les attaches de poussière et d’étincelles au sol derrière les chenilles et les deux attaches de flamme aux sorties d’échappement. Les deux châssis occupent 1,280 m de large, 1,930 m de long et 0,836 m de haut hors pilote, mesurés sur les sommets après transformation. Le chargement Web existant instancie le modèle du pilote sélectionné dans son viewport de préchauffage.

## Vérifications

La [planche comparative](comparaison.webp) et les vues [de face](face.png) et [de dos](dos.png) utilisent les matériaux importés dans Godot. Le [sélecteur de pilote](vitrine.png) utilise le [portrait de vitrine](portrait-vitrine.webp) de 442 × 442 px. Le [portrait HUD](portrait-hud.webp) fait 96 × 96 px.

La caméra de poursuite a capturé le kart à [12,24 m/s en ligne droite](poursuite.png) puis à [13,24 m/s en dérapage](derapage.png). Le script vérifie le déplacement des patins et la présence des émetteurs sur les quatre attaches. Le banc Chromium a exercé le scénario multijoueur `vinaigre`, avec le préchauffage, le bouclier et les sbires. Sur les **152 intervalles mesurés**, le maximum atteint **16,8 ms**, avec **0 intervalle supérieur à 50 ms**.

Les sept scripts `tests/essai_*.gd` et les deux scénarios Python `essai_reseau` et `essai_partie` ont réussi. À la fermeture, Godot signale des ressources encore référencées dans l’essai manette et dans l’outil de capture du menu. Les assertions fonctionnelles de ces parcours passent.

## Écarts visuels

Les oreilles de la chapka, les boutons et l’étoile ont leur propre volume. Le bord en fourrure conserve un contour plus régulier que sur le rendu de référence. Les patins sont moins usés, les chaussures plus arrondies et l’éclairage du jeu produit des ombres plus franches. La carapace vue de dos est une interprétation du seul angle fourni par l’équipe.

## Régénération

Depuis la racine du dépôt, exécuter chaque commande Blender et Godot avec le préfixe `nice -n 10`.

1. Lancer `/snap/bin/blender -b --threads 4 --python-exit-code 1 --python outils/blender/vinaigre/modeliser.py`, puis importer avec `godot --headless --path goo-goo-kart --import`.
2. Lancer `godot --path goo-goo-kart --resolution 1152x648 --script ../outils/blender/vinaigre/capturer.gd -- studio`, puis `python3 outils/blender/vinaigre/portraits.py`.
3. Réimporter les deux portraits, puis lancer la commande de capture avec les arguments `menu` et `jeu`.
