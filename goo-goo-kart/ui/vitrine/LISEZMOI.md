Ouvrez `vitrine_menu.tres` dans l’inspecteur Godot.
GooGoo occupe tous les menus, quel que soit le pilote choisi. Glissez un autre modèle de kart dans **Modele** pour le remplacer (scène visuelle seule).
Réglez **Peinture** pour les matériaux nommés Paint du modèle.
Remplacez **Decor** par une scène de décor dont le sol passe par l’origine. GooGoo roule sur place : c’est le décor qui défile vers +Z et revient en arrière tous les **Motif** mètres, il doit donc se répéter à cette longueur.
Réglez **Vitesse** pour accélérer la route (0 l’arrête), **Camera** et **Cible** pour ajuster la présentation.
Le circuit cartoon est la scène `route.tscn` : arbres, pneus, champignons et panneau se placent au début de `route.gd`, dans un motif de 12 m.
Les textures `route.webp` et `herbe.webp` sont fabriquées par `outils/generer_route.py`.

Les pilotes sont définis dans `karts/pilotes.gd`. Ajouter une fiche en fin de liste pour conserver les indices réseau, avec le nom, les couleurs du casque et de la combinaison, la description et les champs du googoo time. Utiliser l’identifiant stable comme nom du portrait WebP dans `ui/vitrine/pilotes/`. La grille actuelle comporte huit places.
Les arènes de Bataille sont dans `arenes/catalogue.gd` et les circuits dans `PISTES` de `ui/grille_depart.gd`. Pour chaque nouvelle carte, ajouter un cadrage dans `outils/capturer_maps.gd` puis lancer la commande indiquée en tête du script. Les PNG de contrôle vont dans `captures/maps/`. Godot utilise les WebP de `ui/vitrine/arenes/` pour les deux modes. Relancer l’import après la capture.
