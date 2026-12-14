# Le circuit de Hmigo

Un tour mesure **environ 545 m** pour une piste de **10 m** de large et un kart de 2 m. L’estimation suit l’axe des virages, sans les écarts pour éviter les obstacles.

| Section | Distance | Trajet |
| --- | ---: | --- |
| Extérieur | 146 m | Passer le damier de gauche à droite, tourner vers la maison et monter par l’ouverture à droite du visage. Cette distance comprend les deux rampes extérieures. |
| Toilettes · +11 m | 128 m | Esquiver les canards et les siphons, contourner le grand Hmigo sur son trône puis prendre l’escalier de gauche. |
| Salle à manger · 0 m | 101 m | Suivre le tapis entre les tables rondes et les longues tablées. Éviter les chaises et descendre à droite. |
| Cave · −11 m | 129 m | Passer entre les croix et les cages, contourner la guillotine par l’avant puis remonter par le garage à gauche vers le damier. |
| Deux escaliers | 42 m | Chaque volée descend de 11 m sur 18 m au sol. |

## Source Blender

Ouvrir **Hmigo.blend** dans Blender 5.3 et choisir la scène portant le nom du PNG voulu. Les cinq scènes ont leur caméra et leur éclairage EEVEE. Les niveaux utilisent chacun un repère local au sol. La coupe réunit leurs collections, retire les murs hauts et comprime les escaliers pour montrer le sens de course.

Illustration de conception uniquement. Les raccords et les dimensions sont des propositions tirées du croquis de Tom.

## Version jouable · Maison de Hmigo

La maison agrandie accueille un parcours de 960,61 m à trois niveaux (+12, 0 et −12 m). Les escaliers descendent de 12 m sur 51 m au sol. Leurs marches bordent un plan incliné continu. La chaussée fait 24 m nominalement. La courbe de Course décrit la trajectoire des bots, légèrement décalée dans le slalom. Les repères de 20 m restent centrés sur cette trajectoire.

Ouvrir la scène « Maison de Hmigo » de `MaisonCourse.blend` pour modifier la maquette assemblée. Le GLB utilise des maillages partagés et les couleurs de sommets du matériau Gouache. Pour régénérer ensemble le GLB et la scène Godot, exécuter `construire.py` via le MCP Blender dans une **nouvelle copie** de `Hmigo.blend` avec `PROJET` défini au chemin absolu de `goo-goo-kart`. Sauvegarder la copie après exécution. Le script dépend de l’ordre des pièces de la maquette d’origine.

Depuis la racine du dépôt, ces commandes testent la continuité du sol, les dégagements latéraux et un tour de bot, puis capturent les vues avec KartCamera.

```sh
nice -n 10 godot --headless --path goo-goo-kart --import
nice -n 10 godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_hmigo.gd -- --mode course --piste res://modes/course/hmigo/hmigo.tscn --bots 1 --tours 1
nice -n 10 godot --rendering-method gl_compatibility --resolution 960x540 --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_hmigo.gd -- --vues /tmp/hmigo-course
```

La vue 00 oriente le kart vers la façade. Les autres vues suivent le sens du tracé. Le temps simulé comprend le départ depuis la grille et se calcule à 60 ticks par seconde.
