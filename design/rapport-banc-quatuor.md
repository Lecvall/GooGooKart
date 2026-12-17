# Banc final quatuor — première vérification du 17 décembre 2026

Le banc est prêt, les références définitives restent à mesurer après stabilisation
de Diamant. Aucun temps n'a été publié et `bots/temps_medailles.gd` est inchangé.
La matrice accélérée de 30 configurations donne **119 arrivées sur 120**, **23 cas
sans anomalie globale**, quatre inversions Diamant/Or, un blocage Diamant et deux
replacements Diamant après arrivée. Or < Argent < Bronze dans les 30 configurations.
L'humain reste immobile horizontalement dans les 30 cas (0 m mesuré).

## Livrables et protocole

- `tests/essai_quatuor_medailles.gd` : vrai Speedrun solo, humain sans commandes,
  quatre fantômes créés par le jeu, même case 1 ; aucun pilote injecté.
- `outils/essai_quatuor_medailles.py` : copies du projet, profils XDG isolés par
  processus, empreintes SHA256, journaux et mesures JSON ; exécution séquentielle
  avec verrou commun à ce banc (`/tmp/googookart-quatuor-mesure.lock`).
- `outils/test_essai_quatuor_medailles.py` : neuf tests des échecs et de l'extraction.

Le banc trio et son outil historique restent intacts : leur contrat impose trois
fantômes et 1000 cc, et leur option historique d'écriture de table est conservée.
Le banc quatuor dédié évite de changer ce contrat et les fichiers des collègues.
Il ne propose aucune écriture de table.

Le premier départ utilise la création native de `partie.tscn` en accéléré, comme le
banc trio, pour éviter le préchauffage graphique du menu. Le mode réel passe par
`bots/demarrage.tscn` puis le menu solo natif. La relance appelle le vrai
`course.demander_recommencer()` avec les mêmes karts, sans recréation de pilotes.
Elle intervient ici à `course.pas == 31`, après environ une demi-seconde de conduite ;
les métadonnées conservent cet état de préparation. Ce point diffère d'une relance
exactement à 30 pas et peut changer le résultat des traces.

Contrôles : quatre arrivées, portes dans l'ordre et en totalité, passages de tours,
abandons, commandes normales, grille commune, humain immobile, replacements et
ordre strict Diamant < Or < Argent < Bronze. Les trois écarts voisins en ms et en %
sont enregistrés, sans seuil de 8 % et sans correction des inversions.
Le verdict `valide_course` exclut uniquement les replacements postérieurs à l'arrivée ;
le verdict global `valide` continue de les signaler comme anomalies. Le catalogue
exige ce dernier verdict et un code de sortie nul.

Tous les lancements Godot, version et imports inclus, portent `--audio-driver Dummy`
avant `--`. Aucun navigateur ni serveur de score n'a été lancé. Compte invité,
identités vides, secrets de sauvegarde désactivés et annuaire limité au loopback
`127.0.0.1:9`. Aucun changement du jeu, des pilotes, du Pi, des tables, des imports
partagés ou des réglages audio de la machine ; aucun commit ni push.

## État exact des pilotes

Godot **4.7.2.stable.official.ed1daf0bf**, physique à 60 Hz. Instantané de matrice :
**2026-12-16 23:33:47 UTC** (17 décembre, Europe/Paris).
Les Or/Argent/Bronze correspondent aux versions communes stabilisées confirmées
par le coordinateur. Diamant était encore en évolution et ces résultats concernent
cet instantané, pas ses éventuelles corrections ultérieures.

| Script | SHA256 |
|---|---|
| `bots/or.gd` | `ce76a893f0d40c2597a9be9dc76dd7019975e69dec58375def9ad5b30fcb5203` |
| `bots/medaille.gd` | `4365ab91c14a263f683ad9ccf23f7381ffdad4b37060432201f73cbcc6906bc2` |
| `bots/diamant.gd` | `fddb05139a0b6cb3e8c3e5a37a82f4b369b24836102e1b1e117fa68738437ea3` |

Or utilise `or.gd` en 1000 cc et `medaille.gd` en 300/500 ; Argent et Bronze utilisent
`medaille.gd` sans trace. Diamant utilise son propre script, ses guides et ses traces.
Les scripts et chemins des ressources réellement chargées figurent dans chaque
bilan. Les empreintes des scripts, scènes et ressources bots sont archivées dans
[manifestes.json](validation-quatuor/manifestes.json), avec les commandes exactes
et les chemins des manifestes complets. Les quatre séries ont les mêmes pilotes
et ressources chargées ; les différences concernent l'instrumentation du banc et
un rapport de mesures des collègues (`bots/tas/pont_depart/mesures.json`).

## Première matrice accélérée

Les valeurs ci-dessous sont des **secondes simulées** (`pas / 60` arrondi en ms).
Les champs `chronos.*.ms` du serveur accéléré dépendent de la charge ; ils ne sont
pas des références de course. Résultats intégraux : [matrice.json](validation-quatuor/matrice.json).

| Circuit | cc | Départ | Diamant | Or | Argent | Bronze | Constat |
|---|---:|---|---:|---:|---:|---:|---|
| googoo | 300 | initial | 40.467 | 39.900 | 44.133 | 59.083 | ordre inversé ou égal: diamant >= or |
| googoo | 300 | relance | 39.550 | 39.833 | 44.067 | 59.017 | OK |
| googoo | 500 | initial | 30.383 | 32.550 | 36.667 | 47.017 | OK |
| googoo | 500 | relance | 30.383 | 32.483 | 36.600 | 46.967 | OK |
| googoo | 1000 | initial | 20.367 | 23.583 | 25.983 | 32.850 | Diamant : replacement après arrivée (+30 pas) |
| googoo | 1000 | relance | 20.367 | 23.717 | 25.933 | 32.800 | Diamant : replacement après arrivée (+30 pas) |
| hmigo | 300 | initial | 62.683 | 71.750 | 80.883 | 108.267 | OK |
| hmigo | 300 | relance | 62.683 | 71.683 | 80.817 | 108.200 | OK |
| hmigo | 500 | initial | 58.767 | 58.750 | 65.100 | 86.417 | ordre inversé ou égal: diamant >= or |
| hmigo | 500 | relance | 61.333 | 58.683 | 65.033 | 86.350 | ordre inversé ou égal: diamant >= or |
| hmigo | 1000 | initial | 38.983 | 39.333 | 46.833 | 61.550 | OK |
| hmigo | 1000 | relance | 38.983 | 39.333 | 46.783 | 61.500 | OK |
| blocus_2 | 300 | initial | 63.217 | 70.933 | 78.583 | 108.317 | OK |
| blocus_2 | 300 | relance | 63.717 | 70.867 | 78.517 | 108.250 | OK |
| blocus_2 | 500 | initial | 52.917 | 57.983 | 63.083 | 86.900 | OK |
| blocus_2 | 500 | relance | absent | 57.917 | 63.017 | 86.833 | arrivée absente: diamant ; portes invalides: diamant |
| blocus_2 | 1000 | initial | 38.133 | 38.350 | 44.533 | 62.383 | OK |
| blocus_2 | 1000 | relance | 38.133 | 38.350 | 44.483 | 62.350 | OK |
| alpinus | 300 | initial | 73.083 | 87.367 | 97.983 | 111.817 | OK |
| alpinus | 300 | relance | 74.183 | 86.867 | 98.233 | 110.267 | OK |
| alpinus | 500 | initial | 55.650 | 70.617 | 79.517 | 89.767 | OK |
| alpinus | 500 | relance | 58.750 | 70.267 | 79.383 | 89.167 | OK |
| alpinus | 1000 | initial | 41.050 | 41.417 | 55.700 | 65.250 | OK |
| alpinus | 1000 | relance | 49.300 | 42.950 | 57.817 | 65.483 | ordre inversé ou égal: diamant >= or |
| voie_lardon | 300 | initial | 57.850 | 72.383 | 82.717 | 105.500 | OK |
| voie_lardon | 300 | relance | 58.350 | 72.300 | 82.633 | 105.433 | OK |
| voie_lardon | 500 | initial | 45.850 | 57.717 | 65.833 | 84.450 | OK |
| voie_lardon | 500 | relance | 46.400 | 57.633 | 65.783 | 84.367 | OK |
| voie_lardon | 1000 | initial | 32.933 | 32.950 | 42.017 | 60.267 | OK |
| voie_lardon | 1000 | relance | 33.883 | 36.033 | 41.983 | 60.233 | OK |

Inversions Diamant/Or : GooGoo 300 initial **+567 ms**, Hmigo 500 initial
**+17 ms**, Hmigo 500 relancé **+2650 ms**, Alpinus 1000 relancé **+6350 ms**.
Blocus 2 500 relancé : Diamant reste à **12/135 portes**, aucun abandon ni replacement,
aucune arrivée après **18000 pas**, soit 300 s simulées ; les trois autres terminent.
La cause n'a pas été modifiée dans les fichiers du pilote.

Les marges positives les plus faibles Diamant/Or sont Voie Lardon 1000 initial
**17 ms** (un pas physique), Blocus 2 1000 **217 ms**, Hmigo 1000 **350 ms**,
Alpinus 1000 initial **367 ms**. Ces avances ne justifient aucune promesse de marge
au-delà de l'ordre mesuré et restent à confirmer en temps réel.

## Barrières et datation des replacements

Six contrôles supplémentaires GooGoo (trois cylindrées, initial/relance) utilisent
le contrôle géométrique `tests/controle_pont.gd` des collègues, sans le modifier :
balayage du segment dans les trois plans de barrières fermées, largeur du kart,
sans limite de hauteur. Or, Argent et Bronze : **zéro franchissement** dans les six
cas. Un franchissement leur reste éliminatoire.

**Exception Diamant confirmée par le coordinateur :** un saut physique de barrière
par commandes normales peut être permis. Il est donc mesuré séparément et ne fait
pas échouer la course pour ce seul motif. Les premiers journaux du contrôle avaient
un verdict plus strict ; ils sont conservés dans [barrieres.json](validation-quatuor/barrieres.json).
Le verdict corrigé et vérifié est dans [exception-diamant.json](validation-quatuor/exception-diamant.json).

GooGoo 1000, initial et relancé : un saut Diamant au **pas indexé 421**, tour 1 porte 7,
segment `(-35.42741, 3.612212, 49.01044)` → `(-36.09341, 3.822378, 47.90145)`.
Kart hors sol, gaz 1, frein 0, direction -0.8904, segment normal, aucun replacement
sur ce segment : `saut_physique=true`, `exception_diamant=true`.
Avec ce critère, **les deux courses sont valides jusqu'à l'arrivée** (`valide_course=true`).

Le replacement Diamant survient ensuite : arrivée au **pas indexé 1222**
(`course.pas=1223`), replacement au **pas indexé 1252** (`course.pas=1253`), donc
**30 pas / 0,5 s après arrivée**. `e.temps > 0` au signal, sur les deux départs.
Aucun replacement avant arrivée. Le verdict global reste faux pour ce seul incident
postérieur à l'arrivée, distingué dans les compteurs et événements dédiés.
La datation indépendante est dans [datation.json](validation-quatuor/datation.json).

Ces défauts, leurs commandes, leurs journaux et les empreintes des ressources ont
été transmis directement au pilote Diamant (`dispatch:ctx_442573be3ff1`). Aucune
correction n'a été faite dans ses fichiers. Le pilote examine notamment l'arrêt
physique après arrivée ; aucune conclusion n'est tirée ici sur sa version suivante.

## Commandes de reprise

Depuis la racine du dépôt, régression complète accélérée, toujours un seul Godot :

```sh
python3 outils/essai_quatuor_medailles.py \
  --sortie /tmp/ggk-quatuor-regression --conserver-copie
```

Contrôle GooGoo 1000 et relance avec le critère Diamant courant :

```sh
python3 outils/essai_quatuor_medailles.py --pistes googoo --cc 1000 \
  --sortie /tmp/ggk-quatuor-googoo-1000 --conserver-copie
```

**À lancer ultérieurement après stabilisation des quatre pilotes**, catalogue réel
1000 cc, sans `--fixed-fps`, sans accélération du moteur, décompte complet et
comparaison de l'horloge monotone serveur aux pas physiques à 100 ms près :

```sh
python3 outils/essai_quatuor_medailles.py --reel --cc 1000 \
  --sortie /tmp/ggk-quatuor-final-reel --conserver-copie
python3 outils/essai_quatuor_medailles.py \
  --extraire-depuis /tmp/ggk-quatuor-final-reel/mesures.json \
  --sortie /tmp/ggk-quatuor-final-extrait
```

La seconde commande ne lance pas Godot et produit uniquement
`references_1000cc_initial.json` : **20 candidats**, cinq circuits × quatre fantômes,
premier départ réel 1000 cc seulement. Elle refuse courses invalides, simulations,
arrivées manquantes, doublons et ordre incorrect. Aucun fichier du jeu n'est écrit.
Les relances restent présentes dans la mesure pour les régressions et n'entrent pas
dans ces 20 références. L'extraction du présent jeu accéléré a bien été refusée
(code 2, aucune référence créée).

Tests des garde-fous :

```sh
python3 -m unittest discover -s outils -p 'test_essai_quatuor_medailles.py' -v
```

**9 tests passent** : données accélérées/non 1000 cc, doublons, absence/échec,
chronos non entiers ou invalides, ordre inversé, conservation des écarts négatifs,
erreurs Godot, audio Dummy, profils isolés et secrets désactivés.

## Limites et preuves locales

Le mode réel et les 20 références définitives **n'ont pas été mesurés** pendant
cette tâche. Il faudra vérifier sa sortie complète après stabilisation de Diamant.
La passe est limitée au Speedrun solo natif, case commune 1 et une relance après
31 pas ; elle ne prétend pas couvrir toutes les coupures réseau ou places de salon.
L'observation continue jusqu'au dernier fantôme (ou la borne de 18000 pas), ce qui
permet de détecter les incidents après l'arrivée d'un pilote plus rapide.

L'import sans cache a d'abord ouvert des thèmes avant leurs polices : erreurs de
bootstrap conservées dans `imports-bootstrap.log`. Un second import isolé, sans
ces erreurs, a été exigé avant toute mesure. Aucun import partagé n'a été modifié.

Les copies et journaux complets sont conservés localement :

- `/tmp/ggk-quatuor-passe-v2/` : matrice 30 cas, manifeste complet et copie isolée.
- `/tmp/ggk-quatuor-controle-barrieres/` : six cas géométriques, même état des pilotes.
- `/tmp/ggk-quatuor-datation/` : deux datations complémentaires.
- `/tmp/ggk-quatuor-exception-diamant/` : deux vérifications du critère final corrigé.

Les données JSON liées ci-dessus sont archivées avec ce rapport pour ne pas dépendre
de la durée de vie de `/tmp`. Les mesures sont celles d'instantanés isolés : les
changements ultérieurs des pilotes dans le workspace ne changent pas ces résultats.
