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

## Capture native

L’accueil sous Linux montre le cadenas monochrome, la croix directionnelle
et le bouton de manette. [Accueil natif](natif/accueil.webp).
