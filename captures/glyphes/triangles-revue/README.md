# Triangles de revue dans Chromium

| Caractère | Emplacement | Police réelle |
| --- | --- | --- |
| `▶` U+25B6 | Classements, rangs rejouables, « Revoir » et légende des repères dans [grille_depart.gd](../../../goo-goo-kart/ui/grille_depart.gd) | Texte |
| `▶` U+25B6 | Revue, bouton de pilote suivant, rang du pilote suivi et bouton de retour au sens avant dans [revue.gd](../../../goo-goo-kart/ui/hud/revue.gd) | Titre |
| `◀` U+25C0 | Revue, bouton de pilote précédent, bouton de marche arrière et indicateur du sens de lecture dans [revue.gd](../../../goo-goo-kart/ui/hud/revue.gd) | Titre |

Les deux triangles étaient absents des quatre chaînes embarquées. Chromium affichait les carrés de caractère manquant. Les chaînes de texte, de gras, de gras italique et de titre partagent déjà `Pictogrammes.ttf`. Le sous-ensemble embarque désormais les triangles de Noto Sans Symbols 2 Regular. Il fournit aussi les flèches directionnelles et le pique à Nunito, seule base qui en manquait. La licence SIL Open Font License et les sources sont dans [OFL-Noto.txt](../../../goo-goo-kart/ui/polices/OFL-Noto.txt).

## Comparaison

Exports Web locaux Godot 4.7.2, Chromium à 1 152 × 648, son coupé. Le classement emploie une réponse locale avec un record humain rejouable et les quatre repères de bots. La revue est ouverte depuis la ligne du Bot diamant sur Circuit GooGoo.

| Vue | Avant | Après |
| --- | --- | --- |
| Classements | [Avant](avant/classements.webp) | [Après](apres/classements.webp) |
| Revue | [Avant](avant/revue.webp) | [Après](apres/revue.webp) |

Les panneaux du [Circuit GooGoo](controles/jardin.webp) et de [Blocus 2](controles/campus.webp) ainsi que la frise du [Casino](controles/casino.webp) étaient déjà lisibles en Web. Ces étiquettes 3D héritent de la police de texte du thème projet, dont Liberation Sans contient les flèches et le pique. Le HUD du Vénérarbre utilise le gras italique, qui contient également les flèches. [Résolution de la police dans Godot 4.7.2](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/3d/label_3d.cpp#L747-L790)

L’inventaire relève 54 caractères non ASCII parmi les littéraux du projet. Il inclut les boutons de manette, les guillemets, le cadenas (U+1F512), les effets flottants et les libellés des nouveaux objets de Course. Les messages statiques des API de comptes et de salons sont couverts. Les pseudonymes saisis par les joueurs peuvent employer d’autres caractères Unicode et leur couverture dépend de l’alphabet saisi.

## Vérifications ciblées

- `uv run outils/verifier_glyphes.py` vérifie 145 caractères sur les quatre chaînes embarquées, secours déclarés compris.
- `godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_glyphes.gd` échoue avec la police de référence et réussit avec la police corrigée. Il vérifie le thème du HUD, la police des commandes de revue et les inscriptions 3D dans les scènes du jeu.
