# Toits du néon

Trois terrasses occupent 84 × 70 m. Les deux toits arrière culminent à +4 m. Deux passerelles inclinées de 8,6 m de large permettent de contourner le saut central de 4 m. Le vide ramène le kart à sa dernière position sûre avec la mécanique commune. Le GLB réunit les équipements, les terrasses et la ville en trois maillages. Le générateur Blender produit les collisions convexes à partir des contours des surfaces roulantes, des climatiseurs, des garde-corps, des pieds et des écrans.

La planche de trois quarts dispose trois karts et les cubes du jeu pour donner l’échelle. Le plan montre les repères effectivement présents dans la scène. Les deux vues de poursuite proviennent d'une partie Chromium avec quatre bots. Les ventilateurs, la parabole et les faisceaux de projecteurs sont décoratifs et fixes. Le ciel et les reflets colorés du revêtement sont procéduraux. Les fenêtres et les enseignes ont des aplats émissifs et les tours ont moins de détails que sur l’illustration. Les trois emplacements du Vénérarbre restent disponibles pour la future mécanique.

## Mesures

| Mesure | Résultat |
|---|---:|
| Décor seul, vue de trois quarts, passe visible GL Compatibility | 34 742 triangles, 31 appels |
| Ressources propres à l’arène dans le PCK Web, alignement et entrées inclus, hors métadonnées communes | 756 104 octets |
| Partie complète Chromium, maxima par image toutes passes avec karts, effets et interface | 140 591 triangles, 351 appels |
| Chargement du document jusqu’au retrait du rail HTML, 34 intervalles | p95 1 599,9 ms, maximum 1 600 ms, 10 intervalles > 50 ms |
| En jeu, 555 intervalles | p95 16,7 ms, maximum 83,4 ms, 2 intervalles > 50 ms |

Le seuil de 50 ms a été dépassé au chargement et en jeu. La passe unique ne permet pas d’attribuer ces pauses à un élément précis. Le chargement inclut le démarrage WebAssembly. Le préchauffage rend le monde réel dans un viewport de 32 × 32 sous l’écran de connexion. Export Web release sans threads, Chromium 1280 × 720, GPU AMD Radeon Renoir via ANGLE OpenGL ES 3.2.

## Lancement et vérifications

```sh
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --port 19868 --arene toits --bots 4
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_toits.gd
```

- Import Godot et lancement headless de 300 images sans erreur de script.
- Test dédié réussi sur les huit départs libres orientés vers le centre, les six cubes, les trois emplacements d'arbre, les rayons de caméra contre les panneaux et le garde-corps, la traversée des deux passerelles, le saut dans les deux sens et la récupération après chute.
- Serveur et deux clients headless pendant 60 secondes sans erreur. Les quatre bots ont parcouru environ 79, 91, 48 et 79 m dans les dix dernières secondes, après retrait des déplacements excédant 30 m/s plus 30 cm de tolérance par échantillon.
- Tests existants réussis pour le kart, les dégâts, la piste, les Docks, la Mine, le réseau, le combat, les cubes, la partie et les dix scénarios de bonus à deux clients. Les suites course et bots requièrent sept bots. Cinq scénarios de bonus requièrent trois clients. Ils dépassaient la limite de cette reprise et restent non vérifiés.
- Rejouer le banc avec Playwright dans le chemin de modules Node et le chemin du binaire Chromium dans TOITS_CHROMIUM. La commande est `nice -n 10 node outils/blender/toits/banc_web.cjs /chemin/export-web captures/arenes/toits`.
- Régénérer le décor et les collisions depuis la racine avec `nice -n 10 /snap/bin/blender -b --threads 4 --python outils/blender/toits/construire.py`, puis importer le projet.
