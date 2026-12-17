# Club Alpinus

Le [croquis](croquis.png) se lit départ en bas vers la gauche. La courbe de référence passe à gauche du batteur. Sa symétrique à droite partage les portes et les distances. Le serveur conserve la voie choisie pour le replacement. Les deux voies se rejoignent avant la montée au « 67 ».

## Une course en un tour

Le tour complet de 2 886,85 m dure environ 1 min 55 s avec un bot en 300cc, la cylindrée par défaut. Le format reste un tour, avec six rangées de notes et les ondes du DJ. Les 116 portes jalonnent les cinq secteurs du croquis.

Le ruban monte au-dessus de son entrée à la sortie de la spirale de l’enceinte. Après les deux voies du batteur, des chicanes en dévers conduisent au pont articulé, à 56 m au-dessus de la piste de danse. Les gradins du festival délimitent cinq virages à angle droit de 18 m de rayon. Quatre rangées de spectateurs par côté suivent ces virages. Six variantes de silhouettes et de bâtons lumineux sont regroupées par tronçons de 100 m pour limiter le coût du rendu.

## Édition dans Godot

La scène [alpinus.tscn](../../../goo-goo-kart/modes/course/alpinus/alpinus.tscn) est la référence. Le [guide illustré](../../editer-les-circuits.md) explique comment modifier une pièce. Les modèles locaux sont stockés dans `pieces/modeles.res` et les spectateurs dans `pieces/public.scn`. Les profils des murs en pente sont enregistrés directement sur leurs instances. Le client fusionne les surfaces statiques par matériau après avoir construit les mêmes collisions que le serveur.

## Sources Blender historiques

[Club.blend](Club.blend) contient les éléments du décor, les deux DJ articulés et une prévisualisation à 30 images/s. Le visage, les lunettes, le skate et le bijou proviennent du glTF du pilote. [club.py](club.py) reconstruit le fichier dans une scène Blender de travail vide via le MCP Blender. Il faut donner à `__file__` le chemin absolu du script. Le script réinitialise la scène, écrit la courbe et le GLB historiques dans `apercu/` à côté du script, hors du jeu, avant la mise en scène des animations de prévisualisation.

Le script Godot pilote les pivots, les lots de spectateurs, les notes et les trois corps cinématiques selon le temps physique. La graine 674901 est fixe, y compris en simulation. Le serveur recale les clients toutes les douze étapes de physique et applique les paralysies de Course. Les positions des notes sont conservées en mémoire indépendamment du rendu headless.

## Vérification

Depuis `goo-goo-kart`, exécuter les commandes séparément.

```sh
nice -n 10 godot --headless --audio-driver Dummy --import
nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 -s tests/audit_sols.gd -- alpinus
nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 -s tests/essai_murs_alpinus.gd
nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 -s tests/essai_alpinus.gd
nice -n 10 godot --audio-driver Dummy -- --solo --mode course --piste res://modes/course/alpinus/alpinus.tscn --bots 3 --cylindree 300
```

L'audit suit chaque triangle du dessus du ruban exporté, y compris les deux voies. Les prismes convexes se recouvrent sous le maillage. Une sonde vérifie leur présence à 35 cm de profondeur. La capsule suit le plan de chaque triangle, y compris dans les dévers. Le séparateur central est exclu des requêtes qui visent le sol. Les trois tabliers sont contrôlés à plat puis aux deux extrêmes. Le test de Course impose trois tours pour parcourir les portes dans les deux sens de contournement du DJ et vérifie aussi le maintien d'un kart sur le pont pendant dix secondes.

Les [captures](../../../captures/course/alpinus) utilisent la caméra de poursuite à des positions choisies. Les numéros 1 à 5 reprennent les points du croquis. La 0 montre le départ, la 6 le passage de gauche et la 7 la vue d'ensemble avec brouillard désactivé. Les vues 8 à 10 montrent le pont, le zigzag du festival et le profil du circuit. La [vignette](../../../captures/maps/alpinus.png) est une capture du couloir du DJ.

## Mesures locales

- La chaussée commune passe de 16 à 44 m, avec 38 m pour esquiver les notes. Chaque branche mesure 20 m en coupe transversale du couloir, avec 16,65 m au plus court entre les bords obliques. L’altitude de l’axe passe de 0 à 56 m au repos. Les deux articulations du pont oscillent de ±2,65 m.
- Godot 4.7.2, physique à 60 Hz. Un bot seul sur un tour avec les obstacles actifs, départ arrêté, graine du test 441, temps calculé en pas physiques par `tests/essai_cylindrees.gd` : 114,97 s en 300cc, 92,68 s en 500cc et 66,87 s en 1000cc. Aucun replacement ni porte manquée dans ces trois classes.
- 223 626 points sur le ruban et 12 915 sur les tabliers. Aucune anomalie de rayon vertical, de rayon oblique, d’épaisseur ou de balayage de la capsule à 49 m/s. Écart vertical maximal de 5,12 cm pour le kart immobile sur le pont après stabilisation.

## Contrôle de la conversion

| Vue dans Godot | Avant | Après |
|---|---|---|
| Virage du festival | [Barres croisées](../../../captures/course/alpinus/edition/virage-avant.png) | [Ruban continu](../../../captures/course/alpinus/edition/virage-apres.png) |
| Raccord | [Angle vif](../../../captures/course/alpinus/edition/angle-avant.png) | [Angle adouci](../../../captures/course/alpinus/edition/angle-apres.png) |
| Descente | [Sommet du pilier](../../../captures/course/alpinus/edition/descente-avant.png) | [Pilier raccourci](../../../captures/course/alpinus/edition/descente-apres.png) |

Dans l’éditeur 4.7.2, une copie de **Virage droit 56** portée à 14 m de rayon, déplacée en hauteur puis enregistrée, intercepte un rayon à (261,35 m, 13 m, −155 m). Après suppression et sauvegarde, le rayon passe librement. Les arcs utilisent des triangles jointifs sans cloisons internes, avec un écart maximal de 4 cm au cercle.

**Frottement.** Le test lance le kart au moins une fois par mètre à 15, 32 et 49 m/s sous 3° et 8° contre les 140 murs et les six côtés du pont au repos. Il signale chaque chute de vitesse tangentielle sous 25 % de la vitesse initiale et renvoie un code d’échec tant qu’il en reste. Sur 39 390 passages, 37 749 contacts, [1 324 arrêts](../../../captures/course/alpinus/edition/arrets.txt) et aucun rayon de sol anormal. Exemple à (−5,524 m, 0,001 m, 12,318 m), de 49 à 2,39 m/s sous 8°. Avant conversion, 1 759 arrêts sur 42 702 passages. Le découpage ayant changé, les points de départ diffèrent.

**Rendu.** Godot 4.7.2, mode Compatibilité, llvmpipe, 960 × 540. Les appels de dessin passent de 14 à 9 au départ, de 37 à 34 en descente, de 39 à 34 au pilier, de 58 à 52 au virage, de 24 à 19 au raccord et de 54 à 44 en vue d’ensemble. Les tampons de rendu passent de 12,32 à 10,87 Mo. Sur disque, la scène et ses modèles occupent 1,59 Mo contre 1,95 Mo pour le seul GLB importé. La taille d’un export complet reste à mesurer.

**Fantômes.** Les 51 849 poses des douze enregistrements restent identiques. Aucune capsule ne touche les nouveaux rails ou piliers à ces poses. Seule l’empreinte de piste a changé dans les fichiers de trajectoire. Dans `provenance.json`, la rubrique `ressources` indique les tailles et les sommes SHA-256 actuelles, tandis que `captures` conserve l’empreinte du circuit au moment des courses physiques. Lecture, interruption et relance vérifiées en 300, 500 et 1000 cc, sans refaire les chronos en conduite physique.
- Export Web local, Chromium avec ANGLE sur AMD Radeon Graphics, sept bots, qualité 4 à demi-résolution, mesure de 15 secondes sur chaque départ. Le Club Alpinus atteint 56,6 images/s en moyenne et Le Blocus 2 52,5 images/s. Le 95ᵉ percentile des temps de trame est respectivement de 17,7 ms et 19,0 ms. Ce banc ne couvre pas un tour complet.

```sh
nice -n 10 node outils/banc_jeu.cjs web 15 /chemin/export-web --pistes alpinus,blocus_2 --qualite 4 --balade 0
```

Deux clients Godot headless ont rejoint un serveur WebSocket local. Les relevés de positions des notes, de l'enceinte, des ondes et du pont couvraient le premier changement de cible. L'écart maximal des horloges par rapport à l'origine médiane du serveur était de 9,43 ms sur les huit derniers relevés de chaque client. Le second client présentait un écart maximal de 4,44 ms. La latence Internet n'a pas été simulée.
