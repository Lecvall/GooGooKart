# Margeniol-Gardenwarfer II

Le dessin montre des côtes larges aux bouts ronds qui ceinturent toute la panse, une petite tête souriante et trois bouteilles qui s’écartent sur le képi. La sculpture suit ces trois silhouettes. Les creux des orbites ont un bord en relief et un fond sombre. Les lettres EAU, la cocarde étoilée, la boucle et les deux décorations sont en géométrie. Les côtes se prolongent sur les flancs et le dos pour rester visibles en conduite.

La petite vue de la fiche sert de référence pour la pose debout. La pose en course replie les jambes vers les pédales et ramène les poignets au volant. Le petit objet à droite, difficile à identifier sur la photo, devient une gourde portée sous le poignet. Les galons et les franges reprennent l’or des décorations. L’ombre sur la photo laisse une part d’interprétation pour les détails de la veste et du dos.

## Intégration et coût

Le GLB du pilote assis comprend 4 346 triangles pour le corps, 2 804 pour la tête et 636 pour les trois bouteilles, soit **7 786 triangles**. Trois primitives sont réparties entre un matériau opaque à couleurs de sommets et un verre bleu pâle transparent. Le modèle utilise zéro texture. Le pivot Head suit le regard animé du kart. La fiche du pilote alimente aussi le préchauffage existant du menu. Le modèle est purement visuel et utilise les collisions du châssis commun. Les deux matériaux Godot lisent explicitement les couleurs des sommets du GLB.

## Régénération

Depuis la racine du dépôt, lancer les étapes successivement avec `nice -n 10`.

1. Lancer `/snap/bin/blender -b --threads 4 --python-exit-code 1 --python outils/blender/margeniol/sculpter.py` pour le pilote assis. Ajouter `-- --debout` pour exporter la pose d’étude temporaire dans le même dossier.
2. Importer avec `godot --headless --path goo-goo-kart --import`. Dans une session graphique, lancer `godot --path goo-goo-kart --resolution 1152x648 --script ../outils/blender/margeniol/capturer.gd`.
3. Lancer `python3 outils/blender/margeniol/planches.py` pour composer les portraits et la comparaison. Réimporter les portraits, puis relancer le script Godot avec `-- --menu` et `-- --jeu` pour les captures en contexte.

La pose d’étude et son fichier d’import peuvent être retirés du dossier de jeu après les captures.

## Mesures

| Vue mesurée | Échantillon | Image la plus longue | Images au-dessus de 50 ms |
| --- | ---: | ---: | ---: |
| Pilote seul, Godot, 640 × 640 | 90 images | 4,30 ms | 0 |
| Partie en caméra de poursuite, Godot, 1 152 × 648 | 120 images | 6,12 ms | 0 |
| Partie réseau avec drone, Chromium, 900 × 540 | 265 images | 16,8 ms | 0 |

Mesures natives sur Radeon Renoir, en mode Compatibilité avec OpenGL ES et Zink. Le banc Web du projet a joué le scénario `drone` dans Chromium avec ANGLE Vulkan sur un export local. Il a vérifié la trace de préchauffage, l’activation du pouvoir en réseau et les intervalles entre images. Ces mesures couvrent la conduite après chargement.

Les sept scripts `tests/*.gd`, la réplication WebSocket et l’essai de manche avec relance ont réussi. L’essai manette signale à la fermeture des ressources encore en mémoire après avoir validé ses assertions. Les captures natives du menu et de la partie signalent également des ressources encore en mémoire à la fermeture.
