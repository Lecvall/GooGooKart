# Le Grand Tirage

Le circuit utilise l’identifiant `aleatoire` et la scène `res://modes/course/aleatoire/aleatoire.tscn`. Le sélecteur conserve des champs distincts pour le circuit et le pilote Aléatoire, même lorsque les deux valent `aleatoire`. Dans **Solo avec bots**, le bouton **Circuits** ouvre les six pistes. **Multijoueur → Créer → Course** donne accès à la piste et au réglage Speedrun. **Classements** propose le même circuit aux trois cylindrées.

Le classement public part vide. À 1 000 cc, les quatre fantômes peuvent être revus et leurs repères restent « En attente » tant qu’aucune référence chronométrée n’existe. Le classement humain réserve une ligne aux seuls records reçus de l’API et conserve leurs rangs et leurs liens de revue. Les cinq défis du kart Or restent La Voie Lardon, Le Blocus 2, Circuit GooGoo, Maison de Hmigo et Club Alpinus. La liste blanche des salons et la liste des défis sont distinctes.

La vignette 720 × 405 est un recadrage de la caméra en jeu au départ. Le mur nord, la lagune et la régie sont également visibles dans les prises de vue du décor final. [Vignette](../../../goo-goo-kart/ui/vitrine/arenes/aleatoire.webp) · [Vue source](captures-decor/portique.png) · [Mur nord](captures-decor/mur-nord.png) · [Lagune](captures-decor/lagune.png) · [Régie](captures-decor/regie.png)

## Vérifications de jeu

- En Course à 1 000 cc, les quatre fantômes et le bot ordinaire terminent les 135 portes des trois tours. En Speedrun à 300, 500 et 1 000 cc, le quatuor termine les 135 portes après une relance au quatrième checkpoint. Les quatre séries utilisent le repli physique autonome sur l’instantané sans guides. Le test vérifie la grille, l’effacement des portes et passages à la relance et l’absence de récompense Or.
- Le test de la grille charge et place un kart sur les six pistes du solo. Il vérifie la navigation tactile et manette, la distinction entre la piste et le pilote, les vignettes et la création d’un salon Le Grand Tirage à 500 cc avec le quatuor hors quota.
- Les 35 tests HTTP et SQLite passent. Ils couvrent les salons Course et Speedrun, le quatuor hors quota, le classement humain et la lecture d’une trace via l’API locale. Le profil de test préexistant garde son déblocage après migration et les cinq défis continuent d’être exigés.
- Le banc réseau local valide les deux modes avec de vrais pairs WebSocket, une API HTTP et une base jetable. Il couvre un salon Course à deux places et un Speedrun privé à une place, avec arrivée tardive, relance, immunités et synchronisation des quatre fantômes.
- Un kart inscrit comme humain a effectué un tour physique à 1 000 cc. Le classement local a renvoyé sa trace en tête du classement d’essai, et la revue a retrouvé le passage au même pas physique, 1 164. Les 19 contrôles de trace, d’affichage et de suivi passent. Le banc de revue signale des ressources encore référencées à la fermeture de Godot. Le témoin Blocus produit aussi ce type de diagnostic à la fermeture du banc graphique.

## Mesures natives

Godot 4.7.2 Compatibility, Linux en session Wayland avec fenêtre XWayland, Ryzen 7 5800X3D, Radeon RX 6750 XT, Mesa 24.2.0-devel. Fenêtre 1280 × 720, espace logique Godot 1152 × 648, profil d’alimentation `balanced`. Les valeurs ci-dessous viennent du contrôle sur l’écran 60 Hz, avec VSync désactivée et plafond à 165 i/s. La pression CPU était nulle sur les fenêtres courtes relevées.

| Circuit | Images à chaud | Médiane / p95 | Plus grand intervalle | Appels médian / max |
| --- | ---: | ---: | ---: | ---: |
| Le Grand Tirage | 6 343 | 6,06 / 6,59 ms | 82,22 ms | 46 / 82 |
| Le Grand Tirage, nœud de décor retiré | 3 177 | 6,06 / 6,56 ms | 9,48 ms | 40 / 70 |
| Le Blocus 2 | 2 797 | 6,06 / 6,57 ms | 6,86 ms | 184 / 265 |

Le seul intervalle chaud au-dessus de 33 ms avec le décor suit l’enregistrement de la capture du portique, qui a pris 79,37 ms. Les quatre captures du premier tour prennent entre 81,57 et 98,50 ms. Le premier passage du Blocus produit un pic de 61,83 ms avec un cache Mesa neuf. Sur le Grand Tirage décoré, les maxima d’appels de dessin sont 61 au mur nord, 81 à la lagune et 82 à la régie. La lagune a la médiane la plus élevée, à 63 appels. Le Grand Tirage mobilise 696 ressources et 49,44 Mo de textures, contre 683 ressources et 46,64 Mo sur le Blocus.

Avec la configuration de présentation initiale sur l’écran 165 Hz, trois images du tour chaud ont pris entre 1 000,83 et 1 003,95 ms dans la régie. Les pauses se reproduisent aussi dès 14,7 m au premier tour, avec une cadence d’environ une image par seconde. L’horloge externe montre alors des périodes d’au moins 800 ms sans temps CPU accumulé sur le thread principal. Ces pauses disparaissent dans le contrôle sur l’écran 60 Hz sans VSync, y compris avec le décor. La fenêtre du contrôle était visible et non minimisée selon X11. Le focus du bureau Wayland et l’occultation exacte au moment des pauses restent indéterminés. Deux paramètres de présentation ont changé ensemble. Les mesures situent donc l’écart du côté de la présentation, sans identifier le rôle respectif de la VSync, de l’écran et du compositeur.

Le plafond du banc donne une base de comparaison sur cette machine. Les latences et le nombre d’images soutenables sur un PC modeste restent à vérifier sur ce matériel. [Mesures natives brutes et extrait de l’horloge externe](preuves-integration/natif.json)

## Poids du pack Web

L’export de production non compressé passe de 43 554 872 à 43 969 564 octets sur l’instantané testé, avant les nouveaux guides des bots. L’écart de 414 692 octets (0,95 %) comprend la piste, ses dépendances graphiques et la vignette du menu. Les scripts de test restent exclus de cet export. [Pesées brutes](preuves-integration/poids-pack.json)

## WebGL

L’export release local du vrai menu Solo lance Le Grand Tirage sur Chromium 148.0.7778.96 avec WebGL 2 accéléré par ANGLE sur la Radeon RX 6750 XT. Le canvas est en 1280 × 720 et `gl.getError()` renvoie 0. Le pilote audio Web normal et un navigateur muet permettent ce démarrage. Sur un même export de banc, injecter le pilote Dummy dans WebAssembly entraînait une demande de tas de 3,03 Go au-delà du plafond de 2 Gio. Avec le pilote Web normal, le départ témoin est atteint et le tas reste à 162,79 Mo. [Départ Web depuis le menu](preuves-integration/web-depart.webp)

Le parcours complet du banc utilise le même Chromium, la même carte et une pression CPU à dix secondes inférieure à 0,1 %. Il relève environ 60 images/s sur les deux pistes. Aucun intervalle n’atteint 33 ms sur les tours mesurés. Les compteurs de ressources s’établissent à 694 et 49,40 Mo de textures sur Le Grand Tirage, contre 681 et 46,69 Mo sur Le Blocus 2. [Mesures Web brutes](preuves-integration/web.json) · [Lagune en WebGL](preuves-integration/web-lagune.webp)

| Circuit | Images à chaud | Médiane / p95 | Plus grand intervalle | Appels médian / max |
| --- | ---: | ---: | ---: | ---: |
| Le Grand Tirage | 1 155 | 16,70 / 16,80 ms | 18,50 ms | 46 / 82 |
| Le Blocus 2 | 1 017 | 16,70 / 17,00 ms | 17,50 ms | 184 / 263 |

## Refaire les essais

Le banc ouvre le chargement normal de la course et parcourt deux fois la courbe à 55 m/s avec le kart et la caméra de jeu. Le premier tour chauffe les shaders du circuit entier. Le second mesure le rendu à 1280 × 720, qualité haute fixe, avec un kart à 1 000 cc et le HUD masqué. Le trajet scripté isole le coût du rendu du tracé. La physique, les fantômes et la relance sont vérifiés dans des essais de jeu séparés. Pour chaque piste, le rapport donne la médiane, le p95, les cinq plus longs intervalles entre deux images, le nombre d’images d’au moins 33 ms et les appels de dessin. Les trois secteurs sont délimités à 0,32 et 0,65 de l’abscisse du tracé. Le poids compare deux exports Web du même instantané avec les mêmes filtres, dont l’un exclut la nouvelle scène, ses ressources et sa vignette.

```sh
python3 outils/mesurer_grand_tirage.py --sortie /tmp/ggk-grand-tirage-mesures
python3 outils/mesurer_grand_tirage.py --cible diagnostic --sortie /tmp/ggk-grand-tirage-diagnostic
python3 -m unittest -q salons.test_lobby salons.test_comptes salons.test_fantomes
```

Le banc crée une copie temporaire, utilise des profils XDG isolés, exporte localement et lance Chromium via Playwright avec `--mute-audio`. Les exécutables Godot natifs utilisent `--audio-driver Dummy`. L’export Web utilise les templates de la version de Godot locale et conserve le pilote audio du navigateur. Les rendus logiciels sont détectés et les mesures correspondantes sont rejetées. Pour interpréter une série, comparer les deux rapports d’un même moteur avec les taux de rafraîchissement, la taille et la charge relevée. L’option `--captures` enregistre les vues pendant le premier tour.

Le diagnostic natif préchauffe normalement la scène, crée un cache de shaders Mesa distinct pour chaque lancement et relève le premier tour. Il parcourt ensuite deux tours mesurés avec le décor et un tour mesuré pour chacune des variantes témoins, Le Grand Tirage sans son nœud de décor et Le Blocus 2. Il désactive la VSync, fixe le plafond à 165 i/s et enregistre à 10 Hz les compteurs d’ordonnancement du processus avec une horloge Unix indépendante. Les temps de sauvegarde des captures PNG sont relevés à part. Les pointes restent dans les séries brutes.

Le contrôle de roulage doit être exécuté sur une copie importée avec des répertoires XDG propres. Utiliser `--fantomes --bots 1` pour la Course et `--speedrun --bots 0` pour le Speedrun. Ce contrôle vérifie les passages et la relance avec l’horloge de simulation accélérée et ne publie aucun record.

```sh
godot --headless --audio-driver Dummy --fixed-fps 60 --path "$PROJET_ISOLE" \
  -s res://tests/essai_aleatoire_karts.gd -- --solo --mode course \
  --piste res://modes/course/aleatoire/aleatoire.tscn --cylindree 1000 \
  --balade 0 --speedrun --bots 0
```

Le test de grille utilise `-s res://tests/essai_grille_depart.gd` sur la même copie importée. Pour le quatuor réseau, lancer `python3 outils/essai_fantomes_reseau.py --pistes aleatoire --cylindree 1000 --projet "$PROJET_ISOLE" --sortie /tmp/ggk-tirage-reseau` depuis la racine du dépôt, avec des répertoires XDG de test.

### Contrôle des guides

Quand les guides candidats seront en place, répéter le contrôle de roulage aux trois cylindrées en ajoutant `--fantomes-physiques --guides-requis`. Le test exige `diamant_tas/aleatoire_<cc>.res` pour Diamant et `tas/aleatoire_1000.res` pour Or à 1 000 cc. Il vérifie la ressource active, les variantes de relance présentes, les secteurs et leurs positions aux portes. En mode normal, il vérifie qu’une trajectoire hybride active correspond au circuit, à la cylindrée, à la médaille et au SHA-256 de la ressource compatible avec la scène et le nombre de tours.

Les contrôles sans guides passent aux trois cylindrées. Le contrôle strict signale l’absence des deux guides à 1 000 cc. Un TAS du Blocus 2 copié sous le nom de celui du Grand Tirage dans une copie jetable est rejeté au cinquième secteur malgré son nom. La validation positive à partir des futurs guides et d’éventuelles trajectoires hybrides reste à effectuer après leur livraison.
