# Trio de fantômes — interface et classement

Validation locale du 15 décembre 2026, Godot 4.7.2. Ce lot suit le rapport distinct des comptes : `captures/compte/rapport.md`.

## Comportement livré

La Course classique propose une seule option globale « Fantômes · Aucun / Trio ». Le Speedrun affiche « Trio obligatoire » et interdit de le désactiver. Le raccourci Contre-la-montre crée également le trio dans son salon privé à une place humaine. Les trois fantômes sont en supplément des humains et des bots ordinaires : aucune place ni aucun bot ordinaire n'est ajouté par leur activation.

Les créations de Course envoient `fantomes` booléen ; le client n'envoie plus de choix individuel `bot_medaille` ni de drapeau `bot_or`. L'interface nomme Bronze, Argent et Or, indique leur présence hors quota et précise que la récompense du kart or reste liée à Or en 1000cc. La liste des salons mentionne les trois niveaux, avec le libellé complet disponible en infobulle. Les accès aux comptes, le pseudo verrouillé et le classement public sont conservés.

## Quinze repères réels du trio

Le classement 1000cc utilise les trois clés de `res://bots/temps_medailles.gd`, mesurées au premier départ avec le trio et un humain immobile en case 1. Le catalogue est fourni par le pilote ; l'interface ne calcule aucun chrono. La clé `or` prévaut également sur les anciens temps Or. Le module garde un repli sur l'ancien catalogue Or si la nouvelle clé est absente, et affiche « En attente » pour une référence non fournie plutôt qu'une durée inventée.

| Circuit | Or | Argent | Bronze |
| --- | ---: | ---: | ---: |
| GooGoo | 00:20.925 | 00:25.692 | 00:32.849 |
| Maison de Hmigo | 00:39.323 | 00:46.823 | 01:01.539 |
| Blocus 2 | 00:38.349 | 00:44.532 | 01:02.375 |
| Club Alpinus | 00:41.410 | 00:55.693 | 01:05.242 |
| Voie Lardon | 00:32.949 | 00:42.015 | 01:00.265 |

Ces temps sont affichés comme repères variables : le comportement du pont GooGoo peut faire varier une course. Ils ne créent aucun rang humain et ne changent aucun record. Le tableau conserve dix humains plus les trois références, avec couleurs et noms distincts. Les humains ex aequo restent avant le repère égal ; leurs rangs et leur ordre ne sont pas recalculés. L'écart personnel reste explicitement relatif à Or. Aucun repère n'est proposé en 300/500cc.

## Tests et captures

- `python3 outils/essai_fantomes_ui.py --captures captures/fantomes` : 34 407 contrôles, aucune erreur. Quatre créations HTTP locales vérifiées : Course sans trio, Course avec trio, Speedrun, puis raccourci privé ; `max` vaut respectivement 2/2/2/1, `bots` reste 0 partout et `fantomes` vaut false/true/true/true.
- Le même test vérifie les quinze valeurs exactes du catalogue de trio dans le véritable tableau avec dix humains. Captures des cinq circuits à 640×360 ; autres captures à 1152×648 et 844×390, navigation, couleurs, absence de chevauchement et boutons visibles.
- Régression des références : 38 cas et 131 028 contrôles, aucune erreur. Inclut ex aequo, référence hors top 10, classement vide ou indisponible, noms longs, retour et changement de circuit/cylindrée.
- Navigation commune : 197 contrôles, aucune erreur. Le bouton du trio obligatoire est ignoré par la navigation en Speedrun, sans piège de focus.
- Suite des classements et raccourci privé : 19 778 contrôles, aucune erreur ; le POST du salon à une place exige désormais `fantomes: true` et zéro bot ordinaire.
- Véritable export Web compilé dans une copie temporaire, avec le catalogue du trio. Parcours des comptes et des classements vérifié dans le navigateur Orca à 844×390 ; les formulaires compensent la mise à l'échelle du canevas pour conserver leurs tailles lisibles et défilantes. Le clavier virtuel Web utilise `visualViewport` plutôt qu'une méthode Godot non implémentée sur ce backend.

Les journaux `tests-*.log` et les captures de ce dossier sont les preuves locales. Aucune connexion au service officiel, aucun déploiement, commit, push ni import global du dépôt partagé n'a été effectué. Les cinq imports et les éditions des autres agents ont été préservés.

## Limites

Les tests UI utilisent un annuaire HTTP jetable et des réponses de classement locales ; ils vérifient les données créées et le parcours, sans démarrer de serveur officiel. Le jeu et le pilote font l'objet des validations des agents responsables. Les temps sont des repères de trio, avec variation possible en partie ; ils ne sont pas une garantie de durée exacte. Aucun appareil mobile physique n'a été utilisé ; les captures mobiles sont des rendus de petites fenêtres et une émulation Web.

## Retouche du pied de classement

Le pied réserve maintenant 12 unités de marge intérieure sous l'écart au Bot or, soit environ 6,7 pixels rendus à 640×360. La légende, le record et l'écart ont été remontés sans déplacer ni supprimer les treize lignes du tableau et sans réduire la taille des caractères. En invité, le pied présente uniquement « Connectez-vous pour comparer votre chrono au Bot or », sans répéter qu'aucun record personnel n'est disponible.

Les captures `classement-trio-1152x648.png` et `chronos-reels-googoo-640x360.png` ont été régénérées. Les variantes connectées sont `classement-trio-1152x648-connecte.png` et `chronos-reels-googoo-640x360-connecte.png` ; les quatre rendus ont été inspectés visuellement. Les tests vérifient la marge minimale, la visibilité complète du pied, l'absence de chevauchement entre record et écart, et la conservation des dix humains et des trois repères pour les deux états du compte.

Validation de cette retouche : 42 302 contrôles du parcours trio et 131 028 contrôles de référence (38 cas), aucune erreur. Les journaux `tests-ui.log` et `tests-reference.log` ont été remplacés par ces dernières exécutions. Le sélecteur de progression utilisé par les tests distingue désormais « Bot or battu : » de la phrase d'écart « Bot or battu de », pour mesurer le bon libellé.
