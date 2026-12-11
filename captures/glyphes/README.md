# Glyphes du jeu

## Cause

Le tableau des scores et le HUD utilisaient directement Liberation Sans
gras ou gras italique, sans chaîne de secours. Les textes flottants des
pouvoirs et des dégâts, le symbole du cube et le dessin du tirage
utilisaient également des polices sans les secours du jeu. Les pseudos 3D
avaient leur propre Liberation Sans gras, également sans secours. Les
Contrôles sans thème local, dont le libellé de brouillage, dépendaient du
thème intégré à Godot.

Le cadenas `🔒` était déjà dans Pictogrammes et les boutons `Ⓐ Ⓑ Ⓧ Ⓨ` étaient
déjà dans Boutons. Ces deux fichiers étaient exportés. La configuration
d’import utilise des polices dynamiques et la liste de préchargement vide
permet la rastérisation à la demande. Les manques provenaient des chaînes
utilisées et de leur couverture.

## Correction

- Le thème projet fournit la police de texte à tous les Contrôles et
  couvre les variantes d’un RichTextLabel.
- Le Tab, les dessins du HUD (classement, fil d’éliminations, alertes), la
  description des pilotes, les fenêtres d’effet et les étiquettes 3D
  partagent les mêmes secours. Les textes en gras et en gras italique
  conservent leurs polices de base.
- Pictogrammes contient désormais `⌖ ◆ ◉ ★ ♨ ✦ ➤ ♪ ♫ ʳ ᵉ`. Les notes et
  les exposants existaient déjà dans certaines polices, mais pas dans la
  chaîne du titre. Le fichier passe de 2 880 à 4 424 octets.
- Les menus, la grille et les textes des effets conservent leurs chaînes
  de caractères d’origine, notamment le signe moins `−` des dégâts.

## Refaire les vérifications

- `uv run outils/verifier_glyphes.py` vérifie les littéraux des ressources
  et scripts contre chaque chaîne embarquée. L’inventaire inclut les
  descriptions des pilotes, objets, arènes et pouvoirs.
- `godot --headless --path goo-goo-kart -s res://tests/essai_glyphes.gd`
  vérifie les polices résolues par Godot, notamment le Tab, les variantes
  RichTextLabel et les Label3D.

L’inventaire passe pour 127 caractères sur quatre chaînes de polices. Le
test Godot reproduit les manques avec l’ancien projet et passe avec les
nouvelles ressources. Tous les scripts `tests/*.gd`, ainsi que les essais
Python réseau et partie, retournent zéro. Le message de nettoyage des
ressources à la fermeture de l’essai manette apparaît aussi sur la version
de référence.

## Capture native

L’accueil sous Linux montre le cadenas monochrome, la croix directionnelle
et le bouton de manette. [Accueil natif](natif/accueil.webp).

## Comparaison Chromium

Les deux exports Web de Godot 4.7.2 ont été chargés dans Chromium à
960 × 540. La référence est le commit `90a2ff3`. Les menus de l’accueil,
des serveurs et de création ont le même rendu dans les deux exports.
Les pseudonymes de vérification du Tab incluent `★` et `Ⓧ`, qui étaient
affichés sous forme de carrés.

| Vue | Avant | Après |
| --- | --- | --- |
| Accueil | [Avant](avant/accueil.webp) | [Après](apres/accueil.webp) |
| Serveurs | [Avant](avant/serveurs.webp) | [Après](apres/serveurs.webp) |
| Création | [Avant](avant/creation.webp) | [Après](apres/creation.webp) |
| HUD | [Avant](avant/hud.webp) | [Après](apres/hud.webp) |
| Grille de départ | [Avant](avant/grille-depart.webp) | [Après](apres/grille-depart.webp) |
| Tab | [Avant](avant/tab.webp) | [Après](apres/tab.webp) |
| Fil d’éliminations | [Avant](avant/fil-eliminations.webp) | [Après](apres/fil-eliminations.webp) |
| Fin de manche | [Avant](avant/scores.webp) | [Après](apres/scores.webp) |
| Dégâts, paralysie, brouillage et tirage | [Avant](avant/planche-effets.webp) | [Après](apres/planche-effets.webp) |

La planche utilise les scènes d’effets du jeu à un instant fixe et
présente les sept résultats du tirage. Le signe moins des dégâts était
déjà visible. Les étoiles, les notes et les icônes du tirage étaient
absentes ou rendues sous forme de carrés.
