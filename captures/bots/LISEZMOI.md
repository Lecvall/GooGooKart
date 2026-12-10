# Bots de Bataille

Depuis la racine du dépôt, ces commandes lancent une partie dédiée, un client PC ou une partie Solo.

```sh
GOOGOO_PORT=9190 godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --bots 7 --bots-niveau normal
godot --path goo-goo-kart -- --rejoindre ws://127.0.0.1:9190 --pseudo Pilote
godot --path goo-goo-kart -- --solo
```

Le serveur dédié démarre avec zéro bot par défaut. Avec `--mode course`, il réserve la grille aux humains et ignore `--bots`. `remplir_bots(n)` fixe le nombre souhaité, entre 0 et 8. Un humain a priorité et un bot revient lorsqu’il libère sa place. Les scores et les éliminations utilisent les mêmes règles pour tous. Les identifiants de bots sont négatifs et uniques dans la partie. Le champ `joueurs` du statut compte les humains connectés et `bots` compte les adversaires simulés.

Le Solo emploie le pair hors ligne de Godot. Il démarre avec GooGoo et sept bots, accepte aussi `--bots` et `--bots-niveau`. L’export Web local a démarré dans Chromium avec `index.html?solo=1`. Le serveur et la physique tournent alors dans le navigateur. Les appareils mobiles et Safari restent à tester.

## Conduite et difficulté

La conduite dans `goo-goo-kart/bots/conduite.gd` alterne recherche de cube, chasse et marche arrière. Elle échantillonne les obstacles devant le kart, évite les pièges à courte distance, et vise un point à chaque pas de physique. Après trois échecs de progression, le kart rejoint un départ libre. Les commandes forcées de Rémy, la paralysie et l’inversion s’appliquent sur le serveur qui possède le kart.

| Niveau | Intervalle entre décisions | Angle maximal de tir | Choix de cible |
|---|---:|---:|---|
| facile | 240 ms | 16° | distance |
| normal | 140 ms | 10° | distance, visibilité et PV |
| difficile | 100 ms | 6° | poids accru de la visibilité et des PV |

Le bot guette une cible alignée pour la Knacki, un poursuivant pour la mine et un adversaire proche pour le bouclier. Il utilise l’eau gazeuse pour charger ou se dégager, et les pop-ups dès qu’il a un adversaire. Hmigo et Carbo-man attendent un adversaire à moins de 7 m pour leur googoo time. Les pilotes dont le pouvoir est marqué « Bientôt » conservent cette limitation. L’évitement est local et peut occasionner plusieurs manœuvres autour d’un obstacle.

## Vérification en jeu

`python3 outils/essai_bots.py` observe 120 secondes avec sept bots et un témoin headless, puis connecte un renfort. Il vérifie les traces de combat, le dégagement, la réplication des arrivées et les compteurs du statut. La première mesure locale a produit 59 ramassages, 9 roquettes, 30 activations de pouvoir et 7 éliminations adverses avant l’entrée du renfort. Un bot a éliminé le témoin. Le renfort a remplacé un bot et le serveur en a recréé un après son départ.

| Capture | Situation |
|---|---|
| [Rencontre](bataille-1.jpg) | Des bots convergent vers la rampe. |
| [Bouclier](bataille-2.jpg) | Un bot protégé croise un adversaire. |
| [Vue du joueur](bataille-3.jpg) | Deux bots en Solo, vus du kart de GooGoo. |

## Intégration

La synchronisation des karts reste celle du jeu. Les points communs à fusionner sont l’inscription dans `partie.gd`, le tir dans `combat.gd` et l’application des effets sur le propriétaire dans `pouvoirs.gd`. Pour les salons, appeler `remplir_bots(config.bots)` sur la partie de Bataille concernée et limiter les points de réapparition et les cubes à son arène. La scène de démarrage sélectionne le Solo ou la scène de menu habituelle. Les scripts et scènes des menus sont intacts.

## Coût du serveur

Les mesures portent sur le processus Godot dédié avec sept bots normaux et un client connecté. Le CPU correspond à la différence de temps utilisateur et système sur l’intervalle, en pourcentage d’un cœur. La mémoire est la RSS maximale observée par échantillonnage toutes les dix secondes.

| Hôte | Fenêtre de mesure | CPU approximatif | RSS |
|---|---:|---:|---:|
| PC Ryzen 5 4600H, journal de positions actif | 110 s | 19 % | 121 Mio |
| Raspberry Pi 5, pack serveur, port 9190 | 60 s | 13 % | 116 Mio |

Sur le Pi, la boucle headless a affiché 144 à 145 images/s. Le client a vu huit karts et le serveur a enregistré des impacts et une élimination. La charge observée convient à une partie complète dans cette arène. Cette mesure couvre un salon avec un seul client réseau. Le serveur temporaire a été arrêté, son répertoire supprimé et le port 9190 vérifié libre.

Le test automatisé de deux minutes a compté 62 cubes, 10 roquettes, 29 pouvoirs, 9 éliminations adverses et 32 reprises de progression après blocage. Les essais kart, dégâts, réseau, combat, cubes, partie et bonus passent. Les onze scénarios du banc Chromium passent également. L’import Godot 4.7.2 et le démarrage headless de 300 images avec audio Dummy se terminent sans erreur de script.
