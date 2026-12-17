# Intégration des quatre fantômes

La partie autoritaire choisit les références à la mise en grille, y compris en solo et en revue. `Course.avancer()` applique la pose juste avant `mesurer()`. Le pas 0 correspond au feu vert. L’index continue à chaque tour et repart de zéro à chaque départ. Portes, chronos monotones et résultats restent ceux de la course en cours.

Le pilote physique conserve son identité et ses commandes visibles. Il reprend la main pour une référence absente ou incompatible, un autre départ, un replacement imprévu ou une fin de trace sans arrivée validée. La balade, une relève en cours de manche et GooGoo restent physiques. Les clients distants gardent la synchronisation et l’interpolation habituelles. Le menu solo peut fournir `Partie.piste_solo` avant inscription. Le défi Or reste réservé aux cinq circuits historiques à 1 000 cc hors revue.

## Mesures sur copie

En Course à 1 000 cc avec objets, après balade, un humain immobile et un bot ordinaire, les 16 arrivées et les 1 784 franchissements correspondent aux pas des [captures physiques](../goo-goo-kart/bots/trajectoires/provenance.json). Les colonnes de médailles donnent les indices d’arrivée à 60 Hz. Aucun de ces indices ne sert de chrono serveur.

| Circuit | Portes par kart | Diamant | Or | Argent | Bronze |
|---|---:|---:|---:|---:|---:|
| Hmigo | 117 | 2339 | 2360 | 2810 | 3693 |
| Blocus 2 | 135 | 2288 | 2301 | 2672 | 3743 |
| Alpinus | 116 | 2463 | 2485 | 3342 | 3915 |
| Voie Lardon | 78 | 1976 | 1977 | 2521 | 3616 |

- [Choix du mode](../goo-goo-kart/tests/essai_choix_trajectoires.gd) sur Hmigo avec les ressources installées, 25 contrôles hybrides et 23 en pilotage forcé, zéro erreur. Pour forcer le pilotage, ajouter `--fantomes-physiques` après `--` au lancement local. `kart.trajectoire_active()` indique la lecture côté autorité.
- Hmigo Speedrun à 1 000 cc, départ puis relance après décollage, zéro écart de position et de pas de porte pour les quatre. Replay humain 20 Hz piloté par Or, 20 contrôles réussis, écart final d’un pas. Sur GooGoo à 1 000 cc après relance, quatre arrivées physiques et un saut de Diamant au-dessus de la barrière fermée au pas 421. Sur la version testée du Grand Tirage, quatre arrivées physiques de 135 portes, défi Or inactif.
- Paquet « Serveur Linux » exécuté localement sur Godot x86-64, 48 lecteurs actifs sur 48 au démarrage. Export Web dans Chromium muet, 48 ressources compatibles et quatre lecteurs actifs en revue à 1 000 cc sur chacun des circuits. Sur Voie Lardon, les 312 passages et les quatre arrivées en revue accélérée sont aux mêmes pas. La normalisation des repères magnétiques au millième corrige un écart de calcul mesuré de 1,36 µm sur la grille Web.

## Limites

Godot 4.7.2, profils isolés, pilote audio Dummy pour les commandes Godot, Chromium muet sur boucle locale. Exécution accélérée, aucune mesure Pi ou de capacité réseau. La mise en grille complète a pris 77–115 ms en Course native et 96–163 ms en revue Web sur ces essais ponctuels, avant le décompte. Sur Voie Lardon, un seul pas sépare Diamant et Or. Le chrono mural peut donner une égalité si le moteur rattrape plusieurs pas dans une image.

Les sondes et journaux temporaires se trouvent dans `/tmp/ggk-integration.EgPQzZ/`. Le banc de replay humain signale des ressources encore en mémoire à la fermeture accélérée. La sonde Web signale l’absence de la musique de course exclue du paquet. L’essai Web a utilisé les options audio normales de l’export dans le navigateur muet après un échec au démarrage en injectant Dummy dans le moteur WebAssembly.
