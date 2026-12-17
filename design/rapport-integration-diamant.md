# Intégration Diamant — 17 décembre 2026

Le quatrième fantôme est branché dans la partie, la réplication, le serveur de salons et le HUD de revue. Les fichiers de pilotage et de livrée appartiennent aux autres workers. Aucun commit, déploiement ou score de production n'a été effectué.

## Contrats

- `Fantomes.MEDAILLES = ["or", "argent", "bronze", "diamant"]` : les trois IDs initiaux restent `-1`, `-2`, `-3`, Diamant prend `-4`. Une recréation reçoit normalement un nouvel ID négatif.
- Diamant utilise Carbo, la couleur cristal `#52efff`, `KartRig.medaille = "diamant"` et `preload("res://bots/diamant.gd").new()` sans argument. Aucune propriété du pilote Diamant n'est imposée par la partie, hormis le contrat KartInput.
- Quatre fantômes simultanés sous `--fantomes`, communs en case 0, hors quotas humains/bots et réservation des pilotes uniques. Course optionnelle, Speedrun imposé. Le chemin CLI individuel reste réservé aux bancs existants ; aucun sélecteur n'a été ajouté.
- Le protocole conserve `bot_or` uniquement pour Or et porte Diamant par `bot_medaille`. L'ancienne option HTTP `bot_medaille=diamant` active le groupe complet ; un `fantomes=false` explicite prime hors Speedrun.
- Diamant conserve les immunités existantes : collisions entre karts ignorées, projectiles traversants, absence de ciblage, d'arme et de rattrapage. Seul le décor reste collisionnable.
- Le bonus de dérapage violet de Diamant suit la règle humaine normale (+3, plafond 100, autorité requise). Or, Argent et Bronze gardent leur exclusion ; le klaxon reste inchangé. Extension `aura_kart.gd` explicitement demandée par le coordinateur.

## Pont et départs

La progression de Diamant est exclue du `tour_en_tete` envoyé à la variante GooGoo. Sa présence sur le bois ne retarde ni fermeture ni fonte ; les trois anciens et les humains conservent leurs contributions historiques. Le test vérifie Diamant seul au tour 3, Diamant seul occupant le pont, puis Or dans la même position. Il vérifie également la remise à zéro du pont lors des trois relances successives de chaque scénario GooGoo.

Le tri final de deux fantômes à progression strictement égale utilisait leurs IDs négatifs et plaçait Bronze avant Argent avant Or au départ. Le départage visuel devient Diamant, Or, Argent, Bronze ; les temps, les portes et les distances restent les critères prioritaires. Cela corrige l'inversion d'affichage à égalité, sans prétendre corriger une inversion réelle de performances : celle-ci relève des pilotes et de leurs traces.

## Vérifications locales

Godot `4.7.2.stable.official.ed1daf0bf`, copies temporaires `/tmp/ggk-integration-diamant*`, imports exclusivement dans ces copies et profils XDG isolés. SQLite, secrets, sessions et annuaire HTTP jetables sur `127.0.0.1`. Les cinq `.import` locaux ont été préservés.

| Vérification | Résultat |
| --- | --- |
| HTTP fantômes, salons et comptes | 34 tests passés ; sous-cas Diamant ajoutés et quatre tests fantômes repassés après extension |
| WebSocket réel avec pilote Diamant | 32 scénarios passés : cinq circuits × Course/Speedrun × deux répétitions à 1000 cc (20), GooGoo/Hmigo × deux modes × deux répétitions à 300 cc (8), mêmes circuits et modes à 500 cc (4) |
| Contenu de chaque scénario réseau | IDs, métadonnées, pilote, livrée déclarée, quota, état de tous les pairs, arrivée tardive, collisions réelles, projectile réel, trois relances, résultats répliqués, déconnexion/recréation, absence de déblocage en perdant contre Or |
| Déblocage Or | Cinq circuits gagnés contre Or alors que Diamant finit devant l'humain : progression puis déblocage corrects ; accès répliqué à deux clients, invité sans déblocage |
| Dérapage violet Jolt | 42 contrôles passés, dont Diamant +3 et Or/Argent/Bronze +0 |
| Relances existantes | Speedrun solo, raccourci R, menu, pause, résultat tardif, remappage, course ordinaire, bataille et RPC avec refus à deux humains : passés |
| Revue HUD | `essai_quatuor_revue.gd` passé : quatre caméras et couleurs, commandes du kart suivi, bilan après le quatrième, signal Revoir et vitesse rétablie |
| Record humain enregistré puis rejoué | 21 contrôles passés ; 420 échantillons, 11 764 octets, 15 688 caractères base64 ; étapes originales et rejouées identiques `[501,896,1255]` ; trace HTTP et passage sauvegardés identiques |
| Analyse GDScript des trois tests de revue menu | Passée ; tests adaptés aux quatre bots et au nom des lignes plutôt qu'à leur position variable |
| Diff et Python | `git diff --check` et compilation Python passés |

Journaux conservés dans `captures/diamant-integration/`. Les 32 scénarios utilisent de vraies connexions WebSocket entre des SceneMultiplayer séparés dans des SubViewport distincts d'un moteur Godot ; le service HTTP tourne dans un processus Python séparé. Les chronos des scénarios réseau sont injectés par le banc de portes pour vérifier les contrats de résultats et de sauvegarde : ce ne sont pas des mesures de performance du pilotage.

## Limites et suite de l'intégration

Les premiers essais ont utilisé un substitut Diamant uniquement en copie temporaire, puis les 32 scénarios principaux ont tous été repassés avec le vrai pilote disponible. Le test physique de dérapage et la suite des relances ont tourné dans la première copie ; les règles testées ne dépendent pas du pilote substitut. Le snapshot des pilotes réels figure dans `pilotes-snapshot.sha256` ; les autres workers ont continué à modifier leurs pilotes pendant cette validation.

Le banc de trace termine avec `TRACE RECORD OK` et les passages identiques, mais Godot avertit de 24 objets et huit ressources encore alloués à la fermeture de ce banc. Les autres journaux retenus ne contiennent pas d'erreur moteur.

Les essais de revue complets depuis les menus, les captures de tailles de fenêtres et la livrée visuelle restent à rejouer après les changements du worker UI, dont la référence Diamant était encore absente du snapshot utilisé. Le test HUD direct valide déjà le quatrième kart indépendamment de ce menu. La conformité des trajectoires Or/Argent/Bronze face à la barrière fermée et l'avance chronométrée de Diamant restent du périmètre des workers pilotage ; aucune physique globale n'a été modifiée ici.
