# HUD Grille de départ

Les planches [Bataille](comparaison-bataille.webp), [Course](comparaison-course.webp) et [États](comparaison-etats.webp) juxtaposent la maquette validée et le rendu Godot. Les huit captures PNG proviennent de parties locales. La [vue à 1280 × 720](bataille-720.png) a été rendue directement à cette résolution.

## Conditions des captures

En Bataille, un client Chromium rejoint sept bots. Pour reproduire les états, le scénario de capture demande au serveur d’attribuer un bouclier, d’appliquer des dégâts jusqu’à 18 PV, d’activer le pouvoir puis de déclencher un ordre de Rémy et une élimination. Le client reçoit les mêmes mises à jour réseau qu’en partie. La capture de l’ordre montre une recharge à 40 % et 18 secondes restantes.

En Course, deux clients du pilote d’essai accomplissent deux tours sur la piste de test. Les captures couvrent le départ, le mauvais sens, le deuxième tour et les résultats. Le classement adapte sa hauteur au nombre de participants. Les écarts pendant la course comparent les chronos reçus au dernier point de passage commun observé. La précision dépend de la cadence de publication du serveur. À l’arrivée, le HUD utilise les temps officiels. Maintenir Tab ou Select affiche aussi le temps du tour en cours.

## Mesures Chromium

| Scénario | Taille du navigateur | Images | Médiane | 95ᵉ percentile | Maximum | Intervalles > 50 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Bataille, accélération pendant 6 secondes, huit karts | 1280 × 720 | 358 | 16,7 ms | 16,8 ms | 33,4 ms | 0 |
| Course, banc du dépôt de la connexion aux résultats puis accélération | 900 × 540 | 927 | — | — | 50,0 ms | 0 |

Les chiffres représentent les intervalles entre deux appels de `requestAnimationFrame` dans Chromium avec l’export Web local. Sur la machine chargée pendant une passe précédente en Bataille, 5 des 208 intervalles dépassaient 50 ms, avec un maximum de 83,4 ms. Le seuil a donc été tenu sur les passes finales, sans garantie sous toutes les charges.

Les quinze images du HUD occupent 65 900 octets en WebP et 415 040 octets de pixels importés, mesurés dans Godot par lecture des textures. La différence de mémoire graphique au préchauffage, atlas de glyphes inclus, est de 858 618 octets sur GL Compatibility natif. Le diagnostic Chromium mesure 32 990 727 octets pour toutes les textures en partie. Les quatre ressources suivies par le diagnostic des menus sont absentes du cache une fois le client connecté.

## Fidélité et vérifications

Les icônes, portraits, cadre et médaille proviennent des sources des maquettes. Les panneaux reprennent les coordonnées de référence en 1920 × 1080. Les noms longs réduisent leur corps pour laisser visibles le score et le repère MOI. Le créneau vide a une bordure continue, le halo est dessiné dans Godot et les portraits de classement ont des angles droits. Le pouvoir prêt comporte le raccourci F / Y demandé.

Depuis la racine du dépôt, lancer une partie avec `godot --path goo-goo-kart -- --solo`. Le rendu est dans `ui/hud/grille.gd`, les données de Bataille dans `ui/hud.gd` et celles de Course dans `modes/course/affichage.gd`. Le seul branchement extérieur ajoute le préchauffage du HUD à la préparation Web du menu.

L’import Godot 4.7.2 et le démarrage headless de 300 images avec le pilote audio Dummy terminent sans erreur de script. Les trois scripts de `goo-goo-kart/tests/` et les sept essais réseau, combat, cubes, partie, bonus, course et bots ont chacun abouti. Des attentes chronométrées de combat, cubes et partie ont échoué sur des passes intermédiaires avant de réussir sur reprise.
