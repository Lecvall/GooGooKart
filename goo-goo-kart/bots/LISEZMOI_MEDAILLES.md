# Médailles de Course

## Classement à 1000 cc au 19 décembre 2026

Les quatre fantômes partent en case 1 avec un humain immobile en Speedrun,
après le décompte complet. Le serveur mesure la course entière en temps réel.
GooGoo garde ses pilotes physiques pour réagir au pont. Les six autres circuits
rejouent des trajectoires issues de courses physiques à 60 pas par seconde.

| Circuit | Tours | Portes | Diamant (ms) | Or (ms) | Argent (ms) | Bronze (ms) |
|---|---:|---:|---:|---:|---:|---:|
| GooGoo | 3 | 27 | 22 419 | 23 653 | 24 969 | 27 102 |
| Maison de Hmigo | 3 | 117 | 40 891 | 50 548 | 52 765 | 61 731 |
| Blocus 2 | 3 | 135 | 42 875 | 48 623 | 52 356 | 62 389 |
| Club Alpinus | 1 | 116 | 42 098 | 48 090 | 62 789 | 65 439 |
| Voie Lardon | 3 | 78 | 40 181 | 45 232 | 51 515 | 60 264 |
| Grand Tirage | 3 | 135 | 46 514 | 50 215 | 57 698 | 69 264 |
| Empire Balzamik | 2 | 268 | 96 606 | 105 987 | 120 637 | 139 336 |

Les [mesures du quatuor](trajectoires/temps_1000cc.json) alimentent
[la table de classement](temps_medailles.gd). Le contrôle vérifie les portes,
les commandes, l’absence de replacement et l’ordre strict des médailles.
Le 19 décembre, seules les six références Diamant en rejeu ont changé.
Le champ `sources.diamant` conserve les chronos des quatre fantômes relevés
ensemble. Les écarts du classement utilisent les temps Or du 18 décembre.

## Diamant à 1000 cc sur les six circuits en rejeu

| Circuit | Avant (s) | Après (s) | Idéal estimé (s) | Avance sur Or (s) | Calcul du faisceau | Générations |
|---|---:|---:|---:|---:|---:|---:|
| Maison de Hmigo | 44,965 | 40,891 | 40,233 | 9,657 | 30 min 09 s | 201 |
| Blocus 2 | 46,640 | 42,875 | 42,250 | 5,748 | 30 min 08 s | 167 |
| Club Alpinus | 45,190 | 42,098 | 41,467 | 5,992 | 30 min 10 s | 144 |
| Voie Lardon | 43,065 | 40,181 | 39,933 | 5,051 | 30 min 04 s | 232 |
| Grand Tirage | 48,548 | 46,514 | 46,117 | 3,701 | 30 min 04 s | 190 |
| Empire Balzamik | 104,787 | 96,606 | 95,300 | 9,381 | 70 min 12 s | 288 |

La recherche `--commandes` utilise la graine 441 et 16 processus Godot. Pour
couvrir toutes les portes dans le budget, le nombre de variantes par génération
a varié de 80 à 192, avec une à sept générations par porte avant l’arrivée.
L’idéal additionne les meilleurs tronçons de trois portes des finalistes, y
compris le dernier tronçon incomplet. Les angles et vitesses de sortie peuvent
différer. Les durées de calcul excluent les contrôles et les départs réels.

Sur Hmigo, réutiliser le processus Godot entre les lots modifiait légèrement
la ligne. Une correction du volant à partir du pas 596 a permis de retrouver
les 2 454 pas sur un départ neuf. Les cinq autres recherches ont relancé
Godot à chaque lot. Chaque TAS a reproduit son arrivée en quatuor physique
avant la capture. Les quatre rejeux sont restés actifs sur chacun des six
premiers départs réels, sans chute, remplacement ni porte manquée.

Sur les six circuits, Diamant accélère dès le premier pas. Toutes les figures tentées
ont réussi. La colonne « Réceptions » compte les dérapages commencés dès la
réception d’une figure, tous à zéro auparavant. Les violets d’origine étaient
relâchés au pas suivant. Le nombre entre parenthèses compte ceux
maintenus plus longtemps après optimisation.

| Circuit | Premier turbo (pas) | Figures | Réceptions | Violets (tardifs) | Diagnostic |
|---|---:|---:|---:|---:|---|
| Maison de Hmigo | 50 → 35 | 8 → 9 | 4 | 6 → 5 (4) | La ligne raccourcit de 140 m à l’horizontale. Les deux premiers bleus sont relâchés au pas suivant. |
| Blocus 2 | 72 → 72 | 8 → 10 | 4 | 1 → 1 (1) | Le premier dérapage atteint l’orange au lieu du bleu. Le freinage passe de 72 à 21 pas. |
| Club Alpinus | 68 → 68 | 4 → 4 | 1 | 11 → 5 (4) | La ligne raccourcit de 93 m à l’horizontale et les pas sans turbo passent de 1 360 à 932. |
| Voie Lardon | 92 → 42 | 6 → 6 | 3 | 12 → 2 (0) | Un bleu avance la première poussée de 50 pas. Les deux violets sont relâchés au pas suivant. |
| Grand Tirage | 40 → 38 | 9 → 11 | 2 | 0 → 0 (0) | Six oranges et deux figures de plus. Il reste 22 dérapages terminés sans atteindre le bleu. |
| Empire Balzamik | 69 → 38 | 10 → 10 | 0 | 0 → 4 (3) | Les pas sans turbo passent de 3 680 à 2 347. Trois relâchements surviennent encore pendant un turbo plus long. |

## GooGoo à 1000 cc, optimisation des commandes

Le Diamant d’origine ne freinait jamais. Il lâchait ses deux premiers
dérapages à 0,367 et 0,392 de charge, juste avant le bleu à 0,401.
Les violets étaient déjà relâchés au pas suivant. Deux chocs faisaient en
revanche chuter la vitesse de 62,6 à 30,7 m/s et de 67,6 à 41,1 m/s.
Le jeu ne donne aucun turbo de départ. Le gain vient du premier bleu,
de cordes plus courtes et des figures réussies plus tôt, sans attendre
systématiquement le violet. À 1000 cc, le bleu, l’orange et le violet donnent
0,294, 0,508 et 0,722 s de turbo. Le plafond passe de 49 à 61,74 m/s sous
turbo, puis à 67,62 m/s avec l’aura pleine.

| Mesure Diamant, 60 pas/s | Avant | Après |
|---|---:|---:|
| Pas par tour | 578 / 458 / 438 | 496 / 431 / 418 |
| Distance horizontale | 1 452 m | 1 404 m |
| Premier turbo | pas 112 | pas 40 |
| Pas sans turbo | 673 | 449 |
| Dérapages terminés sans palier / bleu / orange / violet | 7 / 13 / 4 / 4 | 4 / 11 / 6 / 6 |
| Figures réussies / tentées | 6 / 6 | 8 / 8 |
| Dérapages dès la réception d’une figure | 0 | 6 |
| Aura maximale | pas 1 030 | pas 731 |

Les deux premiers bleus arrivent après 0,408 et 0,430 de charge. Cinq des
six violets sont relâchés au pas suivant, le sixième deux pas après la charge.
Il reste des pertes, dont un choc au pas 187 et deux bleus relâchés alors
qu’un turbo plus long était encore actif.

`--commandes` part des réglages de secteur et compare 192 variantes par
génération sur 16 processus Godot. Chaque essai repart de la grille. On
modifie le volant, la corde, l’anticipation, le palier visé et le maintien
du bouton sur des plages de 2 à 30 pas, puis leurs limites au pas près.
Les dix meilleurs préfixes distincts avancent d’une porte après sept
générations. Aux portes intermédiaires, le score tient compte de la vitesse,
du turbo restant, de la charge et de l’aura. À l’arrivée, seul le nombre de
pas compte. Un second quatuor doit retrouver exactement les mêmes arrivées.

Lancer depuis la racine après import. Choisir une sortie neuve par recherche.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
python3 outils/optimiser_diamant.py --commandes --piste googoo --cc 1000 --graine 441 --jobs 16 --budget 3300 --generations 190 --sortie /tmp/ggk-googoo-commandes
python3 outils/optimiser_diamant.py --commandes --piste hmigo --cc 1000 --graine 441 --jobs 16 --budget 3600 --generations 820 --sortie /tmp/ggk-hmigo-commandes
```

Le plafond correspondant à ce parcours du faisceau est de sept générations
par porte après les deux premières, puis quinze générations sur l’arrivée.
Le champ `ideal_pas` additionne les meilleurs tronçons de trois portes des finalistes
de chaque génération. C’est une estimation optimiste, car leurs vitesses et
leurs angles de sortie peuvent différer. Relancer la même commande si le
budget expire avant le plafond. Pour une piste fixe, réenregistrer ensuite
ses trajectoires avec le projet de sortie
comme indiqué plus bas. Sur GooGoo, il faut seulement installer les TAS
de commandes. Les points servent au contrôle d’écart, jamais au déplacement
du kart. Le pilote reprend la conduite géométrique si la trajectoire dévie.

La recherche Diamant a duré 27 min 42 s, contrôles compris. Sur 36 480
évaluations, le meilleur résultat tient les cinq dernières générations
à 1 345 pas. La somme des neuf meilleurs tronçons donne 1 336 pas
(22,267 s), soit 0,150 s de moins. Les temps réels précédents étaient
24,565 / 27,482 / 28,849 / 33,065 s. Les nouveaux écarts à Diamant sont
de 5,5 % pour Or, 11,4 % pour Argent et 20,9 % pour Bronze.

L’Or reprend les réglages du départ Diamant, puis optimise ses propres appuis
avec le pont aux deux premiers tours. Un seul TAS suffit pour le départ et
la relance en première case. Diamant peut sauter la grille en physique.
Argent vise l’orange ou le violet selon la portion, Bronze relâche au bleu.
Les deux gardent un pilotage géométrique, sans TAS ni lecture du classement.

Les fantômes sont incorporels. Pour tester une gêne réelle, le banc peut
faire freiner le kart humain sur le pont au tour 2 et vérifier que l’accès
reste ouvert plus longtemps. Lors du contrôle réel, la fermeture passe de
3,017 à 5,117 s après l’ouverture du sanctuaire. Diamant termine en 22,416 s,
toujours en 1 345 pas. Les quatre médailles passent les 27 portes dans
l’ordre, sans replacement. En relance réelle, les temps sont de 22,416 /
23,649 / 26,382 / 27,099 s. Seul le premier départ sans gêne fait référence.

```sh
GOOGOO_PORT_ANNUAIRE=9 XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy --path goo-goo-kart --max-fps 120 -s tests/essai_quatuor_medailles.gd -- --solo --mode course --piste res://modes/course/googoo/googoo.tscn --cylindree 1000 --fantomes --speedrun --bots 0 --balade 0 --joueurs-min 1 --reel-quatuor --pont-occupe
```

## Conduite des pilotes Argent et Bronze

`medaille.gd` étend `KartInput` via `or.gd`. Affecter `medaille` à `"argent"`
ou `"bronze"` **avant** `add_child()`. Il partage les cibles géométriques,
les plaques et la lecture du pont du pilote Or, puis écarte ses références
de traces. Les empreintes des quatorze traces Or figurent dans
[`mesures_medailles/traces_or.sha256`](mesures_medailles/traces_or.sha256).

Le pilote ne modifie que gaz, frein, direction et le bouton de dérapage ou de figure.
Il n'écrit ni position, ni vitesse, ni statistiques, ni état physique,
ni temps de course. Il ne demande aucun replacement, objet ou pouvoir.
Il accélère dès le premier pas piloté. Les remises en grille des bancs
passent par les méthodes normales du jeu, avant le départ chronométré.
La table de classement n'est jamais consultée pour conduire.

En dehors de GooGoo à 1000 cc, Argent prend davantage la corde, freine
moins tôt et réalise des figures sur les tremplins. Bronze suit une ligne plus centrale, garde davantage de marge
au freinage et ne réalise pas de figures. Tous deux pilotent sans dérapage
chargé sur le plat. L'allure maximale demandée est 0,98 pour Argent et 0,92
pour Bronze ; Argent conserve 0,86 dans les enchaînements d'Alpinus en
1000 cc. La courbure peut demander moins de gaz ou du frein. Les turbos et
l'aura sont uniquement ceux obtenus par les règles physiques normales.

Les traces Or n'existent qu'en 1000 cc. En 300 et 500 cc, Or utilise donc
aussi `medaille.gd`, avec la ligne d'Argent, plein gaz (1,0) et une marge de
virage de 1,2 au lieu de 0,95. Argent y descend à 0,86 pour garder l'ordre
Or < Argent < Bronze.

<details>
<summary>Archives du 15 décembre 2026, avant le rééquilibrage</summary>

### Ancien trio avec un humain immobile

Ces temps réels du premier départ à 1000 cc sont conservés avec leurs journaux.

| Circuit | Tours | Portes | Or (ms) | Argent (ms) | Bronze (ms) |
|---|---:|---:|---:|---:|---:|
| GooGoo | 3 | 27 | 20 925 | 25 692 | 32 849 |
| Maison de Hmigo | 3 | 117 | 39 323 | 46 823 | 61 539 |
| Blocus 2 | 3 | 135 | 38 349 | 44 532 | 62 375 |
| Alpinus | 1 | 116 | 41 410 | 55 693 | 65 242 |
| Voie Lardon | 3 | 78 | 32 949 | 42 015 | 60 265 |

Preuves : [`mesures_medailles/trio_reel/`](mesures_medailles/trio_reel/),
avec les passages cumulés, tous les franchissements, les pas physiques,
les commandes de départ, les replacements et le code de sortie.

### Comparaison individuelle conservée

Les premiers départs individuels, case 1, 1000 cc, Speedrun, ont les chronos
réels suivants. Ils restent séparés de la table de classement actuelle.

| Circuit | Or (ms) | Argent (ms) | Bronze (ms) |
|---|---:|---:|---:|
| GooGoo | 20 910 | 25 991 | 33 137 |
| Maison de Hmigo | 39 328 | 46 832 | 61 553 |
| Blocus 2 | 38 349 | 44 532 | 62 381 |
| Alpinus | 41 415 | 55 706 | 65 247 |
| Voie Lardon | 32 949 | 42 015 | 60 264 |

Preuves : [`mesures_medailles/individuel_reel/`](mesures_medailles/individuel_reel/).
Le premier chrono Argent à Alpinus, avant le réglage final, était 52 840 ms.
Il a été remplacé après avoir constaté une marge trop faible sur Or en case 2
relancée. Le réglage final est celui de 55 706 ms ci-dessus.
Ce dernier relevé individuel a été fait pendant la transition du quota de
bots : son journal montre aussi un bot normal additionnel. Le fantôme reste
incorporel et ses 3 342 pas sont identiques au contrôle final avec exactement
un kart. Les 120 contrôles accélérés finaux vérifient explicitement cet
isolement. Les cinq trios réels ont servi à la première table de classement.

Sur GooGoo, Or fait évoluer le pont pour tous les concurrents. Dans le trio,
Argent et Bronze rejoignent donc plus tôt la voie ouverte du dernier tour.
En pas physiques, leurs courses passent de 25 983 / 33 133 ms en individuel
à 25 683 / 32 850 ms ensemble. Aucun temps ni état de piste n'est forcé
par le pilote pour produire cette différence. Les autres premiers départs
gardent les mêmes nombres de pas que les parcours individuels de case 1.

### Contrôles de conduite

Godot **4.7.2.stable.official.ed1daf0bf**, Jolt, 60 pas physiques/s,
statistiques standard et pistes du dépôt partagé. Aucune importation globale,
aucun service distant d'entraînement et aucune soumission de record.
Chaque processus utilise un `XDG_DATA_HOME` temporaire et un annuaire limité
à `127.0.0.1:9`. Aucun compte n'est identifié. Les mesures réelles démarrent
depuis la scène native ; le joueur garde ses commandes normales à zéro.

- **120 courses individuelles à 1000 cc** : cinq pistes × trois médailles ×
  deux cases × Course/Speedrun × premier départ/relance. Toutes terminées,
  toutes les portes dans l'ordre, aucun replacement, aucun abandon,
  commandes dans les limites et gaz positifs au premier pas Argent/Bronze.
  Or < Argent < Bronze partout avec une marge de plus de 8 % entre médailles.
  Minimum Or→Argent : **9,17 %**, à Hmigo case 2 relancée.
  Minimum Argent→Bronze : **13,26 %**, à Alpinus case 1 relancée.
- **240 courses à 300/500 cc** : cinq pistes × trois médailles × deux
  cylindrées × deux cases × Course/Speedrun × premier départ/relance.
  Toutes terminées sans replacement. Or < Argent < Bronze partout :
  minimum Or→Argent **8,8 %** (Blocus 2, 500 cc), Argent→Bronze **12,2 %**
  (Alpinus, 300 cc relancé).
- **10 courses du trio accélérées** : cinq pistes × premier départ/relance,
  un humain et les trois fantômes natifs en case commune 0. Tous terminent,
  avec une marge supérieure à 8 % entre médailles et aucun replacement.
- **10 courses du trio au chronomètre réel** : mêmes cinq pistes et relances,
  parcours de démarrage natif complet, trois fantômes et un humain immobile.
  Le banc vérifie aussi que le chrono est à moins de 100 ms du nombre de
  pas physiques, et que le dernier passage est le temps total.

Les fichiers `mesures.json` et les journaux bruts sont conservés dans
[`mesures_medailles/`](mesures_medailles/). En accéléré, utiliser
`simulation_ms = round(pas × 1000 / 60)` ; le champ `ms` du serveur ne mesure
alors que le temps de calcul et n'est jamais une référence de classement.
La matrice accélérée charge la partie native directement pour éviter le
préchauffage graphique ; les mesures réelles passent par le démarrage du jeu.

Les relances utilisent le même kart après 30 pas de conduite, puis la remise
en grille du jeu. Le trio emprunte `demander_recommencer()`. Les contacts
conservés par `CharacterBody3D`, le décompte et les obstacles mobiles peuvent
changer un parcours, surtout à Alpinus et sur la boucle magnétique. Les
références restent donc celles du premier départ. Les contrôles couvrent
ces scénarios déterministes, avec la graine 441 et un humain immobile ;
ils ne garantissent pas tous les états possibles d'une course multijoueur.

| Trio réel après relance | Or (ms) | Argent (ms) | Bronze (ms) |
|---|---:|---:|---:|
| GooGoo | 20 914 | 25 626 | 32 802 |
| Maison de Hmigo | 39 328 | 46 786 | 61 495 |
| Blocus 2 | 38 349 | 44 492 | 62 357 |
| Alpinus | 44 931 | 55 722 | 65 238 |
| Voie Lardon | 36 030 | 41 984 | 60 231 |

Sur les dix trios réels, la marge minimale Or→Argent est **16,02 %**
(Blocus 2 relancé), et Argent→Bronze **17,08 %** (Alpinus relancé).
Le banc réel passe par le menu et son décompte complet ; les conditions de
contact après la relance diffèrent de celles du banc accéléré qui raccourcit
le décompte. À Alpinus, Or roule ainsi 44 931 ms en relance réelle contre
42 950 ms simulées dans le scénario accéléré. Les deux résultats sont
conservés, et le pilote Or n'a pas été modifié.

### Anciens bancs depuis la racine du dépôt

Utiliser les ressources déjà importées. Aucun éditeur ou `--import` n'est requis.

```sh
python3 outils/essai_medailles.py --sortie /tmp/ggk-individuel-1000
python3 outils/essai_medailles.py --cc 300 500 --sortie /tmp/ggk-petites
python3 outils/essai_medailles.py --reel --cases 1 --modes speedrun --departs initial --sortie /tmp/ggk-individuel-reel
python3 outils/essai_medailles.py --trio --sortie /tmp/ggk-trio
python3 outils/essai_medailles.py --trio --reel --sortie /tmp/ggk-trio-reel
```

`--jobs` règle le nombre de processus (3 par défaut). `--reprendre` réutilise
uniquement des journaux valides du même dossier : l'employer seulement si le
pilote, la physique, les pistes et le banc n'ont pas changé.

</details>

## Réenregistrer après une modification de la physique

Depuis la racine, avec Godot 4.7.2, utiliser une **nouvelle sortie** à chaque
changement de physique, de piste ou de pilote. Les cinq pistes disponibles dans les trois
cylindrées, Grand Tirage compris, donnent 60 fichiers. Empire Balzamik ajoute
quatre références à 1000 cc. GooGoo conserve ses pilotes physiques à cause du pont.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy --path goo-goo-kart --import
python3 outils/generer_trajectoires.py --pistes hmigo blocus_2 alpinus voie_lardon aleatoire --jobs 16 --sortie /tmp/ggk-nouveau-drift --installer
python3 outils/generer_trajectoires.py --pistes empire --cc 1000 --jobs 16 --sortie /tmp/ggk-drift-empire --installer
```

Chaque Godot simule un quatuor à 60 pas/s. Le catalogue et les journaux
restent dans la sortie, les captures dans `projet/bots/trajectoires/`.
Comparer les SHA-256 de `catalogue.json` avec une seconde sortie `--jobs 1`
pour vérifier les octets. Les dates restent extérieures aux ressources.
`--reprendre` continue une copie interrompue sans changer de physique.

Une fois les captures installées, contrôler les ressources puis chronométrer
le premier départ du quatuor pour chaque piste. Le banc réel vérifie aussi
que les quatre lectures restent actives du départ à l’arrivée sur les six
circuits enregistrés.

```sh
sha256sum --check goo-goo-kart/bots/mesures_medailles/traces_or.sha256
XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy --path goo-goo-kart -s tests/verifier_trajectoires.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --audio-driver Dummy --path goo-goo-kart -s tests/verifier_diamant.gd
python3 outils/essai_quatuor_medailles.py --pistes googoo hmigo blocus_2 alpinus voie_lardon aleatoire empire --cc 1000 --departs initial --reel --sortie /tmp/ggk-temps
python3 outils/essai_quatuor_medailles.py --pistes googoo hmigo blocus_2 alpinus voie_lardon aleatoire empire --extraire-depuis /tmp/ggk-temps/mesures.json --sortie /tmp/ggk-temps
```

Reporter les valeurs de `references_ms` dans `temps_medailles.gd` et le tableau
ci-dessus. Conserver les mesures et les empreintes des ressources dans
`trajectoires/temps_1000cc.json` et son extrait `temps_aleatoire_1000cc.json`.

## Relancer la recherche Diamant par secteurs

```sh
python3 outils/optimiser_diamant.py --piste hmigo --cc 1000 --budget 120 --jobs 16 --sortie /tmp/ggk-diamant-hmigo
```

La recherche part du réglage livré dans `diamant_tas`. Sur Club Alpinus,
les trois épingles et la sortie suivent désormais les réglages des secteurs.
Les anciens points de sortie fixes bloquaient le kart avec le nouveau drift.
Comparer le résultat à la référence en jeu avant installation.
La recherche fait varier la ligne, le freinage et les dérapages par secteur.
Le budget en secondes exclut
la préparation et les contrôles finaux. Relancer la même commande reprend la
dernière génération complète de 64 essais. Pour reproduire un résultat dans
une sortie neuve, garder la graine (`--graine 441` par défaut), donner le même
plafond `--generations N` et un budget suffisant. Les temps de `bilan.json`
sont en pas physiques, à diviser par 60. Le candidat validé reste dans
`projet/bots/diamant_tas/`. On peut passer ce `projet` à `--projet` du
générateur pour réenregistrer avec ce candidat. Rien n'est installé par ces commandes.

Pour pousser plus loin un Diamant déjà validé, passer son projet à
`--projet` et conserver une sortie distincte. `--affiner` cible surtout les
secteurs où le kart freine ou roule sans turbo. Il ajuste la corde et
l’anticipation autour du réglage précédent. Seul le chrono de la course
complète départage les arrivées valides.

```sh
python3 outils/optimiser_diamant.py --affiner --projet /tmp/ggk-diamant-hmigo/projet --piste hmigo --cc 1000 --budget 600 --jobs 16 --sortie /tmp/ggk-diamant-hmigo-fin
```
