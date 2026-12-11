# Fluidité en partie

Le commit `171750d` ajoute uniquement les bancs à la référence `23b34b1`. Pour rejouer la comparaison, lancer les mêmes commandes sur `171750d` et sur la branche corrigée. Les parties de test sont privées. Le Pi utilise ses propres copies temporaires du projet importé, des ports loopback distincts et le binaire ARM64 habituel. Le service public et ses salons restent indépendants des bancs.

**La principale source des grandes pauses en solo Web est le rendu à froid.** Sur l’arène d’essai, l’intervalle Godot maximal atteint 3,74 s, et les appels WebGL de compilation ou de liaison dépassant 5 ms cumulent 3,52 s sur la minute corrigée. La médiane reste à 16,7 ms. Le parcours en salon préchauffe les karts derrière son écran de connexion, à la différence du solo. La valeur de 3,74 s concerne le démarrage de la manche solo.

En réseau dégradé, l’attente du serveur domine le ressenti des actions : le bouclier met environ 132 ms à apparaître après la demande. Le lissage corrigé réduit l’erreur moyenne des bots distants de 0,85 à 0,64 m. Sur le Pi, les trois salons testés passent de 40,5 à 25,3 % d’un cœur au total sans intervalle physique supérieur à 33 ms. La charge serveur est la source la moins préoccupante dans ce scénario. Chromium conserve sensiblement la même cadence après les corrections.

## Protocole reproductible

Après l'import Godot, lancer chaque commande locale sous `flock /tmp/googookart-banc.lock nice -n 10`. Le projet de référence reçoit les mêmes sondes et le même scénario que la version corrigée.

```sh
godot --headless --path goo-goo-kart --import
node outils/banc_jeu.cjs natif 60
mkdir -p /tmp/ggk-export-banc
godot --headless --path goo-goo-kart --export-release Web /tmp/ggk-export-banc/index.html
node outils/banc_jeu.cjs web 60 /tmp/ggk-export-banc
python3 outils/banc_pi.py goo-goo-kart --godot /chemin/vers/godot
python3 outils/banc_reseau.py goo-goo-kart --godot /chemin/vers/godot
```

Le banc Chromium utilise Playwright, résolu par Node (par exemple via `NODE_PATH`). Le banc natif requiert un affichage X11 et le banc réseau exige Python 3.8 ou ultérieur sous Linux. Les deux commandes Python sont à lancer sur le Pi pour reproduire les chiffres du serveur. Elles terminent leurs propres processus. La mesure CPU emploie les temps utilisateur et système des processus enfants et exprime 100 % pour un cœur entier.

**Rendu.** Chaque parcours dure 60 secondes de temps réel après l’entrée en phase de jeu à huit karts, hors chargement. Le solo utilise le kart humain et la caméra de jeu, sept bots, l’accélérateur maintenu et deux secondes de braquage toutes les cinq secondes. Le scénario déclenche une mine et un bouclier ensemble toutes les quatre secondes, en plus des pouvoirs des bots. Cette configuration comprend la simulation locale des bots. La sonde chronomètre chaque intervalle de traitement avec une horloge monotone. Les primitives sont celles que compte Godot, HUD et passes d’ombres inclus. Les moyennes de dessin dépendent aussi du cadrage et des combats. Les durées natives sont plafonnées à 60 images/s au lancement. Les pointes isolées restent sensibles à l’ordonnancement du bureau.

**Réseau.** Un serveur, un client humain en mouvement et sept bots communiquent via un relais TCP loopback. Le débit comprend les octets du flux WebSocket dans chaque sens, hors en-têtes IP/TCP. Le scénario dégradé impose 60 ms dans chaque sens et, pour 1 % des blocs d’au plus 1 460 octets, un délai de récupération supplémentaire de 120 ms qui retient aussi les blocs suivants. C’est une approximation de la retransmission TCP, sans simulation du contrôle de congestion. Les deux journaux partagent l’horloge du Pi. Le banc interpole linéairement les positions serveur entre relevés à environ 10 Hz. Un saut compté correspond à un déplacement client supérieur à 5 m entre relevés consécutifs, réapparitions comprises. Les temps de tir vont de la demande d’objet à la création du bouclier chez le client. Le pouvoir de GooGoo est mesuré de la demande à la création de sa flaque. Le rendu et le délai d’affichage de l’écran ne sont pas inclus.

**Serveur.** Les mesures portent sur un salon puis trois salons simultanés de sept bots en bataille, sans clients abonnés aux synchronisations. Les intervalles entre deux rappels physiques incluent l’ordonnancement du processus. Les rappels rapprochés permettent à Godot de rattraper un retard. La bande passante du salon avec client est mesurée séparément.

## Serveur dédié sur Raspberry Pi 5

| Charge | CPU avant (% d’un cœur) | CPU après | p99 physique avant → après (ms) | Max avant → après (ms) | Intervalles > 33 ms |
|---|---:|---:|---:|---:|---:|
| Un salon | 12,0 | 8,2 | 21,1 → 21,2 | 22,6 → 22,5 | 0 → 0 |
| Trois salons, cumul CPU | 40,5 | 25,3 | 21,2 → 21,2 | 25,0 → 23,5 | 0 → 0 |

À trois salons, les colonnes temporelles indiquent le pire des trois processus. Chaque salon a exécuté 3 599 à 3 600 intervalles sur 60 s. L’économie CPU cumulée atteint environ 38 %. Les préchargements des scènes et des ressources de skin persistent dans le PCK dédié. La correction économise les instances et le traitement des modèles. Supprimer leurs dépendances au chargement demanderait de séparer la scène de simulation de celle de présentation. La physique à 60 Hz, les collisions Jolt, la fréquence de décision des bots (0,14 s au niveau normal) et le modèle d’autorité restent ceux du jeu.

## Corrections

- Le serveur headless garde le pivot dont le combat règle la visibilité. Il évite la création des modèles, l’animation des roues et l’installation des émetteurs de particules de chaque kart.
- Chaque kart faisant autorité retrouve ses états de conduite dans un seul parcours des effets. Les cubes réutilisent la même liste de concurrents pour un tick.
- Les émetteurs de dérapage, poussière et turbo reçoivent leurs paramètres aux changements d’état. Un changement de modèle réinitialise ces paramètres.

## Réplication et réponse aux commandes

Le synchroniseur envoie neuf propriétés à un intervalle configuré de 33 ms : transformée, vélocité, vitesse avant, volant, contact au sol, dérapage, sens de dérapage, palier et turbo restant. L’autorité d’un kart humain demeure son client. Le serveur conserve l’autorité de ses bots, des tirs et des pouvoirs.

| Lien | Version | Sync/s | p99 entre arrivées (ms) | Écart moy. / p95 (m) | Sauts >5 m | Montant / descendant (ko/s) | Tir médian (ms) | Pouvoir médian (ms) |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Loopback | avant | 28.6 | 42.6 | 0.36 / 0.69 | 11 | 3.45 / 23.34 | 7 | 7.5 |
| Loopback | après | 28.9 | 42.2 | 0.18 / 0.39 | 8 | 3.45 / 23.57 | 8 | 7 |
| 120 ms + 1 % | avant | 28.5 | 138.0 | 0.85 / 1.50 | 8 | 3.44 / 23.32 | 132.5 | 136.5 |
| 120 ms + 1 % | après | 28.9 | 146.1 | 0.64 / 1.27 | 4 | 3.44 / 23.55 | 132 | 131.5 |

Sur le lien dégradé, l’erreur moyenne baisse de 0,85 à 0,64 m, avec 4 053 positions comparées par essai. Le client prolonge chaque pose reçue selon la vitesse répliquée pendant 33 ms au plus, puis conserve la dernière cible lissée. Il suspend la projection au-delà de 3 m de correction. La simulation serveur et le kart du propriétaire continuent à utiliser leur comportement habituel. Juste après un choc ou un virage brusque, une vitesse devenue obsolète peut faire dépasser momentanément la pose réelle au kart distant. La borne d’un intervalle et le prochain état reçu limitent cet écart. Le test après les seules optimisations CPU, avant la projection, donnait 0,83 m d’erreur moyenne sur ce même lien. Les grands sauts incluent les replacements volontaires des bots bloqués et les réapparitions, de sorte que leur variation entre manches ne peut pas être entièrement attribuée au correctif.

Chaque manche fournit environ 14 activations observées du bouclier et seulement deux du pouvoir de GooGoo. Les médianes de pouvoir décrivent ces deux observations. Le délai simulé éloigne fortement les arrivées du rythme nominal au p99. La projection ne supprime pas l’attente d’un pouvoir confirmé par le serveur. Le prochain essai réseau pertinent serait un tampon de présentation de 80 à 100 ms avec un proxy visuel distinct de la collision. Son coût inclut ce retard permanent et la gestion du retour à la normale après une réapparition. La prédiction d’un effet de tir demanderait d’associer chaque demande à la confirmation ou au refus serveur, puis de réconcilier l’effet provisoire. Ces deux changements nécessitent des tests perceptifs et des scénarios de refus.

Un relevé complémentaire de 12 s des tailles de trames WebSocket binaires donne, en loopback, 271 messages montants de 113 octets et 76 de 109 octets. En descente, les tailles fréquentes comprennent 781 et 785 octets (115 et 73 messages), ainsi que des messages courts de 38 octets. Cela concorde avec le regroupement des états des sept bots. Ces tailles mesurent le contenu des trames individuelles. Le débit du tableau inclut aussi le cadrage WebSocket. Après les mesures, les ports de test 9190 à 9199 étaient libres et les copies temporaires du Pi ont été retirées.

## Cadence native

Godot 4.7.2, GL Compatibility, AMD Radeon Renoir, fenêtre X11 de 900 × 540, VSync désactivée pour ce banc uniquement. Un essai initial avec synchronisation du compositeur est écarté : la fenêtre masquée rendait environ une image par seconde. Les chiffres ci-dessous viennent du second protocole commun aux deux versions.

| Client | Arène | Version | Images | Moy / p50 (ms) | p95 / p99 (ms) | Max (ms) | >33 / >50 ms | Dessins moy. / max | Primitives moy. / max |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| natif | essai | avant | 3601 | 16.66 / 16.66 | 18.33 / 20.03 | 47.8 | 4 / 0 | 207 / 441 | 89952 / 337066 |
| natif | essai | après | 3602 | 16.66 / 16.68 | 18.03 / 20.18 | 45.1 | 5 / 0 | 202 / 449 | 83616 / 349658 |
| natif | docks | avant | 3601 | 16.67 / 16.66 | 18.41 / 20.04 | 47.9 | 3 / 0 | 222 / 492 | 174756 / 277260 |
| natif | docks | après | 3599 | 16.67 / 16.67 | 18.28 / 20.26 | 54.3 | 5 / 1 | 223 / 492 | 170987 / 277260 |
| natif | mine | avant | 3583 | 16.75 / 16.66 | 18.30 / 20.62 | 138.2 | 8 / 5 | 141 / 489 | 124304 / 328622 |
| natif | mine | après | 3601 | 16.66 / 16.65 | 18.17 / 20.15 | 43.3 | 2 / 0 | 149 / 490 | 132581 / 328790 |

Sur le Pi headless, un microbanc de cinq séries de 20 000 appels du traitement des particules d’un kart (dérapage, palier et turbo alternés) ramène la médiane de 4,60 à 1,65 µs par appel. Il mesure le script et les appels au serveur de rendu factice. La réduction du coût de ce script est trop faible pour expliquer seule les fluctuations de plusieurs millisecondes d’une frame complète. Le client natif de référence signale des mises à jour MultiMesh hors tick physique et des ressources encore référencées à sa fermeture. Les erreurs à la fermeture restent signalées par le banc.

Les parcours natifs publiés ont tourné à la priorité effective nice 19 (priorité abaissée dans le lanceur et dans le processus enfant). Le lanceur final hérite de la priorité de sa commande. Utiliser `nice -n 19` pour reproduire exactement cette partie sur une machine disponible. Chromium et ses enfants ont tourné à nice 10.

## Chromium, WebAssembly mono-thread

Chromium headless utilise WebGL 2, ANGLE et OpenGL ES 3.2 sur AMD Renoir. Chaque arène utilise une nouvelle page et un nouveau contexte WebGL. Un même navigateur parcourt les trois arènes dans l’ordre essai, docks, mine. Son cache de pilotes peut donc bénéficier aux arènes suivantes. Le tableau utilise l’intervalle réellement observé par le moteur.

| Client | Arène | Version | Images | Moy / p50 (ms) | p95 / p99 (ms) | Max (ms) | >33 / >50 ms | Dessins moy. / max | Primitives moy. / max |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|
| web | essai | avant | 3324 | 18.05 / 16.70 | 18.50 / 20.80 | 3736.4 | 7 / 6 | 177 / 520 | 66346 / 272678 |
| web | essai | après | 3323 | 18.06 / 16.70 | 18.60 / 21.10 | 3741.6 | 7 / 5 | 183 / 521 | 73437 / 272678 |
| web | docks | avant | 3486 | 17.21 / 16.70 | 17.90 / 20.10 | 1561.2 | 8 / 5 | 199 / 719 | 150673 / 478476 |
| web | docks | après | 3479 | 17.25 / 16.70 | 17.90 / 20.20 | 1726.9 | 5 / 4 | 217 / 719 | 166683 / 478476 |
| web | mine | avant | 3452 | 17.38 / 16.70 | 18.30 / 20.80 | 1826.4 | 10 / 9 | 205 / 747 | 180892 / 611070 |
| web | mine | après | 3466 | 17.31 / 16.70 | 19.00 / 21.90 | 1539.8 | 10 / 9 | 159 / 747 | 140773 / 611070 |

Le relevé indépendant des rappels navigateur (`requestAnimationFrame`, ou rAF) retient uniquement les intervalles dont les deux bornes appartiennent aux dernières 60 s. Une très longue première image peut franchir cette borne et disparaître du maximum rAF. Le premier intervalle Godot reste dans le tableau ci-dessus. Les lectures synchrones de statut de shaders ou de programmes et les appels à `linkProgram` de plus de 5 ms sont chronométrés dans la même fenêtre. Le temps actif des rappels inclut Godot, JavaScript et les attentes synchrones du pilote graphique.

| Arène | Version | p99 / max rAF (ms) | rAF >50 ms | Temps actif p95 (ms) | Appels GL >5 ms / temps cumulé (ms) |
|---|---|---:|---:|---:|---:|
| essai | avant | 16.8 / 300.1 | 4 | 13.4 | 138 / 3682 |
| docks | avant | 16.8 / 66.6 | 2 | 14.8 | 85 / 1165 |
| mine | avant | 16.8 / 133.3 | 5 | 13.9 | 86 / 1679 |
| essai | après | 16.8 / 316.7 | 4 | 13.2 | 145 / 3520 |
| docks | après | 16.8 / 83.4 | 2 | 14.7 | 84 / 1243 |
| mine | après | 16.8 / 150.1 | 5 | 14.3 | 82 / 1434 |

**Essai écarté.** Désactiver le préchauffage des pouvoirs en solo Web donne respectivement 8, 5 et 8 intervalles Godot supérieurs à 50 ms pour essai, docks et mine, contre 5, 4 et 9 avec le préchauffage. Sur les docks, le maximum passe de 1,73 à 1,77 s. Cette variante laisse les compilations se produire au premier usage et augmente le nombre de pauses dans deux arènes. Le préchauffage actuel est conservé. Une prochaine piste serait de partager la préparation du menu avec le solo avant la prise de contrôle, en mesurant aussi le temps total jusqu’à la première commande acceptée.

Lors des parcours mesurés, l’arrêt explicite du moteur Web pouvait provoquer une erreur audio JavaScript après l’émission du résultat. Dans le banc final, la sonde cesse de mesurer et Playwright ferme la page après son dernier relevé. Un export neuf a terminé un passage de vérification sur les trois arènes avec trois résultats et sans cette erreur.

## Budget visuel et pistes restantes

Docks utilise déjà des MultiMesh pour les barils, barrières et plots, et une seule passe directionnelle à 85 m. La Mine a une passe directionnelle à 110 m et quatre lumières omni sans ombre. Les étiquettes de kart ne projettent pas d’ombre et leur opacité suit la distance à 10 Hz. Le classement du HUD est recalculé au plus toutes les 83 ms. Ses panneaux se redessinent quand les champs qu’ils affichent changent. La réduction des appels de dessin par regroupement des pièces de kart demanderait de conserver les matériaux et les pivots animés des roues et des pilotes. C’est un chantier de modèles à vérifier avec une comparaison d’images et un banc GPU.

Un réglage facultatif de résolution 3D peut aider un GPU limité par le remplissage. Un prototype et une comparaison de lisibilité à distance seraient nécessaires pour en chiffrer le gain. Occlusion, LOD supplémentaires et réduction des ombres demanderaient eux aussi des essais ciblés. Ces réglages n’ont pas été appliqués. La mesure de mémoire détaillée sur la version Web précédente ne relevait aucune croissance du tas Wasm pendant la conduite. Ce résultat historique ne permet pas d’attribuer les pointes actuelles à la mémoire. [Diagnostic Web précédent](../diagnostic-web/mesures.md)

## Validation

Les sept scripts GDScript (`essai_arenes`, `essai_degats`, `essai_docks`, `essai_kart`, `essai_manette`, `essai_mine`, `essai_piste`) et les sept suites Python (`reseau`, `combat`, `cubes`, `partie`, `bonus`, `course`, `bots`) ont tous terminé avec le code 0, un essai à la fois sur la machine locale. L’audit des trois arènes indique zéro erreur. Le test à deux clients mesure 19,64 m de déplacement du kart distant avec 0,76 m d’écart moyen. Sur les deux minutes de la suite bots, le serveur a enregistré 57 cubes ramassés, 15 roquettes et 33 activations de pouvoir avant le remplacement puis le retour du bot. Les bancs du Pi et de Chromium ont utilisé des instances de test privées. Aucun déploiement n’a été effectué dans cette étude.
