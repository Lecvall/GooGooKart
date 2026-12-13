# Circuit GooGoo

Scène de course `res://modes/course/googoo/googoo.tscn`. Le pilote en tête déclenche l’éruption au début de son deuxième tour et annonce la fonte du pont au début de son troisième. La course se termine après trois tours.

## Tracé

Le départ est à gauche, face au nord. Le ruban suit la grande courbe du haut, s’élargit dans la plaine à droite puis revient par le sud. La passerelle en bois passe à gauche du contournement de la statue. Le croquis a servi de référence pour la silhouette et la position relative des secteurs.

La chaussée fait au moins 13 m de large. La plaine atteint 38 m pour laisser plusieurs lignes entre les flaques, les rampes et les turbos. Les trajectoires rejoignent les mêmes portes à la bifurcation et à la jonction. Le virage de retour et les entrées de branche sont arrondis pour une lecture plus facile à vitesse de course. La jonction débouche sur une ligne droite assez longue pour loger les huit places de la grille. Les portes vérifient la largeur, la hauteur, le sens et l’ordre de franchissement.

La première barrière attend le dégagement de son accès et le tablier porte les pilotes déjà engagés. Après 13 secondes de phase 3, un pilote immobilisé sur le pont revient à sa dernière porte commune. Le tablier fond ensuite et les deux accès se ferment. Les pilotes retardataires peuvent utiliser le contournement à chaque tour. Le serveur publie la phase, l’âge des transitions et l’état des collisions. Chaque nouvelle manche rétablit le jardin et le pont.

## Essais

Même bot Rémy Gerbe-bille, graine 441, commandes à 60 % et simulation à 60 Hz. Les distances sont celles des courbes centrales entre les portes communes. Les chronos sont mesurés entre les franchissements réels de ces portes.

| Branche | Longueur | Tour 1 | Tour 2 |
| --- | ---: | ---: | ---: |
| Bois | 74,42 m | 7,333 s | 7,317 s |
| Contournement | 60,12 m | 7,083 s | 7,067 s |

Le turbo compense la majeure partie de l’écart de longueur. Il reste environ 0,25 s d’écart, soit 3,5 % dans cet essai. Les deux parcours ont terminé les trois tours physiques en 175,20 s simulées. Le tour intérieur mesure 497,89 m. Le troisième tour a pris le contournement sans replacement dans les deux parcours.

Le scénario couvre aussi la fermeture avec un retardataire au tour 1, le maintien du sol sous son kart, le franchissement de la jonction, l’évacuation d’un kart immobilisé et le rejet d’un passage sous une porte. Le banc WebSocket vérifie les collisions et le ralentissement sur deux clients natifs, dont un inscrit après la fonte, puis la remise à zéro. L’export Web a été chargé avec Chromium et a rejoint un serveur natif sur le circuit. Une course Web complète et les mesures de performance sur mobile restent à faire.

Le test de progression de La Voie Lardon, les trois tours physiques du Blocus 2 et l’essai de gameplay Bataille ont réussi. L’audit géométrique général a aussi signalé quatre erreurs sur Palais. Godot peut signaler des ressources encore en usage à la fermeture de certains bancs, y compris celui du Blocus 2.

## Lancement

Depuis la racine du dépôt.

```sh
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/googoo/googoo.tscn --bots 3
godot --headless --path goo-goo-kart -- --serveur --mode course --piste res://modes/course/googoo/googoo.tscn
godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_googoo.gd -- --mode course --piste res://modes/course/googoo/googoo.tscn --bots 1 --bois
```

Retirez `--bois` pour commencer par le contournement dans l’essai. Les captures [tour 1](tour-1.png), [tour 2](tour-2.png) et [tour 3](tour-3.png) présentent le jardin, l’éruption et la déviation dans le même cadrage.
