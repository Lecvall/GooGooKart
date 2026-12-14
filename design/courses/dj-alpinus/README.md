# Club Alpinus

Le [croquis](croquis.png) se lit départ en bas vers la gauche. La courbe de référence passe à gauche du batteur. Sa symétrique à droite partage les portes et les distances. Le serveur conserve la voie choisie pour le replacement. Les deux voies se rejoignent avant la montée au « 67 ».

## Sources

[Club.blend](Club.blend) contient les éléments du décor, les deux DJ articulés et une prévisualisation à 30 images/s. Le visage, les lunettes, le skate et le bijou proviennent du glTF du pilote. [club.py](club.py) reconstruit le fichier dans une scène Blender de travail vide via le MCP Blender. Il faut donner à `__file__` le chemin absolu du script. Le script réinitialise la scène, écrit la courbe Godot et exporte les pièces au repos dans `club.glb` avant la mise en scène des animations de prévisualisation.

Le script Godot pilote les pivots, les lots de spectateurs, les notes et les trois corps cinématiques selon le temps physique. La graine 674901 est fixe, y compris en simulation. Le serveur recale les clients toutes les douze étapes de physique et applique les paralysies de Course. Les positions des notes sont conservées en mémoire indépendamment du rendu headless.

## Vérification

Depuis `goo-goo-kart`, exécuter les commandes séparément.

```sh
nice -n 10 godot --headless --import
nice -n 10 godot --headless --fixed-fps 60 -s tests/audit_sols.gd -- alpinus
nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_alpinus.gd
nice -n 10 godot -- --solo --mode course --piste res://modes/course/alpinus/alpinus.tscn --bots 3 --cylindree 150
```

L'audit suit chaque triangle du dessus du ruban exporté, y compris les deux voies. Les dalles convexes se recouvrent sous le maillage. Le séparateur central est exclu des requêtes qui visent le sol. Les trois tabliers sont contrôlés à plat puis aux deux extrêmes. Le test de Course parcourt les portes dans les deux sens de contournement du DJ et vérifie aussi le maintien d'un kart sur le pont pendant dix secondes.

Les [captures](../../../captures/course/alpinus) utilisent la caméra de poursuite à des positions choisies. Les numéros 1 à 5 reprennent les points du croquis. La 0 montre le départ, la 6 le passage de gauche et la 7 la vue d'ensemble avec brouillard désactivé.

## Mesures locales

- Tracé Godot de 2 971,28 m. La chaussée commune passe de 18 à 40 m. Chaque branche mesure 20 m en coupe transversale du couloir, avec 16,65 m au plus court entre les bords obliques. L'altitude passe de 0 à environ 36 m.
- Godot 4.7.2, physique à 60 Hz. Un bot seul sur un tour avec les obstacles actifs, départ arrêté, temps calculé en pas physiques. 160,08 s en 150cc et 71,98 s en 1000cc. Aucun appel à `Course.replacer`.
- 262 071 points sur le ruban et 12 915 sur les tabliers. Aucune anomalie de rayon vertical, de rayon oblique ou de balayage de la capsule à 49 m/s. Écart vertical maximal de 5,13 cm pour le kart immobile sur le pont après stabilisation.
- Export Web local, Chromium avec ANGLE sur AMD Radeon Graphics, sept bots, qualité 4 à demi-résolution, mesure de 15 secondes sur chaque départ. Le Club Alpinus atteint 56,1 images/s en moyenne et Le Blocus 2 53,9 images/s. Le 95ᵉ percentile des temps de trame est de 19,8 ms sur les deux cartes. Ce banc ne couvre pas un tour complet.

```sh
nice -n 10 node outils/banc_jeu.cjs web 15 /chemin/export-web --pistes alpinus,blocus_2 --qualite 4 --balade 0
```

Deux clients Godot headless ont rejoint un serveur WebSocket local. Les relevés de positions des notes, de l'enceinte, des ondes et du pont couvraient le premier changement de cible. L'écart maximal des horloges par rapport à l'origine médiane du serveur était de 9,5 ms sur les huit derniers relevés de chaque client. La latence Internet n'a pas été simulée.
