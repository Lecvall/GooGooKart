# Mine de braise

La galerie nord est à 4 m au-dessus des rails. Deux rampes de 14 m de long et 9,1 m de large permettent d’y monter. Les quatre groupes de colonnes arrêtent les projectiles. Le bassin de lave entoure le plateau octogonal et inflige 100 dégâts dès que le kart descend sous le seuil du quai.

Les deux wagonnets traversent l’arène à 8 m/s avec un espacement de 18 m. Leur position est calculée à partir du temps de manche répliqué. Le serveur vérifie le contact, inflige 30 dégâts et transmet une impulsion au kart. Un délai de 1,6 s empêche les coups à répétition pendant un contact. Les braises et la lueur des roches proviennent du décor et de son matériau partagé. Le préchauffage dessine la scène réelle dans un viewport de 16 × 16 pixels pendant la connexion.

## Lancer et reproduire

Depuis la racine du dépôt, après import Godot :

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --arene mine --bots 4 --port 19972
godot --path goo-goo-kart -- --rejoindre ws://127.0.0.1:19972
godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_mine.gd
```

Le générateur Blender recrée les trois maillages à couleurs de sommets :

```sh
nice -n 10 /snap/bin/blender -b --threads 4 --python outils/blender/mine/modeliser.py
```

## Vérifications

L’import Godot 4.7.2 et le lancement headless de 300 images passent sans erreur de script. Le test de scène vérifie les huit départs dégagés avec sol, les six cubes, les trois emplacements du Vénérarbre, les collisions et la hauteur des deux rampes en quatre points chacune.

Une bataille de 60 secondes avec deux clients headless et quatre bots s’est terminée sans erreur dans les trois journaux. Les quatre bots ont parcouru respectivement 180, 83, 90 et 63 m dans les dix dernières secondes, déplacements de réapparition compris.

## Comparaison visuelle

Les deux planches comparent le concept aux vues Godot. La perspective comprend quatre karts et les six cubes du jeu pour donner l’échelle. Le plan superpose les numéros de départ, les cubes cyan et les emplacements verts à la vue orthographique. Les images de poursuite proviennent du client en partie.

Les falaises et les wagonnets ont des facettes plus grandes que dans l’illustration. Les karts et les cubes restent à leur taille de jeu. Les trois emplacements du Vénérarbre sont réservés à sa future mécanique. Les cascades sont des rubans émissifs et les stocks de la galerie restent fixes.

## Mesures de rendu

| Périmètre | Résultat |
|---|---:|
| Décor seul, passe visible de la vue de trois quarts, GL Compatibility | 43 299 triangles, 6 appels |
| Ressources propres à la mine dans le PCK Web, entrées et alignement inclus, hors métadonnées communes | 1 231 484 octets |
| Partie Chromium, maxima par image, toutes passes, karts, effets et HUD compris | 221 800 triangles soumis, 370 appels |
| En jeu, 558 intervalles entre images | p95 16,8 ms, maximum 33,3 ms, aucun > 50 ms |
| Chargement complet, 32 intervalles entre images | p95 1 216,5 ms, maximum 1 683,2 ms, 13 > 50 ms |

Le budget du décor et le seuil en jeu sont tenus sur ce parcours. Le seuil de 50 ms au chargement du document est dépassé. La fenêtre comprend le démarrage WebAssembly et la connexion, sans attribution du temps à chaque ressource.

Une passe Chromium à 1 280 × 720, export release sans threads, AMD Radeon Renoir, ANGLE OpenGL ES 3.2. Le banc commence la mesure de jeu au retrait de l’écran de connexion. Il se lance avec Playwright accessible à Node et un export contenant index.html :

```sh
node outils/banc_mine_web.cjs /chemin/export captures/arenes/mine
```

Les tests kart, dégâts, piste, docks, réseau, combat, cubes, partie et dix scénarios de bonus à deux clients passent. Les suites bots et course demandent sept bots, et le cas drone demande trois clients. Ils restent non vérifiés dans la limite de deux clients et quatre bots imposée pour cette reprise.
