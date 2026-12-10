# Docks salés

La scène de 88 × 64 m se lance avec `GOOGOO_PORT=19493 godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --arene docks --bots 4`. Le bord sud donne sur la mer. Le kart réutilise sa dernière position sûre après une chute. Dans les deux flaques, l’autorité du kart réduit son adhérence à 25 % de la valeur sèche. La grue pivote côté client et sa charge suspendue est décorative.

Le plan conserve la rampe ouest à +2 m, les deux piles de conteneurs décalées et les points d’intérêt. La comparaison de trois quarts montre un béton plus uniforme, une mer moins détaillée et une lumière moins contrastée que l’illustration. Les trois emplacements du futur Vénérarbre sont libres.

## Mesures

| Mesure | Résultat |
|---|---:|
| Arène seule, vue de trois quarts GL Compatibility, passe visible | 34 120 triangles, 5 appels de dessin |
| Triangles supplémentaires de la passe d’ombres | 22 452 |
| Ressources propres aux docks dans le PCK Web, alignement et entrées inclus, hors métadonnées partagées | 1,25 Mo |
| Partie Chromium, maximum par image, toutes passes, karts, effets et interface inclus | 185 957 triangles soumis, 308 appels |
| Chargement, 33 intervalles entre images | p95 483,4 ms, maximum 916,6 ms, 9 intervalles > 50 ms |
| En jeu, 557 intervalles entre images | p95 16,7 ms, maximum 33,3 ms, aucun intervalle > 50 ms |

Un seul export Web release sans threads et une session Chromium en 1280 × 720 sur AMD Radeon Renoir, ANGLE OpenGL ES 3.2. Le parcours comprend une accélération et un virage. La mesure de chargement inclut le démarrage du moteur et utilise une page rechargée dans la même session pour corriger le port du serveur. Le banc transmet désormais le port directement via GOOGOO_PORT. La cible de 50 ms au chargement reste dépassée. Les budgets géométriques sont respectés par le décor. La soumission WebGL du jeu complet dépasse 150 appels et 60 000 triangles toutes passes confondues.

## Vérifications

- Import Godot et lancement headless de 300 images sans erreur de script.
- `godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_docks.gd` valide les huit départs, six cubes, trois emplacements, 21 solides, le profil de rampe et le rétablissement de l’adhérence.
- Deux clients headless et quatre bots pendant 60 secondes sans erreur. Les quatre bots ont parcouru respectivement 108, 29, 105 et 56 m sur les dix dernières secondes observées.
- Tests existants réussis pour le kart, les dégâts, la piste, le réseau, le combat, les cubes, la partie et les dix scénarios de bonus à deux clients. Les suites bots et course demandent sept bots, et le scénario drone demande trois clients. Ils dépassaient la limite de cette reprise et restent non vérifiés.
- Banc reproductible avec Playwright dans le chemin de modules de Node et un export contenant index.html : `node outils/essai_docks_web.cjs /chemin/export`. DOCKS_CHROMIUM accepte le chemin d’un exécutable Chromium.
