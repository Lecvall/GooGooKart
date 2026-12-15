# Intégration du trio de fantômes — 15 décembre 2026

Le contrat final demandé remplace le choix exclusif initial : la Course classique
offre les trois fantômes ensemble ou aucun, et le Speedrun impose toujours le trio,
y compris dans le salon privé à une place et après une relance par R.

## Contrat annuaire et jeu

- `POST /api/salons` accepte `fantomes: bool`, publié également dans les salons.
  Le Speedrun force cette valeur à `true`, même si la requête contient `false`.
- Les anciens champs publics `bot_or: true` et `bot_medaille: "or"`, `"argent"`
  ou `"bronze"` activent le trio. Un `fantomes` explicite prime sur les anciens
  champs en Course classique. `bot_or` et `bot_medaille` restent renvoyés pour les
  anciens clients ; un trio actif contient Or et renvoie donc `true` et `"or"`.
- L'annuaire lance `--fantomes`, sans augmenter `--bots`. `--bot-or` active aussi
  le trio. `--bot-medaille` conserve un chemin individuel pour les bancs isolés,
  hors Speedrun ; le Speedrun force toujours les trois fantômes.
- `Partie.ids_bots_medailles` associe chaque médaille à son identifiant négatif.
  `id_bot_or` désigne exclusivement Or ; `est_fantome(id)` identifie les trois.

## Comportement livré

Les fantômes partagent la case de référence 0 sans consommer une place humaine,
un bot ordinaire, une couleur de grille ou un pilote réservé. Les effectifs publics,
le remplissage, la limite du salon et les commandes administrateur comptent les
participants ordinaires. Le trio seul ne déclenche aucun départ ; le solo en Course
peut démarrer avec son unique humain. Après le départ des humains, un salon attendant
son créateur retourne à l'attente et conserve son trio et ses bots ordinaires.

Les apparitions transmettent la médaille à tous les pairs avant le rendu et fixent
`KartRig.medaille` et le pilote Argent/Bronze avant leur entrée dans l'arbre. Les
étiquettes sont décalées en hauteur. Les véritables noms et les couleurs Or, Argent
et Bronze restent distincts dans le HUD, les résultats et les données de course.
L'opacité et les textures relèvent de l'agent chargé des karts.

Les trois conservent le calque fantôme et le masque du décor, traversent les karts
et projectiles, restent exclus des objets, pouvoirs et cibles d'aspiration. Ils ne
déclenchent pas le délai de clôture des humains. Ils ne prolongent pas la course des
participants ordinaires, et le Speedrun termine lorsque les humains ont terminé.
Les bancs sans humain continuent à mesurer tous les fantômes.

La relance réutilise les mêmes identifiants, remet les chronos et les karts sur la
grille, et conserve le trio. Une recréation de fantôme réplique son nouvel identifiant
sans modifier les deux autres, retire l'ancien de la liste des pilotes et annule le
défi Or si son rival Or a été remplacé. Seul un défi complet contre Or à 1000cc peut
enregistrer une victoire Or ; Argent et Bronze ne peuvent pas déverrouiller le kart.
Les sauvegardes de chronos restent réservées aux humains authentifiés.

## Vérifications locales

Tous les essais utilisent Godot 4.7.2, des bases SQLite et profils jetables et des
connexions locales. Aucun import global, commit, push ou déploiement n'a été exécuté.
Les changements parallèles et les fichiers `.import` préexistants ont été conservés.

- `python3 -m unittest salons.test_lobby salons.test_fantomes salons.test_comptes salons.test_compte_navigateur -q` : 33 tests, OK, un ignoré.
- `python3 outils/essai_fantomes_reseau.py` : dix configurations, Course et Speedrun
  sur les cinq circuits. L'API HTTP réelle construit les arguments de production,
  lance un vrai Godot local et connecte de vrais pairs WebSocket. Vérifications des
  quotas, du statut, de l'arrivée tardive, des identités, des couleurs, de la réception
  des positions, de l'autorité serveur, des collisions, projectiles, immunités,
  relances, résultats identiques, départs humains, remplissage et recréations.
  Le test vérifie aussi la progression Or vide après victoire sur Argent et Bronze,
  avec leurs temps réellement validés, en restant derrière Or.
- `python3 outils/essai_compte_reseau.py` : comptes réels HTTP/WebSocket, invité,
  nom canonique, ticket unique, expiration, révocation, confidentialité, kart Or et
  relance, en Speedrun et défi Or.
- `python3 outils/essai_speedrun.py --or` : cinq défis complets, déverrouillage du
  kart Or au cinquième, puis rendu et résultats identiques sur deux clients.
- `python3 outils/essai_speedrun.py` : Speedrun connecté et invité sur cinq circuits,
  sauvegardes humaines, exclusions des bots et déconnexions, accès privé.
- `python3 outils/essai_redemarrage_speedrun.py` : R, menu pause, répétitions,
  résultats HTTP anciens écartés, référence personnelle, refus de relance avec deux
  humains ; Course ordinaire et Bataille préservées.
- `python3 outils/essai_reseau.py` et `python3 outils/essai_course.py`, sur ports
  réservés localement : régressions Bataille et Course sans fantômes, objets,
  chronos, grille immobile, départ, résultats, délai d'arrivée et relance.
- `git diff --check` : OK.

Journaux : `captures/fantomes-reseau/`. Les mesures physiques des trois pilotes et
les captures visuelles sont réalisées séparément par les agents pilotage et rendu ;
ces campagnes ne sont pas dupliquées ici.
