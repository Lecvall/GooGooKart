Ouvrez `vitrine_menu.tres` dans l’inspecteur Godot.
GooGoo occupe tous les menus, quel que soit le pilote choisi. Glissez un autre modèle de kart dans **Modele** pour le remplacer (scène visuelle seule).
Réglez **Peinture** pour les matériaux nommés Paint du modèle.
Remplacez **Decor** par une scène de décor dont le sol passe par l’origine.
Modifiez **Camera**, **Cible** et **Rotation lente** pour ajuster la présentation.

Les pilotes sont définis dans `karts/pilotes.gd`. Ajouter une fiche en fin de liste pour conserver les indices réseau, avec le nom, les couleurs du casque et de la combinaison, la description et les champs du googoo time. Utiliser l’identifiant stable comme nom du portrait WebP dans `ui/vitrine/pilotes/`. La grille actuelle comporte huit places.
Les arènes sont dans la constante `ARENES` de `ui/grille_depart.gd`. Ajouter le nom, l’illustration de `ui/vitrine/arenes/` et la disponibilité. Seule l’arène d’essai est raccordée au serveur.
