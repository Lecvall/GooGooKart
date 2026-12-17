# Pilotage physique du Grand Tirage

Les quatre ressources dédiées sont installées. Les six scénarios 300/500/1000, premier départ et relance, sont valides puis reproduits une seconde fois avec exactement les mêmes pas d'arrivée : ordre Diamant < Or < Argent < Bronze, 135 portes chacun, zéro replacement avant et après arrivée, commandes bornées, humain immobile et aucun rejeu de poses actif.

## Temps validés

Secondes de physique native à 60 Hz. Le banc accéléré ne fournit pas de chronos muraux homologués ; sa durée d'exécution n'est jamais utilisée comme temps de course.

| cc | Départ | Diamant | Or | Argent | Bronze |
|---|---|---:|---:|---:|---:|
| 300 | Initial | 67,267 | 76,483 | 86,483 | 121,200 |
| 300 | Relance | 67,267 | 76,950 | 86,417 | 121,133 |
| 500 | Initial | 54,033 | 61,550 | 69,033 | 96,883 |
| 500 | Relance | 54,033 | 61,483 | 68,967 | 96,817 |
| 1000 | Initial | 38,800 | 42,617 | 45,700 | 69,117 |
| 1000 | Relance | 38,800 | 43,883 | 45,650 | 69,067 |

Les écarts Diamant–Or vont de 9,216 à 9,683 s en 300 cc, de 7,450 à 7,517 s en 500 cc et de 3,817 à 5,083 s en 1000 cc. Le plus petit écart Or–Argent est 1,767 s en relance 1000. Aucun autre pilote n'est ralenti : Or 300/500, Argent et Bronze ont exactement leurs temps d'origine ; Or 1000 s'améliore de 58,050 à 42,617 s au départ initial.

## Référence avant guides

Les six références terminaient déjà sans replacement, mais Diamant était derrière Or à 300/500 et Or derrière Argent à 1000. Diamant initial faisait respectivement 97,683 / 79,083 / 56,350 s. Les données complètes sont dans mesures-origine.json.

La recherche exécute réellement direction, accélération, frein et drift sur le kart normal. Les secteurs et meilleurs préfixes sont sélectionnés localement à partir des passages physiques. Le champion Diamant 1000 provient de l'évaluation 102, après 120 évaluations au total ; 300 et 500 proviennent de l'évaluation 4 parmi 30 chacune, et Or 1000 de l'évaluation 9 parmi 18. Le palier violet normal de Diamant est utilisé sans changement du pilote ou de la physique.

Les tentatives lentes, incomplètes ou avec replacement sont rejetées. Les journaux de recherche sont conservés séparément ; leurs valeurs ne deviennent une mesure livrée qu'après la double matrice de quatuor.

## Ressources et chargement

- `bots/diamant_tas/aleatoire_300.res` — SHA-256 `e1ba30cc0933d1528c539533bc26046499ee1813fa60835ca298de8e7c2e0de6`.
- `bots/diamant_tas/aleatoire_500.res` — SHA-256 `5613245936033a6bea45bea1f212b02f2a736182f2107f692d36061195d4e324`.
- `bots/diamant_tas/aleatoire_1000.res` — SHA-256 `08250ff450140ace2d64b887a2b341fb0f498c5d429f6d82d80156148e47d021`.
- `bots/tas/aleatoire_1000.res` — SHA-256 `ca8bd0e916a0ab52a98f0d1ecc050f2cbeae28662e85953ebce07770b5a26ab4`.

Toutes utilisent res://bots/trace.gd, 135 indices de portes et 270 vecteurs sectoriels. Diamant charge trace_grille et trace à sa cylindrée ; Or charge son guide à 1000 seulement. Or 300/500, Argent et Bronze restent sans trace. guide et guide_humain de Diamant sont nuls : aucun guide géométrique supplémentaire n'est requis. Aucune variante _relance ou _file2 n'est nécessaire pour le départ commun validé.

Or 1000 ne reproduit pas exactement le premier départ après une relance : son guidage normal finit en 43,883 s au lieu de 42,617 s. Cet écart est stable dans les deux séries et la course reste valide, sans replacement et devant Argent. Diamant conserve exactement le même temps dans les deux états.

## Provenance et isolation

- Scène fixe res://modes/course/aleatoire/aleatoire.tscn, trois tours de 45 portes, grille commune case 0, un humain immobile et quatre fantômes.
- Godot 4.7.2, commandes natives avec nice -n 15, --audio-driver Dummy avant -- et --fantomes-physiques après --.
- Copie temporaire /tmp/ggk-aleatoire-pilotage-7b9a5e76c348/projet, imports et profils XDG isolés ; Compte.url_api local 127.0.0.1:1, annuaire configuré sur port 9 en partie solo.
- Un seul processus de mesure de ce travail à la fois, verrou /tmp/googookart-quatuor-mesure.lock.
- Fenêtre calme initiale 00:21:07–00:26:07 UTC respectée, puis créneau laissé au validateur Alpinus jusqu'à son signal de libération, sans suspension de processus.
- Aucun accès Pi, import partagé, score en production, commit, push ni déploiement.
- Aucun pilote partagé, moteur, table ou référence historique écrit par ce travail. L'amélioration Alpinus externe de diamant.gd a été copiée dans l'isolation avant validation ; elle ne concerne pas aleatoire.
- Les cinq .import locaux préexistants sont préservés. Le manifeste final distingue les changements de références réalisés par les autres chantiers.

Les manifestes donnent les SHA-256 des sources et ressources ; final/ et reproductibilite/ contiennent commandes exactes, pas, portes, états initiaux/relancés, ressources effectivement chargées et remises en piste avant/après arrivée. Les outils dédiés sont archivés dans outils/ ; leurs chemins temporaires sont intentionnellement explicites.

## Candidats pour la capture hybride

Pas physiques d'arrivée attendus au premier départ (convention du banc quatuor, D/O/A/B) :

- 300 cc : D/O/A/B = 4036/4589/5189/7272.
- 500 cc : D/O/A/B = 3242/3693/4142/5813.
- 1000 cc : D/O/A/B = 2328/2557/2742/4147.

Il reste au chantier capture de produire et homologuer les douze ressources de poses aleatoire_{cc}_{medaille}.res, puis de raccorder le lecteur hybride et le catalogue séparé. Les 48 historiques et GooGoo restent hors de ce périmètre. La scène et les scripts de physique doivent correspondre aux empreintes du manifeste ; un changement de tracé, de grille ou de physique demande une nouvelle capture.

Les positions incluses dans les quatre ressources livrées sont des repères de guidage et d'audit ; ce pilote ne pose jamais le kart dessus. Le lecteur de poses relève du chantier distinct. Aucun chrono mural réel ni comparaison humaine/Pi n'est revendiqué ici.

Transmission : les ressources et résultats ont été remis au coordinateur, qui a confirmé leur transmission au testeur relancé ctx_c2bb702b1517 et au nouveau chantier de capture ctx_bb53f3dac7fa. Ces deux validations restent des travaux séparés.
