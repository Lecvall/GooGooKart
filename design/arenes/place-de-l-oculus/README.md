# Place de l’Oculus

Concept d’arène de Bataille, proposé le 11 décembre 2026. **Rien n’est construit dans le jeu.** Identifiant prévu : `oculus`.

**130 × 110 m, 8 karts, plein jour de printemps.** Une place fermée par un grand bâtiment courbe, entre béton blanc, lettres bleues et dalles roses.

![Vue de trois quarts de la maquette](heros.png)

## L’idée

Un grand bâtiment courbe ferme la place. La map se parcourt comme un **circuit** : on part du damier, on monte sur le toit par la rampe ouest, on roule sur l’arc, on redescend par la rampe est dans la cour arrière, puis on revient sur la place par le passage sous le bâtiment. Le tour fait 466 m, soit environ 33 s à fond.

Le trou du toit, l’**oculus**, sert de raccourci : il fait tomber au milieu du passage, sans passer par la descente ni par la cour. Sur la place, le vieux tram tourne sur sa boucle et renverse ceux qui traînent.

Ça reste une arène de Bataille. Rien n’oblige à suivre le tour, et on peut rouler dans les deux sens.

| Vue | Fichier |
|---|---|
| Vue de trois quarts | [heros.png](heros.png) |
| Vue d’ensemble, avec le circuit | [circuit.webp](circuit.webp) |
| Descente vers la cour | [descente.webp](descente.webp) |
| Plongeon dans l’oculus | [oculus.webp](oculus.webp) |
| Plan, avec le circuit et les repères | [plan.png](plan.png), version modifiable [plan.svg](plan.svg) |
| Coupe nord-sud du passage | [coupe.svg](coupe.svg) |
| Maquette à faire tourner | [maquette-3d.html](maquette-3d.html), à télécharger puis à ouvrir dans un navigateur connecté à Internet |

Les repères du plan sont ceux de la [fiche commune](../README.md). Les karts de la maquette sont agrandis : 1,75 fois sur les images, 1,25 fois dans la version 3D.

![Plan de l’arène, avec le circuit en jaune](plan.png)

## À quoi ça ressemble

| Élément | Dessin |
|---|---|
| Façade courbe, au sud | Bandes blanches, rangées de fenêtres, panneau blanc à lettres bleues sur chaque aile (« GOOGOO » à l’est, « KART » à l’ouest), toit sombre qui dépasse. Le toit est roulable |
| Oculus | Trou rond cerclé de jaune au milieu du toit, avec un rond de lumière au sol |
| Milieu du bâtiment | Volumes sombres de chaque côté du passage, une passerelle vitrée en décor sous le toit |
| Rampe ouest | Toit blanc arrondi comme un dos de baleine, façade en grille blanche, poteaux bleus |
| Rampe est | Descente vers la cour, carreaux verts, panneau « GOO GOO KART » à briques colorées, gros bâtiment vert en décor derrière |
| Tram | Deux voitures blanches, bleues et vertes, avec des yeux globuleux, des dents et de la fumée |
| Cour arrière | Bitume, places de parking et food-truck « FRITES » |
| Circuit | Damier de départ, vibreurs rouge et blanc autour de la boucle et à l’entrée du passage, flèches jaunes au sol |

## Les zones

| Zone | Position (x est, z sud) | Rôle |
|---|---|---|
| Place et boucle du tram | centre (0, −10), ellipse de 60 × 39 m | Zone ouverte. Le cube central est le plus disputé, mais il faut croiser le tram |
| Montée | x −64 à −52, z −35 à 3 | Entrée normale du toit |
| Toit, +6 m | arc de 54,2 à 68,6 m de rayon | Un cube. Bord ouvert côté place pour sauter, muret côté cour |
| Oculus | centre (0, 30), diamètre 8 m | Le raccourci. Il reste environ 5 m de toit de chaque côté pour le contourner |
| Descente | x 52 à 64, z 15 à 49 | Mène à la cour. Se remonte aussi à contresens |
| Cour arrière | z 40 à 60 | Un cube. Food-truck, haies et voitures servent d’abri |
| Passage | x −8 à 8, z 21 à 39 | Couvert, 16 m de large. Un adversaire peut tomber du toit |
| Porches | sous les deux bouts du toit | Relient la place à la cour sans suivre le circuit |

## Le circuit

Points de la ligne médiane, dans le sens du tour, à relier par une courbe lisse et fermée. Ils servent à placer les flèches.

| Étape | Points (x, y, z) |
|---|---|
| Damier et nord de la place | (0, 0, −38) (−25, 0, −44) (−48, 0, −46) (−57, 0, −43) |
| Montée | (−58, 0, −35) (−58, 4, −16) (−58, 6, 3) (−55, 6, 8,5) (−47,5, 6, 9) |
| Toit, aile ouest | arc de rayon 61,4, a = −42°, −33°, −24°, −15° |
| Contour de l’oculus | (−8, 6, 34) (0, 6, 36,6) (8, 6, 34) |
| Toit, aile est | arc de rayon 61,4, a = 15°, 24°, 33°, 42° |
| Descente | (47,5, 6, 9) (55, 6, 9) (58, 6, 15) (58, 3, 32) (58, 0, 49) |
| Cour | (55, 0, 54) (45, 0, 55) (15, 0, 52) (4, 0, 48) |
| Passage | (0, 0, 42) (0, 0, 30) (0, 0, 18) |
| Est de la place | (8, 0, 12,5) (26, 0, 5) (34,5, 0, −8) (32, 0, −22) (18, 0, −33) |

## Cotes pour construire

Tout est en mètres, dans le repère de Godot : x vers l’est, y vers le haut, **z vers le sud**. Le centre de l’arène est à l’origine et l’ensemble est symétrique d’ouest en est.

Un point de l’arc s’écrit `x = r·sin(a)` et `z = −24 + r·cos(a)`. L’angle `a` part du sud et il est positif vers l’est.

| Élément | Géométrie |
|---|---|
| Contour jouable | (−65, −50) (65, −50) (65, 60) (−65, 60) |
| Ailes fermées du bâtiment | \|a\| de 8,4° à 36°, r de 55 à 68, du sol à y = 5,6. Vu de la place, l’aile est se trouve à gauche |
| Toit courbe | \|a\| de 10° à 50°, r de 54,2 à 68,6, dalle de y = 5,6 à 6 |
| Toit central | x −12,5 à 12,5, z 21,5 à 39 (20,6 au milieu du bord nord), troué par l’oculus |
| Muret du toit, côté cour | r de 68,1 à 68,6, 0,7 m de haut, \|a\| de 10,5° à 50° |
| Rampe ouest, montée | x −64 à −52, z −35 à 3. `y = 6·(1 − (1 − t)^1,2)` avec `t = (z + 35) / 38`, soit 11° au pied puis arrondi |
| Plateau ouest, +6 m | x −64 à −52, z 3 à 15. Bord sud ouvert, on peut sauter dans la cour |
| Plateau est, +6 m | x 52 à 64, z 3 à 15. Bord nord ouvert, on peut sauter vers la place |
| Rampe est, descente | x 52 à 64, z 15 à 49. `y = 6·(49 − z) / 34`, soit 10° |
| Dalles de liaison, +6 m | (±52, 3) (±41,5, 3,8) (±52,6, 13,1) (±52, 15), entre chaque plateau et le bout du toit |
| Dessous des rampes et plateaux | plein, on ne passe pas dessous |
| Garde-corps des rampes | 0,5 m d’épaisseur, 0,4 m de haut côté intérieur et 0,8 m côté extérieur dans la maquette. À rehausser si l’audit le demande |
| Poteaux bleus | a = ±48,5°, r = 56,5 et 66, rayon 0,38 |
| Boucle du tram | chaussée entre les ellipses de demi-axes (21,6, 11,2) et (29, 18,5), centre (0, −10). Rail central (25,2, 14,8) |
| Damier | x −1,8 à 1,8, z −45 à −30,6, peint au sol |
| Arrêt « Tram » | centre (0, −47,6), 10 × 3,6 |
| Haies, 1,7 m de haut | centres (±30, −36) et (±30, 46,5), 10 × 1,6. Centres (−42, −14) et (46, −14), 1,6 × 9 |
| Food-truck | centre (−34, 56,5), 7 × 2,8 |
| Trois voitures | x 20,1, 23,5 et 26,9, z 57,4, 2,1 × 4,2 chacune |
| Pelouses | entre x ±18 et ±46, z −40,5 et −22, coin arrondi vers la boucle |
| Arbres et lampadaires de l’arène | décor, à placer contre les bords ou sur les pelouses |
| Vénérarbre de décor | hors piste, (16, 0, 78), échelle 4, visage vers la place |

| Repère | x, y, z |
|---|---|
| Départs 1 à 8 | (−40, 0, −46) (−15, 0, −45) (15, 0, −45) (40, 0, −46) (46, 0, 36) (14, 0, 53) (−14, 0, 53) (−56, 0, 30) |
| Cubes 1 à 6 | (0, 0, −10) (0, 0, 30) (−27, 6, 24,2) (34, 0, 51) (−42, 0, −2) (56, 0, −14) |
| Emplacements du Vénérarbre | (−42, 0, −29) (42, 0, −29) (0, 0, 57) |

Le y est celui du sol. Ajouter la hauteur habituelle des repères, par exemple 0,6 pour les cubes des Docks. Les départs 1 à 4 regardent la place, 6 et 7 le passage, 5 et 8 leur porche.

### Face aux règles des arènes

Les cibles viennent de [goo-goo-kart/arenes/LISEZMOI.md](../../../goo-goo-kart/arenes/LISEZMOI.md). Ces valeurs sont calculées sur le plan, rien n’a encore été roulé.

| Règle | Cible | Ici |
|---|---|---|
| Traversée libre | 70 à 84 m | **110 m**, de (−50, −4) à (60, −4). Au-dessus de la cible, car la map a été agrandie exprès |
| Couloirs principaux | 8 m minimum | 16 m dans le passage, 11,8 m sous les porches |
| Zone de rotation | 20 m de diamètre | 36 m autour de (0, −10), tram mis à part |
| Rampes | environ 10° | 10° à l’est, 11° au pied à l’ouest |
| Départs, cubes, Vénérarbre | 8, 6, 3 à 4 | 8, 6, 3 |

## Les mécaniques

**Le plongeon.** La chute de 6 m dure environ 0,45 s avec la gravité du kart (60 m/s²), et le jeu n’inflige pas de dégâts de chute. Vers 9 m/s, on tombe sur le cube. À fond (14 m/s), on avance de plus de 6 m pendant la chute : on dépasse le cube et on arrive face au mur du passage, il faut tourner aussitôt vers la place.

**Le tram.** Deux voitures à 8 m/s, 30 dégâts et une poussée, 1,6 s de répit entre deux coups, comme les wagonnets de la Mine. Le tour fait environ 128 m, soit 16 s. Dans la maquette il reste immobile.

## Ambiance

| Élément | Choix |
|---|---|
| Couleurs | béton `#f3efe6`, lettres et poteaux `#3140b5`, vert de la rampe est `#4fae7c`, dalles `#d9b8a2`, pelouse `#63b843`, bitume `#616a79`, toit `#757c88`, danger `#ffd84a` |
| Musique | fanfare un peu fausse : kazoo, tuba, sonnette et « ding » de tram. Goofy et cartoon, comme les autres |
| Décor hors piste | arbres en cône et en boule, bâtiments blancs, un dôme blanc au loin, Vénérarbre |

## Plan de réalisation

1. **Boîtes grises jouables.** Créer `goo-goo-kart/arenes/oculus/oculus.tscn` avec le sol, l’arc, les rampes, l’oculus, les repères et les métadonnées d’audit, puis l’entrée `oculus` dans `arenes/catalogue.gd`. Le menu charge `ui/vitrine/arenes/oculus.webp` pour chaque arène : en mettre une provisoire dès cette étape. Jouer et régler la largeur du toit avant d’aller plus loin.
2. **Bots.** Ils visent un cube en ligne droite (`bots/conduite.gd`). Écrire `contourner(depart, arrivee)` dans `oculus.gd`, sur le modèle de `arenes/lac/lac.gd` et `arenes/toits/toits.gd`, pour passer par les rampes, le passage ou les porches.
3. **Tram.** Reprendre `_physics_process` de `arenes/mine/mine.gd`, calé sur le temps de manche répliqué, donc sans message réseau en plus. Suivre une `Curve3D` avec `sample_baked`, pour garder une vitesse constante sur l’ellipse. Tester la distance au tram plutôt que les axes x et z, et pousser dans le sens de sa marche.
4. **Habillage.** `outils/blender/oculus/modeliser.py`, couleurs aux sommets, préchauffage comme les autres arènes. Viser au plus les valeurs des arènes actuelles : 60 000 triangles, 13 appels de dessin et 1,7 Mo.
5. **Musique.** `outils/generer_musique_oculus.py`, clé `musique` du catalogue, `loop=true` dans le `.ogg.import`, et `ui/musique/oculus.ogg` ajouté aux exclusions web de `export_presets.cfg`.
6. **Vérifications.** Vignette définitive, partie avec quatre bots, fluidité sur le web et audit :

```sh
godot --headless --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_arenes.gd -- oculus
```

Pour l’audit, déclarer dans `audit_contour` les quatre coins ci-dessus, dans `audit_rampes` la montée de (−58, 0, −40) à (−58, 6, 6) et la descente prise à l’envers, de (58, 0, 53) à (58, 6, 8), et dans `audit_circulation` la traversée, le couloir `Rect2(-7, 10, 14, 40)` et la rotation `Vector3(0, -10, 18)`.

## À trancher en jouant

- **La taille.** À huit, 130 × 110 m peuvent paraître vides. Si les combats sont trop rares, réduire la place avant le toit.
- **Le sens du circuit.** Les flèches le suggèrent seulement. Si tout le monde se croise de face sur le toit, en ajouter.
- **Se cacher sur le toit.** Les roquettes volent à plat, on y est donc à l’abri des tirs d’en bas. Il ne reste qu’un cube en haut, pour ne pas y camper.
- **La pelouse.** Le groupe `hors_piste` sait déjà ralentir les karts. La laisser normale au premier essai.
- **Le tram.** Si on meurt trop souvent sans l’avoir vu, baisser ses dégâts ou le faire klaxonner.
- **Le mode Course.** Le tracé pourrait y servir, mais le toit passe au-dessus du passage. Comme le suivi se fait par projection sur la courbe, ce croisement demande un essai (voir [le guide des pistes](../../../goo-goo-kart/modes/course/LISEZMOI.md)).

**Point difficile dans Godot.** Guider les bots vers le cube du toit : il faut leur faire prendre une rampe, alors que le Lac et les Toits ne leur apprennent qu’à éviter un trou.
