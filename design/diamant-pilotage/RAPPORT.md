**Diamant : pilote physique et résultats figés pour l’intégration hybride**

Le pilote `res://bots/diamant.gd` est livré, instanciable par `.new()` sans argument, avec `medaille = "diamant"`. Partie fournit Carbo et l’identité de fantôme. Le périmètre final demandé par le coordinateur est validé : les quinze départs communs des cinq circuits et trois cylindrées, puis les trois relances de GooGoo, passent avec un humain immobile et les quatre vrais fantômes. Les dix-huit contrôles ont toutes les portes dans l’ordre, des commandes valides, zéro replacement avant ou après arrivée, aucun déplacement horizontal de l’humain et l’ordre final Diamant < Or < Argent < Bronze.

**L’objectif d’une avance extrêmement forte n’est pas atteint partout.** En 1000 cc, l’avance physique sur Or n’est que de 17 à 367 ms sur les quatre circuits fixes. Les records publics d’Alpinus et Hmigo restent plus rapides. Le coordinateur a demandé de figer ces résultats pour la capture hybride ; une recherche séparée prendra le relais. Les poses capturées doivent conserver la cadence et les performances de la course physique validée.

**Mesures finales du pilote partagé**

Godot `4.7.2.stable.official.ed1daf0bf`, Jolt, statistiques normales, 60 pas physiques par seconde, Speedrun, première case commune, humain sans commandes. Ces valeurs sont les pas physiques réellement exécutés divisés par 60, arrondis à la milliseconde. **Elles ne sont pas les millisecondes du chrono mural d’un processus accéléré.** Les chronos officiels locaux et la capture des 48 ressources des circuits fixes sont confiés aux autres workers.

Les références publiques ont été relues uniquement en GET le **17 décembre 2026 à 00:05:14 UTC**. L’API ne certifie pas le commit, le départ ni les conditions physiques d’un record historique. La comparaison est donc indicative, sans équivalence de version garantie.

| Circuit | cc | Diamant physique (s) | Or physique (s) | Avance sur Or (ms) | Premier record public (s) |
|---|---:|---:|---:|---:|---:|
| GooGoo | 300 | 34,867 | 39,900 | 5 033 | 35,218 |
| GooGoo | 500 | 30,383 | 32,550 | 2 167 | 34,983 |
| GooGoo | 1000 | 20,350 | 23,583 | 3 233 | 21,162 |
| Alpinus | 300 | 73,083 | 87,367 | 14 284 | 76,003 |
| Alpinus | 500 | 55,650 | 70,617 | 14 967 | 70,614 |
| Alpinus | 1000 | 41,050 | 41,417 | 367 | 35,880 |
| Blocus 2 | 300 | 63,217 | 70,933 | 7 716 | 71,243 |
| Blocus 2 | 500 | 52,917 | 57,983 | 5 066 | 89,335 |
| Blocus 2 | 1000 | 38,133 | 38,350 | 217 | 51,191 |
| Voie Lardon | 300 | 57,850 | 72,383 | 14 533 | 65,488 |
| Voie Lardon | 500 | 45,850 | 57,717 | 11 867 | 67,219 |
| Voie Lardon | 1000 | 32,933 | 32,950 | 17 | 33,797 |
| Hmigo | 300 | 62,683 | 71,750 | 9 067 | 68,220 |
| Hmigo | 500 | 56,850 | 58,750 | 1 900 | 62,548 |
| Hmigo | 1000 | 38,983 | 39,333 | 350 | 37,233 |

Les données natives complètes, incluant Bronze et Argent, sont dans [mesures-departs-physiques.json](mesures-departs-physiques.json). Les réponses publiques datées sont conservées dans [classements-publics.json](classements-publics.json). Les endpoints de contrôle sont les classements [GooGoo](https://googookart.davidtom.ovh/api/classement?piste=googoo&cylindree=1000), [Alpinus](https://googookart.davidtom.ovh/api/classement?piste=alpinus&cylindree=1000), [Blocus 2](https://googookart.davidtom.ovh/api/classement?piste=blocus_2&cylindree=1000), [Voie Lardon](https://googookart.davidtom.ovh/api/classement?piste=voie_lardon&cylindree=1000) et [Hmigo](https://googookart.davidtom.ovh/api/classement?piste=hmigo&cylindree=1000), avec la cylindrée adaptée pour les autres lignes.

| GooGoo relancé | Diamant physique (s) | Or physique (s) | Portes | Replacements |
|---|---:|---:|---:|---:|
| 300 cc | 35,183 | 39,833 | 27/27 | 0 |
| 500 cc | 30,383 | 32,483 | 27/27 | 0 |
| 1000 cc | 20,350 | 23,717 | 27/27 | 0 |

Ces relances utilisent le même kart après trente pas de conduite, puis la vraie demande de relance Speedrun. Voir [mesures-googoo-relances-physiques.json](mesures-googoo-relances-physiques.json) et les [journaux](journaux/).

**Exception de trajectoire de Diamant et arrivée de GooGoo**

En 1000 cc, Diamant saute physiquement une barrière fermée au pas 421 du premier tour, porte 7 : il est en l’air, gaz à 1, frein à 0, direction −0,8904. Le segment mesuré va de `(-35.42741, 3.612212, 49.01044)` à `(-36.09341, 3.822378, 47.90145)`. Ce saut est l’exception de trajectoire autorisée pour Diamant seul. Les mêmes contrôles donnent zéro franchissement de barrière fermée pour Or, Argent et Bronze.

L’ancien candidat arrivait au pas 1222 puis était replacé trente pas plus tard, en continuant hors de la piste après sa ligne. Les deux derniers secteurs ont été réoptimisés avec une validation poursuivie après l’arrivée. Le candidat figé arrive au pas 1221 et reste sur la piste ; le pilote freine ensuite par les commandes normales. Les deux départs 1000 cc passent désormais sans aucun replacement, même après arrivée.

Le pilote ne modifie aucun état partagé du pont. L’exclusion de Diamant du rythme et de l’occupation du pont, ainsi que l’accès aux +3 d’aura normaux du drift violet, ont été intégrés par le worker propriétaire du jeu. Le klaxon reste inchangé.

**Pilotage, enregistrement et reproductibilité**

Les ressources propres à Diamant contiennent les positions de repère, les commandes de volant en double précision, les boutons et deux vecteurs de paramètres par secteur. Les positions servent à choisir une cible ou à corriger le volant. Le pilote ne les applique jamais au kart ; il ne modifie ni transform, vitesse, statistiques, portes, temps ni résultat.

Le mode physique livré calcule les commandes avec les réglages optimisés de chaque secteur. La relecture des commandes dispose d’une correction latérale et sert à l’amorçage d’un départ posé ; sa version complète reste disponible par `conduite_sectorielle = false` et a été essayée. Une reprise depuis le sol peut conserver un contact de CharacterBody3D du pas précédent ; le premier secteur enregistré sert à retrouver un départ compatible avant de transmettre la main. Le pilote synchronise aussi son sens de drift sur l’état physique réel. Les pas paralysés restent présents dans les enregistrements, avec des commandes nulles.

Les traces de référence de l’entraînement ont été copiées sous `bots/diamant_guides/` depuis `842b67d` : les douze ressources sont identiques au contenu de ce commit. Diamant ne dépend donc pas des modifications ultérieures des fichiers Or. Le guide supplémentaire de GooGoo 300 vient de la géométrie d’une trace publique lue en GET et compilée localement ; aucun replacement après départ n’y est admis. Le gain de Diamant vient d’une nouvelle course conduite dans la physique, pas du temps annoncé par cette trace. Voir [source-guide-googoo-300.json](source-guide-googoo-300.json).

La recherche compte **5 746 évaluations locales observées dans les journaux**, comprenant les courses complètes et les tentatives arrêtées. Plusieurs protocoles ont été explorés : évolution par secteurs, meilleurs préfixes, drift, anticipation, freinage, rampes d’aura, guides géométriques et arrivée propre. Les budgets interrompus ou repris sont comptés par évaluations effectivement terminées. Les champions des protocoles intermédiaires ne remplacent pas la validation native finale : [entrainement.json](entrainement.json).

Des bancs en cadence réelle ont également été exécutés pendant le développement. Les 66 mesures conservées sont explicitement [intermédiaires](mesures-reelles-intermediaires.json) : elles incluent des états précédents et ont notamment révélé le blocage de Blocus 500 relancé. Elles ne constituent pas le catalogue final de la version hybride et ne sont pas présentées comme les chronos officiels des ressources figées.

**Périmètre hybride et limites restantes**

Les douze départs communs fixes — Alpinus, Blocus 2, Voie Lardon et Hmigo, dans les trois cylindrées — sont figés pour la capture des 48 courses des quatre médailles. Le lecteur hybride est réalisé par un autre worker. Il rejouera les courses physiques capturées sur ces circuits, y compris à la relance. GooGoo conserve intégralement son pilotage physique, avec ses trois cylindrées et ses deux départs validés.

Le forçage `--fantomes-physiques` permet toujours de mesurer la conduite réelle après intégration du lecteur. Les relances physiques de tous les circuits fixes n’ont pas été déclarées stabilisées : les explorations avaient encore montré une inversion sur Alpinus 1000 et un replacement sur Voie Lardon 500/1000 relancés. Les prototypes d’optimisation de ces relances ne sont pas livrés. Les relances Hmigo 500 et Blocus 500 disposent toutefois de ressources propres validées, à 53,850 et 55,217 s physiques dans le banc natif.

Pour atteindre l’objectif de vitesse restant, poursuivre une recherche physique séparée sur les quatre circuits fixes 1000 cc : optimiser les commandes et les décisions de saut dans des fenêtres de secteurs du banc natif, cibler les paramètres réellement actifs du guide, réenregistrer le gagnant et contrôler sa reproductibilité. Garder Or à son niveau et conserver la cadence des courses capturées.

**Reproduire**

Les outils importent uniquement une copie temporaire, avec profils de données, configuration et cache isolés. Les outils fournis et les sous-processus lancés depuis la consigne de silence imposent `--audio-driver Dummy`. Aucun volume système ni préférence du joueur n’est modifié.

```sh
python3 outils/essai_diamant.py --natif --accelere --modes depart --sortie /tmp/diamant-departs
python3 outils/essai_diamant.py --natif --accelere --pistes googoo --modes relance --sortie /tmp/diamant-relances
# Refaire les six courses GooGoo sans accélération, un seul Godot de mesure :
python3 outils/essai_diamant.py --natif --pistes googoo --sortie /tmp/diamant-googoo-reel
```

`tests/evolution_diamant.gd` conserve l’optimisation locale et les checkpoints ; `tests/evolution_diamant_natif.gd` utilise la création exacte avec un humain et les quatre fantômes. Son JSON local est fourni par `GGK_DIAMANT_ENTRAINEMENT`, et ses arguments de partie doivent inclure `--fantomes-physiques` après `--`. `tests/compiler_guide_diamant.gd` compile uniquement des données géométriques ; `tests/verifier_diamant.gd` vérifie les quinze ressources de grille, leurs commandes finies et leurs secteurs.

Les [empreintes](empreintes.json) identifient le pilote, les ressources et les sources de physique. Le pilote figé vaut `3a33dd0fba5f35e60314fde5ee01c66564df6f917a80cbd70161224a7dc521e9`. Le dépôt partagé, les changements des autres workers et les cinq fichiers `.import` locaux ont été préservés ; tous les imports de cette tâche ont eu lieu dans les copies temporaires. Aucun commit, push, déploiement, POST de score ni écriture de catalogue de références n’a été effectué.
