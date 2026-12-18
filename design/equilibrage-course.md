# Rééquilibrage Course

## Réglages

| Réglage | Avant | Après |
|---|---:|---:|
| Charges bleu / orange / violet, en s avant division par √facteur | 0,75 / 1,60 / 2,60 | 0,75 / 1,60 / 2,60 |
| Turbos de dérapage bleu / orange / violet, même unité | 0,70 / 1,20 / 1,90 | 0,55 / 0,95 / 1,35 |
| Multiplicateur du turbo seul | 1,32 | 1,26 |
| Bonus à 100 points, en 300 / 500 / 1000 cc | +50 / +50 / +50 % | +30 / +22 / +12 % |
| Plafond sur le plat à 100 points avec turbo, en 300 / 500 / 1000 cc | 55,4 / 69,3 / 97,0 m/s | 43,7 / 51,8 / 67,6 m/s |
| Klaxon après figure ou vol | +5 points dans les 2 s | Son et « POUET ! » |

Les valeurs Course sont regroupées dans `modes/course/cylindree.gd`. L'aura progresse linéairement. Le plafond moteur est la vitesse de base multipliée par la somme de 1, du bonus d'aura et, pendant le turbo, de 0,26. L'impulsion utilise le même plafond. Les pentes continuent à agir sur la vitesse. Avec le volant serré au maximum, le violet rendait 139 % du temps minimal de charge. Il en rend 99 % avant de compter le saut d'entrée ou les périodes de contre-braquage. Il reste environ 42 % plus long que l'orange et rapporte toujours +3 points. La figure rapporte +20 et un adversaire peut voler jusqu'à 10 points.

Les plaques et les figures gardent leur durée de 1 / √facteur seconde. Un turbo d'objet garde 1,45 / √facteur seconde par charge. Tous utilisent le nouveau plafond de Course. L'impulsion, l'accélération supplémentaire et le renouvellement par le maximum des durées restent identiques. La détection du tremplin accepte le rebond de montée à pleine vitesse sur sa pente. Le braquage, le saut d'entrée et la glisse n'ont pas été retouchés.

## Mesures avant et après

Godot 4.7.2, Jolt, 60 pas physiques/s. Un kart physique part arrêté en première case. Le banc mesure son premier tour homologué, avec plaques, rampes, pentes et obstacles. Les objets et adversaires sont désactivés. La graine 441 et les cibles géométriques sont communes, y compris au Grand Tirage. L'aura est remise à 0, 50 ou 100 à chaque pas de commande. Les figures en vol sont possibles dans les deux conditions. Pour chaque combinaison, le banc retient le meilleur tour de trois stratégies de dérapage du même pilote. Elles diffèrent par le moment du saut, du relâchement et du freinage. Chaque version totalise 216 tours.

Chaque cellule donne `temps en s · part en turbo (%) · sorties/chocs/replacements`, d'abord sans dérapage puis avec. Une sortie correspond à une entrée sur sol marqué hors piste. Une chute directe sans ce contact est visible dans les replacements. Le turbo inclut les plaques et les figures. Les temps viennent des pas physiques. Les essais ne couvrent qu'un départ arrêté, une configuration du Grand Tirage et, sur GooGoo, son premier tour. Ils comparent les meilleures stratégies essayées, dont les lignes physiques varient avec la vitesse et la glisse. Ils ne mesurent ni un optimum humain ni l'aura accumulée au fil d'une course.

### Avant

| Circuit | cc | Aura 0 | Aura 50 | Aura 100 |
|---|---:|---|---|---|
| Maison de Hmigo | 300 | 32,90 · 11,1 · 0/0/0 → 30,47 · 36,7 · 0/0/0 | 26,38 · 12,5 · 0/0/0 → 25,22 · 36,5 · 0/1/0 | 22,72 · 12,8 · 0/0/0 → 21,85 · 24,0 · 0/0/0 |
| Maison de Hmigo | 500 | 26,27 · 11,7 · 0/0/0 → 24,12 · 36,6 · 0/0/0 | 21,17 · 12,8 · 0/0/0 → 19,95 · 29,2 · 0/0/0 | 18,60 · 13,2 · 0/0/0 → 19,32 · 16,8 · 0/0/0 |
| Maison de Hmigo | 1000 | 18,73 · 12,8 · 0/0/0 → 17,30 · 35,0 · 0/0/0 | 15,62 · 13,7 · 0/0/0 → 15,58 · 17,6 · 0/0/0 | 14,88 · 13,1 · 0/0/0 → 15,42 · 24,0 · 0/0/0 |
| Le Blocus 2 | 300 | 32,57 · 8,8 · 0/0/0 → 30,85 · 24,6 · 0/0/0 | 26,70 · 10,7 · 0/0/0 → 25,52 · 27,2 · 0/0/0 | 23,17 · 12,4 · 0/0/0 → 22,68 · 27,5 · 0/0/0 |
| Le Blocus 2 | 500 | 26,15 · 9,7 · 0/0/0 → 24,67 · 27,6 · 0/0/0 | 21,62 · 11,7 · 0/0/0 → 21,03 · 23,6 · 0/0/0 | 18,97 · 13,4 · 0/0/0 → 18,68 · 19,7 · 0/0/0 |
| Le Blocus 2 | 1000 | 18,78 · 11,7 · 0/0/0 → 17,75 · 31,8 · 0/0/0 | 15,93 · 13,8 · 0/0/0 → 15,67 · 20,5 · 0/0/0 | 14,57 · 14,2 · 0/0/0 → 14,55 · 19,7 · 0/0/0 |
| Club Alpinus | 300 | 100,02 · 6,2 · 0/0/0 → 91,72 · 30,2 · 0/0/0 | 81,12 · 6,8 · 0/0/0 → 80,80 · 23,2 · 0/0/0 | 69,78 · 7,3 · 0/0/0 → 65,78 · 19,3 · 0/0/0 |
| Club Alpinus | 500 | 80,38 · 6,3 · 0/1/0 → 76,05 · 29,8 · 0/1/0 | 66,85 · 6,8 · 0/1/0 → 61,45 · 22,5 · 0/0/0 | 57,25 · 7,6 · 0/2/0 → 56,52 · 15,1 · 0/0/0 |
| Club Alpinus | 1000 | 58,45 · 7,5 · 0/2/0 → 53,05 · 27,2 · 0/2/0 | 47,95 · 6,8 · 0/2/0 → 48,53 · 17,5 · 0/3/0 | 43,03 · 6,0 · 0/1/0 → 41,35 · 14,7 · 0/3/0 |
| La Voie Lardon | 300 | 32,30 · 4,4 · 0/0/0 → 29,77 · 29,6 · 0/0/0 | 26,07 · 5,5 · 0/0/0 → 24,10 · 27,9 · 0/0/0 | 21,88 · 6,5 · 0/0/0 → 20,15 · 31,7 · 0/0/0 |
| La Voie Lardon | 500 | 25,93 · 4,9 · 0/0/0 → 24,00 · 28,4 · 0/0/0 | 20,93 · 6,1 · 0/0/0 → 19,08 · 32,1 · 0/0/0 | 17,58 · 7,2 · 0/0/0 → 16,55 · 26,2 · 0/0/0 |
| La Voie Lardon | 1000 | 18,43 · 6,0 · 0/0/0 → 16,95 · 31,4 · 0/0/0 | 15,07 · 7,3 · 0/0/0 → 14,15 · 26,0 · 0/0/0 | 12,72 · 8,7 · 0/0/0 → 12,00 · 24,3 · 0/0/0 |
| Circuit GooGoo | 300 | 18,08 · 14,1 · 0/0/0 → 16,88 · 33,0 · 0/0/0 | 14,95 · 13,5 · 0/0/0 → 14,35 · 25,6 · 0/0/0 | 13,07 · 12,2 · 0/0/0 → 12,95 · 14,2 · 0/0/0 |
| Circuit GooGoo | 500 | 14,53 · 13,8 · 0/0/0 → 13,63 · 35,6 · 0/0/0 | 12,08 · 13,4 · 0/0/0 → 11,57 · 23,5 · 0/0/0 | 10,75 · 11,5 · 0/0/0 → 10,43 · 22,2 · 0/0/0 |
| Circuit GooGoo | 1000 | 10,53 · 14,1 · 0/0/0 → 9,90 · 33,2 · 0/0/0 | 9,10 · 11,9 · 0/0/0 → 9,28 · 23,3 · 0/3/0 | 8,60 · 8,3 · 0/0/0 → 8,32 · 17,4 · 0/0/0 |
| Le Grand Tirage | 300 | 36,55 · 9,8 · 0/0/0 → 33,48 · 36,0 · 0/0/0 | 29,75 · 9,6 · 0/0/0 → 26,43 · 41,9 · 0/0/0 | 24,52 · 14,6 · 0/0/0 → 22,50 · 41,9 · 0/0/0 |
| Le Grand Tirage | 500 | 29,23 · 10,8 · 0/0/0 → 26,60 · 37,7 · 0/0/0 | 23,48 · 13,5 · 0/0/0 → 21,43 · 42,8 · 0/0/0 | 19,70 · 16,1 · 0/0/0 → 18,73 · 32,7 · 0/0/0 |
| Le Grand Tirage | 1000 | 20,87 · 13,2 · 0/0/0 → 18,93 · 41,7 · 0/0/0 | 17,35 · 12,7 · 0/0/0 → 16,15 · 33,2 · 0/0/0 | 14,93 · 13,4 · 0/0/0 → 14,72 · 19,6 · 0/0/0 |

### Après

| Circuit | cc | Aura 0 | Aura 50 | Aura 100 |
|---|---:|---|---|---|
| Maison de Hmigo | 300 | 33,13 · 11,1 · 0/0/0 → 31,08 · 33,2 · 0/0/0 | 29,00 · 12,1 · 0/0/0 → 27,38 · 33,7 · 0/0/0 | 25,85 · 13,0 · 0/0/0 → 24,93 · 35,0 · 0/0/0 |
| Maison de Hmigo | 500 | 26,50 · 11,8 · 0/0/0 → 24,87 · 33,3 · 0/0/0 | 24,00 · 12,5 · 0/0/0 → 22,50 · 35,9 · 0/0/0 | 21,97 · 13,1 · 0/0/0 → 21,12 · 30,4 · 0/0/0 |
| Maison de Hmigo | 1000 | 18,88 · 13,1 · 0/0/0 → 17,53 · 39,2 · 0/0/0 | 17,88 · 13,1 · 0/0/0 → 16,97 · 33,2 · 0/0/0 | 17,05 · 13,4 · 0/0/0 → 16,38 · 29,6 · 0/0/0 |
| Le Blocus 2 | 300 | 32,80 · 8,7 · 0/0/0 → 31,70 · 21,9 · 0/0/0 | 29,05 · 9,9 · 0/0/0 → 28,28 · 23,2 · 0/0/0 | 26,33 · 10,9 · 0/0/0 → 25,88 · 21,8 · 0/0/0 |
| Le Blocus 2 | 500 | 26,37 · 9,6 · 0/0/0 → 25,48 · 22,6 · 0/0/0 | 24,15 · 10,5 · 0/0/0 → 23,53 · 24,4 · 0/0/0 | 22,40 · 11,3 · 0/0/0 → 22,03 · 23,8 · 0/0/0 |
| Le Blocus 2 | 1000 | 18,97 · 11,6 · 0/0/0 → 18,50 · 26,9 · 0/0/0 | 18,10 · 12,2 · 0/0/0 → 17,92 · 22,9 · 0/0/0 | 17,38 · 12,7 · 0/0/0 → 17,17 · 27,2 · 0/0/0 |
| Club Alpinus | 300 | 103,07 · 5,3 · 0/0/0 → 96,57 · 25,6 · 0/0/0 | 90,08 · 6,4 · 0/0/0 → 86,98 · 22,4 · 0/0/0 | 82,80 · 7,3 · 0/0/0 → 80,20 · 26,1 · 0/0/0 |
| Club Alpinus | 500 | 80,73 · 6,3 · 0/1/0 → 77,92 · 25,5 · 0/1/0 | 75,75 · 6,7 · 0/1/0 → 70,45 · 21,7 · 0/0/0 | 68,25 · 7,4 · 0/1/0 → 65,47 · 20,9 · 0/0/0 |
| Club Alpinus | 1000 | 58,65 · 7,5 · 0/2/0 → 54,90 · 21,2 · 0/2/0 | 56,02 · 7,9 · 0/2/0 → 52,02 · 24,0 · 0/2/0 | 54,58 · 7,1 · 0/1/0 → 52,38 · 21,3 · 0/1/0 |
| La Voie Lardon | 300 | 32,42 · 4,4 · 0/0/0 → 31,02 · 19,9 · 0/0/0 | 28,40 · 5,0 · 0/0/0 → 27,07 · 25,3 · 0/0/0 | 25,33 · 5,7 · 0/0/0 → 24,32 · 25,8 · 0/0/0 |
| La Voie Lardon | 500 | 26,03 · 4,9 · 0/0/0 → 24,67 · 25,3 · 0/0/0 | 23,60 · 5,4 · 0/0/0 → 22,40 · 26,2 · 0/0/0 | 21,60 · 5,9 · 0/0/0 → 20,65 · 25,9 · 0/0/0 |
| La Voie Lardon | 1000 | 18,53 · 5,9 · 0/0/0 → 17,38 · 28,6 · 0/0/0 | 17,67 · 6,2 · 0/0/0 → 16,68 · 28,5 · 0/0/0 | 16,82 · 6,5 · 0/0/0 → 15,98 · 26,6 · 0/0/0 |
| Circuit GooGoo | 300 | 18,27 · 14,4 · 0/0/0 → 17,72 · 33,1 · 0/0/0 | 16,18 · 14,2 · 0/0/0 → 15,65 · 27,1 · 0/0/0 | 14,70 · 13,9 · 0/0/0 → 14,38 · 25,7 · 0/0/0 |
| Circuit GooGoo | 500 | 14,67 · 14,1 · 0/0/0 → 14,08 · 31,1 · 0/0/0 | 13,47 · 14,0 · 0/0/0 → 13,02 · 32,5 · 0/0/0 | 12,52 · 13,7 · 0/0/0 → 11,95 · 37,8 · 0/0/0 |
| Circuit GooGoo | 1000 | 10,62 · 14,6 · 0/0/0 → 10,15 · 32,5 · 0/0/0 | 10,17 · 14,1 · 0/0/0 → 9,68 · 37,0 · 0/0/0 | 9,78 · 14,3 · 0/0/0 → 9,42 · 26,0 · 0/0/0 |
| Le Grand Tirage | 300 | 36,83 · 9,7 · 0/0/0 → 34,95 · 29,6 · 0/0/0 | 32,23 · 11,1 · 0/0/0 → 30,63 · 31,9 · 0/0/0 | 28,75 · 12,5 · 0/0/0 → 27,30 · 34,7 · 0/0/0 |
| Le Grand Tirage | 500 | 29,50 · 10,7 · 0/0/0 → 27,83 · 32,2 · 0/0/0 | 26,73 · 11,8 · 0/0/0 → 25,28 · 34,3 · 0/0/0 | 24,48 · 12,9 · 0/0/0 → 23,15 · 36,4 · 0/0/0 |
| Le Grand Tirage | 1000 | 21,08 · 13,0 · 0/0/0 → 19,78 · 34,9 · 0/0/0 | 19,98 · 13,8 · 0/0/0 → 18,75 · 36,8 · 0/0/0 | 19,00 · 14,5 · 0/0/0 → 17,97 · 35,6 · 0/0/0 |

À Maison de Hmigo, le dérapage gagne 6,2 % en 500 cc à 0 et 50 points, et 7,1 % en 1000 cc à 0 point. Club Alpinus atteint 7,1 % en 1000 cc à 50 points. Le gain varie de 1,0 à 7,1 % sur l'ensemble du banc. En 1000 cc à 100 points, le meilleur tour avec dérapages termine chaque petit circuit sans sortie, choc ou replacement. Le frein est commandé sur 0 à 6,2 % des pas selon le circuit, contre 1,1 à 22,4 % auparavant. Sur Hmigo, cette part passe de 22,4 à 1,8 %, et passer de 0 à 100 points fait encore gagner 1,15 s au tour avec dérapages. Le ressenti et les lignes de course restent à valider en jeu.

Pour reproduire la mesure avant rééquilibrage, ajouter uniquement le script du banc à une copie de `29d64a8`. Après import, lancer sans arguments pour parcourir les six circuits, ou ajouter par exemple `-- hmigo 1000 100`.

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 10 -s tests/mesure_equilibrage_course.gd
```

## Contrôles

- **Bataille.** La ressource partagée `standard.tres` reste identique. Un kart du mode Bataille a roulé 420 pas avec accélération, turbo commandé, dérapage et 100 points injectés. Les 21 relevés de pose, vitesse, turbo, palier et aura donnent la même empreinte avant et après, `5537e32ad9f58a31e3225f1845aca87c159d32678dc9152ae1b3ca55f4e84e68`. Le test de dérapage vérifie aussi le turbo violet standard sans gain d'aura.
- **Course et klaxon.** 415 contrôles de rampes et figures, 42 de dérapage et 20 de vol et de klaxon. Le banc WebSocket vérifie la figure, les points et les demandes de klaxon sur un serveur et deux clients. En fenêtre avec le pilote audio Dummy, le flux `klaxon.ogg` est lancé et « POUET ! » apparaît en Course et en Bataille, à aura constante. Les essais de cylindrée couvrent le plafond additif, le raccordement des karts et les collisions rapides.
- **Relectures.** Les 60 ressources passent les 136 contrôles de chargement et d'intégrité. Les quatre fantômes ont terminé chacun sur les cinq circuits couverts par la lecture hybride en 1000 cc. Leurs chronos de l'ancienne physique donnent des objectifs de médaille faussés. Sur GooGoo, les quatre bots physiques arrivent en 1000 cc et Diamant passe derrière Or, Argent et Bronze. Le contrôle exact des commandes TAS d'Or échoue sur les cinq circuits historiques. Or arrive avec le pilotage de secours, qui prend entre 95 et 98 % des pas. Un record Hmigo 500 cc enregistré avec l'ancienne physique a été servi par `/api/trace` sur SQLite locale puis revu avec la nouvelle version. Les trois passages ont lieu aux mêmes pas (1 568, 2 743, 3 906). Les chronos en ligne mêleraient les deux physiques dans un même classement.

## Après validation de la conduite

1. Réoptimiser les commandes et les secteurs du Bot or dans un dossier de travail avec `tests/evolution_or.gd`. Valider les cinq circuits historiques à 1000 cc avec `tests/tas.gd --candidat` dans une copie, puis les départs case 1, case 2 et les relances avec `--verifier`, `--file` et `--relance`. Contrôler Or en 300 et 500 cc, puis Argent et Bronze physiques. Recaler Diamant après Or avec `tests/evolution_diamant_natif.gd`, notamment le pont de GooGoo et ses relances. Vérifier les fichiers Diamant avec `tests/verifier_diamant.gd`, puis l'ordre et les replacements avec `outils/essai_diamant.py` et `tests/essai_quatuor_medailles.gd -- … --fantomes-physiques`.
2. Capturer les 48 références fixes avec `outils/generer_trajectoires.py`, puis les 12 du Grand Tirage avec `--pistes aleatoire` et un autre dossier de sortie. Valider les deux lots avant installation. GooGoo garde le pilotage physique. Vérifier la relecture et les relances avec `tests/verifier_trajectoires.gd` et le banc du quatuor. Mesurer ensuite les départs initiaux réels avec `python3 outils/essai_quatuor_medailles.py --sortie /tmp/ggk-v2-chronos --reel --departs initial --cc 1000 --pistes googoo hmigo blocus_2 alpinus voie_lardon aleatoire`. Reprendre les six pistes dans l'extraction avec `--extraire-depuis /tmp/ggk-v2-chronos/mesures.json`, puis actualiser `bots/temps_medailles.gd`.
3. Séparer les classements par `version_equilibrage`. Ajouter la colonne SQLite avec défaut 1 pour les lignes existantes. Conserver les identifiants `records.id` et les BLOB de `traces`. Recréer les deux index d'unicité partiels (compte ou pseudo historique) en ajoutant la version. Dans `salons/lobby.py`, l'inclure dans l'UPSERT, les recherches du record personnel, le rang et le top. Le serveur Godot enverrait la version dans les requêtes internes et l'annuaire la validerait contre la version configurée du salon. Les nouveaux écrans demanderaient explicitement la version 2 à `/api/classement` et transmettraient la même à `/api/trace` avec `historique`. Les requêtes sans version continueraient à lire la version 1. Le format binaire de trace reste lisible et le menu peut afficher les archives séparément.

Échantillons chronométrés avec `--fixed-fps 10` et le son Dummy. Six évaluations Or terminées à Hmigo ont pris 25,8 s. Les 3 120 évaluations du budget historique (grille, case 2, relance) représenteraient environ 3 h 45 en série au même débit. Quatre essais natifs Diamant de GooGoo ont pris 8,8 s en s'arrêtant tous à la huitième porte. Extrapoler 5 746 évaluations à ce débit donne environ 3 h 30 pour des essais aussi courts. Les tours complets, la recherche d'un candidat valide et les contrôles s'ajoutent à ce budget. Une course physique du quatuor à Hmigo en 500 cc a pris 15 s, soit un ordre de grandeur de 4 min pour 15 captures, plus l'import et les contrôles. Ces estimations comptent des mesures locales sur une seule configuration par outil. Les échantillons d'évolution ont écrit uniquement leurs candidats temporaires.

## Essayer avec le son

Depuis la racine du dépôt. Les commandes ci-dessous utilisent la sortie audio habituelle. Les figures de rampe et les dérapages violets permettent de monter la jauge. Appuyer sur T pour klaxonner.

```sh
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/hmigo/hmigo.tscn --cylindree 500 --balade 0 --bots 0 --sans-rattrapage
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/hmigo/hmigo.tscn --cylindree 1000 --balade 0 --bots 0 --sans-rattrapage
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/alpinus/alpinus.tscn --cylindree 500 --balade 0 --bots 0 --sans-rattrapage
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/alpinus/alpinus.tscn --cylindree 1000 --balade 0 --bots 0 --sans-rattrapage
```
