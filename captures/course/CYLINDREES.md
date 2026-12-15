# Cylindrées 300, 500 et 1000 cc

Vérifications locales du 15 décembre 2026 avec Godot 4.7.2, dans le dépôt partagé.
Aucun commit, push, déploiement ou import global n'a été exécuté.

## Comportement livré

- Menus Course, Speedrun et Classements : 300 par défaut, puis 500 et 1000 uniquement.
- 300 cc : facteur 2,0, vitesse standard 28 m/s, accélération 35 m/s². Même loi de
  réglage des freins, turbos, gravités et dérapages que les classes supérieures.
  Hauteur de saut conservée. Impacts de Margeniol à 32, 48 et 64 m.
- Facteurs 500 et 1000 inchangés : 2,5 et 3,5. Bataille garde sa ressource standard.
- Anciennes sélections 50/100/150/200/250 ou valeurs inconnues : repli à 300 dans
  le menu, les réglages, la CLI et le chargement de Course par RPC.
- L'annuaire crée Course et Speedrun en 300 si la valeur est omise ; les requêtes
  explicites pour une classe supprimée sont refusées, y compris les classements.
- Les anciens records SQLite restent conservés, sans reclassement en 300. Les
  records 500/1000 restent accessibles. `pilote.cfg` ne sauvegarde aucune cylindrée.

## Tests

| Vérification | Résultat |
| --- | --- |
| `python3 -m unittest salons.test_lobby` | 14 tests réussis, dont défaut Course/Speedrun, classes autorisées/refusées, conservation des anciens records et initialisation répétée de SQLite |
| `python3 outils/essai_options_cylindree.py` | 20 cas réussis : trois choix, absence d'option, cinq anciennes classes et valeur invalide, en Course et Speedrun ; contrôle du statut JSON |
| `tests/essai_reglages_cylindree.gd` | Réussi : défauts, normalisation, impacts, lois physiques, hauteur du saut, indépendance des ressources, raccordement des karts présents |
| `tests/essai_grille_depart.gd` | Réussi : cycle des trois classes Course, POST, affichage du salon et distances des pouvoirs |
| `tests/essai_navigation_menu.gd` | 196 contrôles, aucune erreur ; cycles Classements et Speedrun, défaut Speedrun à 300 |
| `python3 outils/essai_depart_course.py` | Six scénarios WebSocket réussis : 300/500/1000, défaut et ancien 150 ; classe, facteur et vitesse vérifiés sur chaque client |
| `python3 outils/essai_speedrun.py` | Réussi sur les cinq circuits en 300 par défaut avec vrai HTTP, SQLite temporaire et création rapide privée |
| `tests/essai_cylindrees.gd` | 15 parcours réussis : cinq circuits et trois classes ; aucune porte manquée ni replacement ; collision sol/mur vérifiée à 1000 |
| `git diff --check` | Réussi |

Godot a été lancé avec `--headless --audio-driver Dummy --path goo-goo-kart -s`.
Les parcours utilisent aussi `--fixed-fps 60`. Les tests de menus ont leur propre
`XDG_DATA_HOME`. Les tests WebSocket ont utilisé un port dédié avec `GOOGOO_PORT`.
Le test CLI instancie la Partie serveur avec ses vrais arguments et son statut,
puis la détruit proprement ; le test WebSocket vérifie séparément le serveur complet.

Temps simulés par tour du dernier parcours, graine 441 :

| Circuit | 300 cc | 500 cc | 1000 cc |
| --- | ---: | ---: | ---: |
| Maison de Hmigo | 37,85 s | 30,33 s | 21,77 s |
| Voie Lardon | 36,50 s | 29,33 s | 21,10 s |
| Blocus 2 | 37,72 s | 30,33 s | 21,98 s |
| GooGoo | 20,47 s | 16,48 s | 12,22 s |
| Club Alpinus | 114,97 s | 92,68 s | 66,87 s |

## Limites et interaction avec les travaux parallèles

Les contrôles sont headless et locaux : aucune vérification visuelle manuelle,
capture actualisée, mesure Web/export ou simulation de latence Internet.
Les anciens documents de mesures/captures historiques gardent leurs valeurs 150 cc.
Le facteur 300 a été vérifié en simulation, sans essai humain du ressenti de conduite.
Les temps ont été relevés pendant les modifications parallèles du dépôt et peuvent
changer avec leurs réglages finaux.

Les assertions d'`essai_positions.gd` et d'`essai_ultis_course.gd` donnent toutes
zéro erreur après adaptation des distances au 300. Leurs journaux signalent
cependant une erreur moteur dans le travail aura en cours :
`Resumed function 'installer()' after await, but class instance is gone`,
`modes/course/aura/circuits.gd:15`. Ces deux exécutions ne sont donc pas propres.
Aucun correctif d'aura n'a été ajouté dans cette tâche.

Les tests de réception, de sortie du pont et le banc Blocus ont seulement leur
liste de classes mise à jour ; ils n'ont pas été réexécutés ici. Aucune trace TAS
1000 n'a été régénérée, les facteurs 500/1000 n'ayant pas changé. L'annuaire et les
packs doivent être déployés ensemble pour appliquer le nouveau contrat de classes.
