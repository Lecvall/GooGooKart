# Toits du néon

Trois toits occupent **138,6 × 115,5 m**. Les deux terrasses nord culminent à +4 m. Chacune rejoint la terrasse octogonale sud par une passerelle oblique de 8,6 m de large. La montée gagne 4 m sur 29,9 m de trajet horizontal. Les tremplins opposés laissent 4 m de vide entre leurs lèvres. Les climatiseurs et les enseignes gardent leur échelle avec au moins 18 m entre les climatiseurs et les supports de panneaux au nord. Le kart reprend sa dernière position sûre après une chute.

Huit groupes occupent le toit sud. Deux édicules d’escalier, deux réservoirs sur pieds, deux climatiseurs doubles, une pile de caisses et une paire de conduits protègent les flancs. Le passage le plus étroit entre les enveloppes de collision mesure 20,13 m. Le centre conserve une aire libre de 20 × 19 m. Les édicules ont des hachures de service, les entrées de passerelle des chevrons, et les regards métalliques affleurent les dalles de deux teintes.

Les pans coupés du toit sud mesurent 13 m sur chacun des deux axes. Les bandes de danger suivent les huit côtés. Les coudes des deux collecteurs violets sortent du pan sud-ouest. Les façades nord descendent jusqu’à la rue avec six étages de fenêtres. Les ventilos et les faisceaux restent fixes. La rue est visible en regardant dans le vide depuis le bord ; en vue héros, les façades donnent l'échelle de la crevasse. Les trois emplacements du Vénérarbre restent libres pour la mécanique future.

## Temps d’image Chromium

Le témoin sur l’ancienne arène a reproduit la pause de 83,3 ms. À cet instant, Chromium n’avait effectué aucune nouvelle liaison de programme WebGL depuis le retrait de l’écran de connexion. Sur une deuxième version avec les quatre lumières omni supprimées mais encore 34 appels de décor, une pause de 83,4 ms persistait. Ces observations ne suffisent pas à isoler une cause unique.

Les couleurs des bâtiments, équipements et néons sont désormais stockées aux sommets des maillages. Les six couverts répétés utilisent trois MultiMesh. Chaque lot utilise une surface peinte et une surface lumineuse. Le toit ajoute une surface pour les dalles. Les néons sont indépendants des sources de lumière. L’arène dessine ces surfaces, son ciel et ses marquages sous l’écran de connexion dans un viewport de 64 × 64 qui partage le monde du jeu. Le banc compte les liaisons WebGL et enregistre le nombre de dessins, les triangles et l’instant des pauses.

| Mesure | Résultat |
|---|---:|
| Décor seul en vue de trois quarts, passe visible GL Compatibility | 44 724 triangles, 13 appels |
| Ressources propres à l’arène dans le PCK Web, alignement et entrées inclus, hors métadonnées communes | 1 020 284 octets |
| Partie complète, maxima par image toutes passes avec karts, effets et interface | 186 207 triangles, 327 appels |
| Chargement du document jusqu’au retrait du rail HTML | 32 intervalles, p95 1 583,2 ms, maximum 1 966,6 ms, 11 intervalles > 50 ms |
| Partie en jeu | 559 intervalles, p95 16,7 ms, maximum 33,3 ms, aucun intervalle > 50 ms |

Chromium en 1280 × 720, GPU AMD Radeon Renoir via ANGLE OpenGL ES 3.2, export Web release sans threads. Trois passes de mise au point avec le rendu groupé ont mesuré respectivement 559, 558 et 557 intervalles en jeu, à 33,3 ms maximum et sans liaison de programme en jeu. Les deux parcours du toit rempli ont donné chacun 559 intervalles en jeu, à 33,3 ms maximum et sans liaison de programme en jeu. Le second parcours, utilisé pour les captures en poursuite et le tableau ci-dessus, compte 108 liaisons au chargement. Le chargement inclut le démarrage de WebAssembly et reste au-dessus de 50 ms.

## Vérifications et reproduction

- Import et démarrage headless de 300 images sans erreur de script.
- Le test dédié vérifie les huit apparitions libres orientées vers le centre, les six cubes, les trois emplacements d'arbre, les trois dalles sur une grille de 2 m, les rayons de caméra contre les panneaux et le garde-corps, le franchissement des deux passerelles et du saut dans les deux sens et la récupération après chute. Il lance la capsule réelle du kart contre chacune des formes d’obstacle isolées dans les deux sens à 28 m/s, soit 166 impacts réussis.
- Partie de 60 s sur le grand plan avec un serveur, deux clients headless et quatre bots. Aucune erreur. Les quatre bots ont parcouru 66, 49, 73 et 65 m dans les dix dernières secondes, en écartant les déplacements supérieurs à 30 m/s plus 30 cm de tolérance par échantillon.
- Suites de la première livraison réussies pour le kart, les dégâts, la piste, les Docks, la Mine, le réseau, le combat, les cubes, la partie et les dix scénarios de bonus à deux clients. Les suites course et bots requièrent sept bots et cinq scénarios de bonus requièrent trois clients. Le plafond de la mission était de quatre bots et deux clients.

Depuis la racine du dépôt, ces commandes régénèrent les éléments, exécutent le contrôle, puis ouvrent le serveur.

```sh
nice -n 10 /snap/bin/blender -b --threads 4 --python outils/blender/toits/construire.py
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart --import
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_toits.gd
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --port 19868 --arene toits --bots 4
```

Le banc se lance avec Playwright dans le chemin de modules Node et le binaire Chromium dans TOITS_CHROMIUM. La commande est `nice -n 10 node outils/blender/toits/banc_web.cjs /chemin/export-web captures/arenes/toits`.

## Correction des surfaces superposées

Les vues [avant](z-fighting-avant.png) et [après](z-fighting-apres.png) sont prises en 1280 × 720 dans Godot natif, avec la caméra de poursuite du kart à (16, 0,1, 17), face à la pile de caisses est. Les plaques et les cerclages montrent le défaut dans la première vue. Les panneaux en arrière-plan deviennent lisibles quand leurs couches décoratives passent devant le boîtier.

Le contrôle compare les triangles en coordonnées monde, y compris les instances MultiMesh, au sein d’un même lot et entre les lots. Il retient les recouvrements surfaciques entre faces quasi parallèles séparées de moins de 2 cm. Le CSV indique les deux surfaces, leurs centres, leur écart, l’aire recouverte et le sens des normales. Il recense aussi les contacts internes et les détails près d’un support.

Depuis la racine du dépôt, après import dans Godot, lancer les commandes successivement.

```sh
mkdir -p /tmp/maillages-arenes
nice -n 10 godot --audio-driver Dummy --path goo-goo-kart \
  -s "$PWD/outils/maillages_arenes.gd" -- /tmp/maillages-arenes
nice -n 10 uv run --with numpy --with shapely outils/chevauchements_arenes.py \
  /tmp/maillages-arenes/*.txt > /tmp/chevauchements.csv
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart \
  -s "$PWD/outils/maillages_arenes.gd"
nice -n 10 godot --audio-driver Dummy --path goo-goo-kart --resolution 1280x720 \
  -s "$PWD/outils/blender/toits/capturer.gd" -- /tmp/toits-poursuite.png
```

Le lancement headless charge Toits du néon, Lac gelé, Docks et Mine. Les scènes et leurs ressources de collision restent identiques.

| Arène | Aire cumulée avant | Aire cumulée après |
|---|---:|---:|
| Toits du néon | 998,82 m² | 2,71 m² |
| Lac gelé | 0,54 m² | 0,03 m² |
| Docks | 16 502,26 m² | 1,80 m² |
| Mine | 89,59 m² | 4,06 m² |

Le tableau cumule les intersections entre triangles de même orientation séparés de moins de 2 mm. C’est une mesure des paires détectées, qui peut compter plusieurs fois la même zone. Le CSV conserve aussi les paires entre 2 mm et 2 cm et les faces d’orientation opposée.
