# Bot or 1000 cc · 15 décembre 2026

Les cinq traces de première case ont franchi toutes les portes dans le jeu en Speedrun, départ arrêté, sans replacement ni pilotage de secours. Pour ce premier contrôle, le serveur local n'avait que le fantôme, d'identifiant négatif. Aucun temps n'a été soumis. Le gain est calculé sur la course entière par `100 × (référence − temps local) / référence`.

| Circuit | Tours | Portes | Pi (ms) | Bot initial local (ms) | Bot or local (ms) | Avance sur le Pi (ms) | Gain Pi | Gain sur le bot initial |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| GooGoo | 3 | 27 | 25 510 | bloqué | 20 916 | 4 594 | 18,01 % | — |
| Alpinus | 1 | 116 | 48 701 | 52 764 | 41 415 | 7 286 | 14,96 % | 21,51 % |
| Blocus 2 | 3 | 135 | 51 191 | 53 018 | 38 349 | 12 842 | 25,09 % | 27,67 % |
| Voie Lardon | 3 | 78 | 48 632 | 50 081 | 32 949 | 15 683 | 32,25 % | 34,21 % |
| Maison de Hmigo | 3 | 117 | 47 438 | 53 300 | 39 332 | 8 106 | 17,09 % | 26,21 % |

Les cinq lectures de contrôle du 15 décembre à 18 h 37 UTC utilisent uniquement `GET https://googookart.davidtom.ovh/api/classement?piste=googoo&cylindree=1000&pseudo=Reference`, en adaptant la piste. La référence est `top[0].temps`. Le meilleur tour du Pi vaut 48 701 ms à Alpinus et respectivement 8 211, 16 657, 16 015 et 15 235 ms sur GooGoo, Blocus 2, Voie Lardon et Hmigo. Ces données concordent avec les formats locaux. L'API ne donne ni les passages, ni la case de départ, ni la version physique ou géométrique de la course historique. Cette comparaison ne certifie donc pas des conditions identiques sur le Pi.

Le témoin reprend le pilote et les traces du dépôt à `1e40207`, sur le même moteur et les mêmes [pentes](../../../design/courses/dj-alpinus/pentes.md), [rampes et règles d'aura](../../../captures/course/AURA.md) que le champion. Alpinus n'avait pas de trace et utilise alors le pilote autonome. Le témoin reste bloqué au tour 3, porte 7 de GooGoo après 5 400 pas. Il ne valide aucune figure sur les quatre circuits terminés. Les gains locaux incluent l'exploitation des tremplins par le bot, sans isoler la contribution de chaque figure ou du tracé.

## Contrôles dans le jeu

Godot 4.7.2.stable.official.ed1daf0bf, Jolt, 60 pas physiques par seconde, statistiques standard 1000 cc, facteur 3,5. En Speedrun, les objets sont désactivés et le serveur mesure les passages cumulés depuis « Partez ! » avec son horloge en millisecondes. Les temps du tableau précédent viennent de cette horloge, avec le décompte normal. Les petites différences avec le nombre de pas divisé par 60 dépendent de la cadence du processus. Les essais accélérés utilisent exclusivement les pas pour comparer les candidats.

| Circuit | Pas sur la trace | Passages Speedrun (ms) | Figures réussies | Aura finale | Case 2 avant adaptation (s) | Écart 4,5 m (s) | Relance (s) |
|---|---:|---|---:|---:|---:|---:|---:|
| GooGoo | 1 255 | 8 349 / 14 933 / 20 916 | 4 | 80 | 27,633 | 27,000 | 20,917 |
| Alpinus | 2 485 | 41 415 | 3 | 60 | 41,550 | 43,250 | 43,300 |
| Blocus 2 | 2 301 | 14 316 / 27 049 / 38 349 | 9 | 100 | 44,117 | 45,433 | 38,350 |
| Voie Lardon | 1 977 | 12 966 / 23 466 / 32 949 | 6 | 100 | 36,683 | 36,483 | 36,033 |
| Maison de Hmigo | 2 360 | 14 433 / 27 549 / 39 332 | 5 | 100 | 42,933 | 53,783 | 39,333 |

Les cinq essais en Course classique ont reproduit les mêmes pas et portes. Les trois colonnes de droite sont mesurées en simulation à 60 Hz. Chaque essai se termine sans replacement avec les obstacles et les variantes normaux. La colonne « Case 2 avant adaptation » correspond à la trace de première case utilisée depuis la deuxième. Elle explique le besoin d'une trajectoire distincte. Un écart artificiel de 4,5 m ou une autre phase de la passerelle peut encore faire perdre l'avance, en particulier sur GooGoo et Hmigo.

## Défi avec un joueur

Le parcours solo de course utilise `--solo --mode course --bots 1 --bot-or`. Le bouton « Solo avec bots » du menu ouvre les arènes. Le contre-la-montre rapide ne réserve qu'une place et désactive le Bot or. En réseau, la création d'un salon Course, avec ou sans Speedrun, permet de choisir deux places et un bot, or inclus.

Dans les trois départs ordinaires, le **bot occupe la case 1 et le joueur la case 2**. En solo, `Partie` crée le fantôme avant d'inscrire le joueur. Dans un salon, le serveur le crée avant la fin de la connexion WebSocket. La première case libre change quand le salon se remplit. Le premier joueur a la case 2, le deuxième prend la case 1 libérée par le bot. Quand le premier joueur quitte le salon avant la grille, le **joueur restant conserve la case 1 et le bot revient en case 2**. Le jeu garde sa logique d'attribution.

Les contrôles utilisent le projet Godot local, un joueur d'identifiant positif piloté par des entrées automatiques et un fantôme d'identifiant négatif. Le test solo passe par la scène de démarrage. En salon, le test reprend les arguments de `salons/lobby.py::lancer`, remplace le pack exporté par le projet local et connecte de vrais clients sur `127.0.0.1`. Il ne clique pas dans l'interface. Le joueur se déclare prêt et accélère pendant 48 pas. Il reste en course sans finir. La balade de 10 s et le décompte de 3 s s'écoulent en temps réel. Le serveur vérifie les emplacements et les vitesses nulles sur la grille, les portes successives, l'arrivée, l'horloge et en Speedrun les passages cumulés. L'annuaire de test local renvoie un classement vide et fait échouer le contrôle à toute tentative de publication.

Les **25 départs avec joueur** passent le seuil de 5 % sans replacement. Les temps sont ceux du serveur en ms. La dernière colonne compare le plus lent des cinq essais à `top[0].temps`, confirmé en lecture seule le 15 décembre à 18 h 50 UTC sur les cinq circuits. « Retour » désigne la réapparition du bot après la déconnexion du premier joueur.

| Circuit | Solo | Salon Course | Salon Speedrun | Retour Course | Retour Speedrun | Gain minimal |
|---|---:|---:|---:|---:|---:|---:|
| GooGoo | 20 916 | 20 915 | 20 924 | 21 932 | 21 932 | 14,03 % |
| Alpinus | 44 932 | 44 931 | 44 932 | 41 499 | 41 498 | 7,74 % |
| Blocus 2 | 38 348 | 38 348 | 38 348 | 37 315 | 37 315 | 25,09 % |
| Voie Lardon | 36 040 | 36 040 | 36 032 | 34 632 | 34 632 | 25,89 % |
| Maison de Hmigo | 39 340 | 39 331 | 39 331 | 42 881 | 42 881 | 9,61 % |

Sur GooGoo en deuxième case, la trace de grille seule donnait 30 032 ms après la balade. La variante de relance passe les trois tours à 8 483, 15 783 et 21 932 ms en Speedrun, avec 27 portes et sans pilotage de secours. Sur Hmigo, le retour en salon Course prenait 48 615 ms avec la seule trace de première case. Sur Alpinus et Voie Lardon le pilote de secours prend encore le relais en cours de route. Les mesures couvrent ces départs et ce comportement du joueur, sans garantie pour tous les états des obstacles, de la passerelle ou des autres concurrents.

Depuis `goo-goo-kart/`, lancer les cinq scénarios sur les cinq circuits avec la commande suivante. Les temps de référence utilisés par le test sont des constantes locales. Le script ne consulte pas le Pi.

```sh
python3 ../outils/essai_defi_or.py --jobs 5
python3 ../outils/essai_defi_or.py --modes retour retour-speedrun --pistes googoo
```

## Reproduire localement

Depuis `goo-goo-kart/`, utiliser une copie stable du projet avec les ressources déjà importées. Les commandes suivantes fonctionnent sans réseau. Limiter le nombre de processus simultanés selon les ressources disponibles. Lors des mesures, cinq processus à priorité réduite tournaient sur 16 processeurs logiques avec `worker_pool/max_threads=2` dans la section `[threading]` du fichier `override.cfg` de la copie d'entraînement.

```sh
export DOSSIER_OR="$HOME/.local/state/ggk-or/sect"
printf '%s\n' googoo alpinus blocus_2 voie_lardon hmigo |
  xargs -P 5 -n 1 sh -c 'nice -n 14 godot --headless --fixed-fps 10 -s tests/evolution_or.gd -- "$1" "$DOSSIER_OR" 400 902' sh
```

Le nombre est un total par circuit. Ici, les 250 premiers essais ont été suivis d'une reprise à 400 avec la graine 902. Après chaque évaluation, `population.dat` conserve le générateur aléatoire, les huit meilleurs individus disponibles, les préfixes et l'itération. Le meilleur parcours achevé est conservé dans `champion.res` dans le même sous-dossier par circuit. Pour poursuivre, augmenter le total. Utiliser un dossier neuf après un changement de graine, de moteur, de piste, de règles ou de pilote. Ne pas lancer deux processus sur le même sous-dossier.

Les commandes ci-dessous réenregistrent le candidat depuis une scène neuve, puis vérifient la ressource. **La commande `--candidat` remplace la trace locale du circuit.** Pour tester les traces livrées sans les changer, omettre cette commande. L'ancien balayage de profils par `tests/tas.gd` sans option réécrit également la ressource.

```sh
set -e
for piste in googoo alpinus blocus_2 voie_lardon hmigo; do
  nice -n 12 godot --headless --fixed-fps 10 -s tests/tas.gd -- "$piste" --candidat "$DOSSIER_OR"
  for controle in --verifier --classique --file --ecart --relance; do
    nice -n 12 godot --headless --fixed-fps 10 -s tests/tas.gd -- "$piste" "$controle"
  done
  nice -n 12 godot --headless --max-fps 120 -s tests/tas.gd -- "$piste" --reel
done
```

Pour refaire le témoin dans une copie séparée, reprendre uniquement `bots/or.gd` et le contenu de `bots/tas/` à `1e40207`, en conservant le lecteur compatible `bots/trace.gd`, le nouveau test et le reste du projet commun. Exécuter le dernier test avec `--reel --initial`. Ce mode accepte une arrivée du pilote autonome. L'absence d'arrivée dans les 90 secondes simulées reste un échec.

### Deuxième case

L'option `--file` réserve la première case à un autre kart et utilise des sauvegardes suffixées `_file2`. Après une balade, Godot peut conserver la dernière indication de contact au sol du kart. Sur GooGoo et Alpinus, une deuxième recherche `--file --relance` a donc démarré après un premier contact et une remise en grille par le jeu. Le pilote sélectionne cette variante au signal de replacement si le kart était au sol. Les fichiers de la première case restent inchangés.

Les commandes ci-dessous réécrivent seulement les variantes de deuxième case. Pour une simple vérification, exécuter uniquement les lignes `tests/tas.gd` sans `--candidat` ni son argument.

```sh
set -e
grille="$HOME/.local/state/ggk-or/grille-reproduction"
for piste in googoo alpinus blocus_2 voie_lardon hmigo; do
  total=145
  graine=902
  if [ "$piste" = googoo ]; then total=200; graine=444; fi
  nice -n 14 godot --headless --fixed-fps 10 -s tests/evolution_or.gd -- "$piste" "$grille" "$total" "$graine" --file
  nice -n 14 godot --headless --fixed-fps 10 -s tests/tas.gd -- "$piste" --file --candidat "$grille"
  nice -n 14 godot --headless --fixed-fps 10 -s tests/tas.gd -- "$piste" --file
done
for piste in googoo alpinus; do
  nice -n 14 godot --headless --fixed-fps 10 -s tests/evolution_or.gd -- "$piste" "$grille" 170 902 --file --relance
  nice -n 14 godot --headless --fixed-fps 10 -s tests/tas.gd -- "$piste" --file --relance --candidat "$grille"
  nice -n 14 godot --headless --fixed-fps 10 -s tests/tas.gd -- "$piste" --file --relance
done
```

## Recherche et lecture

Le génome stocke deux vecteurs par secteur et par tour. Il règle la corde et sa limite, le seuil de turbo avant un saut, le palier de sortie du drift, l'anticipation, le seuil de freinage, le décalage latéral et la priorité aux tremplins. Sur GooGoo, cette dernière permet aussi d'essayer la route principale. Les trois phases et les événements de la passerelle restent gérés par le jeu.

La recherche part de six profils avec trois stratégies de rampe, puis sélectionne des parents par tournoi. Elle croise et mute des plages de portes. Elle peut aussi réutiliser la meilleure approche connue toutes les deux portes de GooGoo et toutes les cinq portes ailleurs. La vitesse, le turbo et l'aura à cet endroit départagent les approches. Seul le nombre de pas d'une course complète avec toutes les portes et sans replacement détermine le champion. Les tentatives interrompues ne fournissent que des préfixes. Chaque essai recrée un kart pour éviter de conserver le contact au sol du précédent. L'évolution a dépassé l'objectif sur chaque circuit, sans entraînement par renforcement.

En course, le serveur lit les commandes à 60 Hz, avec correction latérale et contrôle de l'appui au décollage. La trace conserve aussi des points de repère et les réglages de secours. Si la trajectoire diverge, le pilote autonome reprend la main, suit les portes et recale sa progression dans un voisinage borné de la trace. Les positions enregistrées ne sont jamais appliquées au kart. Aucun candidat n'est évalué en jeu.
