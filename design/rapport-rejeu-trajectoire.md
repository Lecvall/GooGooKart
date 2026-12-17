# Rejouer la meilleure course : recommandation et essai ciblé

**Recommandation : conserver les pilotes physiques pour les quatre médailles dans
le jeu actuel ; réutiliser les trajectoires pour la revue et envisager des fantômes
visuels enregistrés comme une évolution distincte.** Le rejeu exact après relance
est faisable en imposant les poses à 60 Hz. Il contourne alors les collisions du
pont, dont l'état dépend aussi des humains : la fidélité à l'enregistrement ne
prouve plus la validité de la course présente.

## Mesure sur copie, GooGoo 1000 cc uniquement

Un seul Godot de mesure, Dummy, 60 pas physiques/s et exécution accélérée ; un humain
immobile et quatre fantômes natifs. Enregistrement de leurs vrais parcours physiques
et de leurs sept commandes à chaque pas, puis relances par
`course.demander_recommencer()`. Aucun temps réel de référence n'est mesuré ici.
**Aucune matrice finale, aucun accès Pi, aucun jeu partagé modifié, aucun score ou
temps publié.** Données : [mesures.json](etude-rejeu/mesures.json).

| Lecture | Résultat pour les quatre fantômes |
|---|---|
| Commandes 60 Hz, nouvelle partie au départ froid | 4 arrivées, mêmes passages et **0 m** d'écart : contrôle positif de l'enregistreur |
| Mêmes commandes 60 Hz après vraie relance | 0 arrivée à 6000 pas ; progression finale de 1 à 3 portes sur 27 ; écart maximal 166–174 m |
| Trajectoires au format humain actuel 20 Hz après relance | 4 arrivées ; positions exactes aux échantillons, interpolation approximative entre eux ; fin décalée de 0 à 2 pas |
| Poses complètes 60 Hz après relance, physique du fantôme désactivée | 4 arrivées, **0 m** d'écart positionnel à chaque pas et tous les passages identiques |
| Trajectoires 20 Hz, pont fermé et fondu dès le départ | Mêmes quatre arrivées malgré 162/143/84 pas d'Or/Argent/Bronze au-dessus du pont fondu et 4/4/2 traversées de barrières fermées |

Le départ neuf et la relance ont les mêmes positions et des vitesses nulles, mais
`is_on_floor()` passe de faux à vrai pour les quatre karts. La relance ne remet pas
à l'identique tous les contacts internes Jolt. Cette expérience démontre un échec
de cette bande de commandes sur ce départ posé, pas une impossibilité universelle
de rejeu des commandes. Elle est reproductible exactement sur départ froid, même
moteur et même scène ; elle ne prouve rien entre versions, machines ou plateformes.

Le format existant reconstruit les positions à 20 Hz, d'où les écarts suivants.
Un pas vaut 16,67 ms simulées ; ces nombres ne sont pas un catalogue de temps.

| Fantôme | Arrivée source, pas | Rejeu 20 Hz, pas | Écart positionnel maximal entre échantillons | Trace 20 Hz |
|---|---:|---:|---:|---:|
| Diamant | 1222 | 1224 (+2) | 0.947 m | 11456 o |
| Or | 1415 | 1416 (+1) | 0.650 m | 13248 o |
| Argent | 1559 | 1560 (+1) | 0.852 m | 14592 o |
| Bronze | 1971 | 1971 (+0) | 0.221 m | 18428 o |

L'erreur RMS à 20 Hz est de 2,3 à 6,3 cm ; les maxima proches de l'arrivée reflètent
notamment l'échantillon terminal ajouté hors du pas régulier. Les angles n'ont pas
fait l'objet d'une métrique d'erreur indépendante ; le contrôle à 60 Hz impose le
Transform3D source complet. Les commandes visibles restent celles du flux 20 Hz,
avec quantification et perte des variations entre échantillons, même lorsque la pose
est exacte : elles ne constituent pas une bande d'inputs fidèle à 60 Hz.

## Ce qui existe et ce qu'il faudrait préserver

- **Replays humains.** `modes/course/trace_course.gd` enregistre 28 octets tous les
  trois pas : position float32, quaternion int16, direction/gaz/frein quantifiés,
  dérive, appui, sol, turbo, aura, figure et replacement. Le temps est implicite
  (`n × 3 / 60`), sans horodatage mural par échantillon ni état du pont. La revue
  désactive la physique, applique les poses et conserve le temps officiel dans son
  HUD. Le journal existant de Camille valide déjà trois passages identiques ; ce
  kart humain était conduit par un bot dans ce test. Aucun record personnel d'un
  joueur n'a été récupéré pour cette étude.
- **Fantômes actuels.** Or et Diamant emploient des commandes/points à 60 Hz et du
  recalage par secteur ; Argent/Bronze pilotent sans trace. `bots/trace.gd` n'est pas
  le format de revue : points, volant float64, boutons, portes, réglages par secteur,
  sans les poses/états complets du kart. Copier les seuls inputs 20 Hz du replay
  humain ne remplace donc pas ces pilotes.
- **Pont dynamique.** Les humains et Or/Argent/Bronze contribuent à sa progression
  et à son occupation ; Diamant est exclu de ces décisions. Un humain plus rapide,
  une entrée tardive ou un pont déjà fermé rendent une trajectoire enregistrée
  incompatible. Imposer les poses la fait traverser le décor ; imposer aussi la
  chronologie du pont changerait le monde des humains. Le saut physique autorisé
  pour Diamant ne rend pas les traversées d'Or/Argent/Bronze acceptables.
- **Portes et chronos.** Conserver la mesure serveur de toutes les portes, des tours
  et du chrono monotone de la course actuelle. Le 20 Hz testé décale certaines
  arrivées de 16,7 à 33,3 ms ; le temps affiché du record en revue masque ce décalage
  par son temps officiel enregistré. Il ne faut pas attribuer directement ce temps
  à un fantôme engagé dans une nouvelle course. Une source approuvée devrait porter
  circuit/révision, cylindrée, grille, état de départ, pas physique et version de
  format ; les replays humains actuels ne décrivent pas tout cet environnement.
- **Déblocage Or.** Le serveur compare les arrivées du véritable ID Or en 1000 cc,
  refuse les égalités, exige une identité autorisée et une victoire sur chacun des
  cinq circuits. La revue désactive ce défi. Des fantômes enregistrés devraient
  garder leurs identités, la vraie inscription et la validation serveur ; changer
  automatiquement Or pour le dernier meilleur record humain changerait la difficulté
  du déblocage. Une même meilleure course ne définit pas quatre niveaux ordonnés :
  il faut quatre références approuvées et versionnées par configuration.
- **Réseau et HUD.** La synchronisation actuelle diffuse pose, vitesse, état visuel,
  génération et horodatage à 20–60 Hz selon la vitesse. Poser les fantômes sur le
  serveur pourrait conserver cette voie et l'interpolation des clients ; cela ne
  supprimerait pas ce trafic. Un rejeu local sur les clients demanderait un nouveau
  contrat de distribution, empreinte, horloge commune, relance et arrivée tardive.
  Les commandes complètes du HUD de revue ne sont pas toutes répliquées dans le
  synchroniseur réseau actuel. Aucun essai réseau de cette variante n'a été fait.

## Coût et limites

Les quatre traces mesurées font **57 724 octets bruts** pour cette course GooGoo,
soit **560 o/s par fantôme** à 20 Hz, en-tête exclu ; environ **2,24 ko/s** pour quatre.
Au maximum actuel de dix minutes : **336 004 octets par trace**, environ 1,34 Mo pour
quatre ; le base64 ajoute environ un tiers. Un format de même taille à 60 Hz
triplerait le stockage. Un catalogue de cinq circuits × trois cylindrées × quatre
médailles compte 60 traces, à versionner plutôt qu'à lier au record humain public
qui peut être remplacé ou absent.

Sur cette machine de développement, la pose à 20 Hz interpolée dans la boucle à
60 Hz coûte environ **10,8 µs par kart et par appel**, contre **9,4 µs** pour le
calcul Or et **29–32 µs** pour les autres pilotes de cet instantané. Le contrôle par
Transform3D complet à 60 Hz coûte environ **12,2 µs** par kart dans ce banc. Ces chiffres
incluent l'instrumentation locale et varient avec la charge ; ils ne sont **pas des
mesures Pi** ni du coût total d'un salon. Désactiver la physique des quatre fantômes
pourrait économiser des collisions/rayons, mais portes, pont, humains et réplication
restent actifs. Aucun gain global CPU/RAM ou nombre de salons n'est établi ici.

Périmètre : un circuit, une cylindrée, départ froid, relances et perturbation volontaire
du pont, Jolt/Godot `4.7.2.stable.official.ed1daf0bf`. Diamant SHA256
`3a33dd0fba5f35e60314fde5ee01c66564df6f917a80cbd70161224a7dc521e9`, Or
`ce76a893f0d40c2597a9be9dc76dd7019975e69dec58375def9ad5b30fcb5203`, Argent/Bronze
`4365ab91c14a263f683ad9ccf23f7381ffdad4b37060432201f73cbcc6906bc2`.
Ce sont les fichiers de la copie de cette étude, pas une promesse sur les pilotes
qui continuent d'évoluer. Des ressources/objets restent signalés à la fermeture de
ce banc jetable ; aucun SCRIPT ERROR pendant les mesures, mais ce prototype n'est
pas qualifié comme banc de performance mémoire.

Preuves : [manifeste](etude-rejeu/manifeste.json), [commande](etude-rejeu/commande.json),
[script du prototype](etude-rejeu/experience.gd.txt), [journal](etude-rejeu/experience.log).
Copie et traces binaires conservées dans `/tmp/ggk-etude-rejeu/`. Pour rejouer
**dans cette copie uniquement**, avec profil isolé :

```sh
profil_rejeu=$(mktemp -d /tmp/ggk-rejeu-profil.XXXXXX)
env XDG_DATA_HOME="$profil_rejeu/data" XDG_CONFIG_HOME="$profil_rejeu/config" \
  XDG_CACHE_HOME="$profil_rejeu/cache" GOOGOO_PORT_ANNUAIRE=9 GOOGOO_SPEEDRUN= \
  GOOGOO_SECRET_CLIENT= GGK_EXPERIENCE_SORTIE=/tmp/ggk-etude-rejeu \
  nice -n 15 godot --headless --audio-driver Dummy \
  --path /tmp/ggk-etude-rejeu/projet --fixed-fps 10 \
  -s tests/experience_rejeu.gd -- --solo --mode course \
  --piste res://modes/course/googoo/googoo.tscn --cylindree 1000 \
  --fantomes --speedrun --bots 0 --balade 0 --joueurs-min 1
```
