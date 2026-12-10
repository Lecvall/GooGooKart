# Docks salés

La scène de 88 × 64 m se lance avec `GOOGOO_PORT=19493 godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --arene docks --bots 4`. Le bord sud donne sur la mer. Le kart réutilise sa dernière position sûre après une chute. Dans les deux flaques, l’autorité du kart réduit son adhérence à 25 % de la valeur sèche. La grue pivote côté client et sa charge suspendue est décorative.

Le plan conserve la rampe ouest à +2 m, les deux piles de conteneurs décalées et les points d’intérêt. Les trois MultiMesh regroupent huit barils, cinq barrières Jersey et six plots. Les barrières ont une collision, les petits accessoires sont décoratifs. La main courante jaune suit tout le périmètre et son segment sud reste franchissable pour conserver le danger de chute. Le phare rouge et blanc occupe un îlot à 28 m au-delà du bord nord. Les ombres directionnelles portent à 62 m en une seule passe orthographique. Le cliché de trois quarts dispose quatre karts et les six cubes du jeu pour donner l’échelle. Le plan superpose les repères de scène à une vue orthographique. Les deux vues de poursuite proviennent d’une partie Chromium.

## Mesures de la dernière passe

| Mesure | Résultat |
|---|---:|
| Arène seule, vue de trois quarts GL Compatibility, passe visible | 44 805 triangles, 12 appels de dessin |
| Triangles supplémentaires de la passe d’ombres | 33 895 |
| Ressources propres aux docks dans le PCK Web, alignement et entrées inclus, hors métadonnées partagées | 1,49 Mo |
| Partie Chromium, maximum par image toutes passes, karts, effets et interface inclus | 222 551 triangles soumis, 324 appels |
| Chargement complet du document, 32 intervalles entre images | p95 1 250 ms, maximum 1 533,3 ms, 11 intervalles > 50 ms |
| En jeu, 559 intervalles entre images | p95 16,7 ms, maximum 33,3 ms, aucun intervalle > 50 ms |

Un export Web release sans threads, un navigateur Chromium en 1280 × 720 sur AMD Radeon Renoir, ANGLE OpenGL ES 3.2. Le banc observe le retrait du rail HTML de chargement pour dater la première image de jeu. Le parcours comprend une accélération et un virage avant la prise des deux captures. Le maximum de chargement inclut le démarrage WebAssembly. Cette mesure ne permet pas d’attribuer ce maximum au chargement du quai.

À l’inscription, le serveur envoie le changement d’arène avant de créer le kart du client. L’écran de connexion opaque couvre déjà le rendu à ce moment. Les docks dessinent maintenant leur monde réel dans un petit viewport pendant cette phase pour préparer ciel, eau, peinture et ombres. Le menu attend le kart local et un dessin Web avant de lever l’écran. Aucun changement dans partie.gd ou le menu.

## Vérifications

- Import Godot et lancement headless de 300 images sans erreur de script.
- `godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_docks.gd` valide les huit départs, six cubes, trois emplacements, 24 solides, le profil de rampe et le rétablissement de l’adhérence.
- Dernière passe : deux clients headless et quatre bots pendant 60 secondes sans erreur. Les quatre bots ont parcouru respectivement 118, 149, 54 et 64 m sur les dix dernières secondes observées.
- Première passe : tests existants réussis pour le kart, les dégâts, la piste, le réseau, le combat, les cubes, la partie et les dix scénarios de bonus à deux clients. Les suites bots et course demandent sept bots, et le scénario drone demande trois clients. Ils dépassaient la limite de cette reprise et restent non vérifiés.
- Banc reproductible avec Playwright dans le chemin de modules de Node et un export contenant index.html : `node outils/essai_docks_web.cjs /chemin/export`. DOCKS_CHROMIUM accepte le chemin d’un exécutable Chromium.
