# Classements : chevauchement du texte du Bot or

Correction du 15 décembre 2026, sans commit ni push.

## Cause et correction

Le défaut est dans **le menu Classements**, pas dans la ligne dorée du tableau de fin de course. `classements()` ajoutait la progression à `(35, 478)` alors que `_entete()` plaçait déjà le cartouche du circuit à `(35, 479)`. Le chevauchement se produit après la réponse HTTP du défi, y compris sans victoire ou lorsque le service est indisponible.

Le nom du circuit et la progression occupent maintenant deux éléments d’un `VBoxContainer`, dans un `PanelContainer` reprenant le fond du thème. La hauteur suit le contenu, notamment la deuxième ligne « Kart or débloqué ! ». Le texte est centré, peut revenir à la ligne et reste sous le bouton de pseudo, au-dessus de la barre d’actions. La mise à l’échelle existante du menu est conservée.

Seuls l’appel dans `classements()` et le nouveau helper `_encart_progression_classement()` sont modifiés dans `goo-goo-kart/ui/grille_depart.gd`. Les changements parallèles déjà présents dans ce fichier (cylindrée et voix) sont préservés. Aucun changement de bot, de physique, de records ou de tableau de course/Speedrun.

## Captures réelles avant / après

Captures PNG directement issues du viewport de Godot 4.7.2, rendu OpenGL/Mesa sous Xvfb. Le décor animé peut varier entre les captures. Les dimensions indiquées sont celles des fichiers PNG.

| Taille et état | Avant | Après |
| --- | --- | --- |
| 1152×648, sans bot / aucune victoire / classement vide | [Avant](avant/1152x648-sans-or.png) | [Après](apres/1152x648-sans-or.png) |
| 1152×648, bot or / progression 2 sur 5 | [Avant](avant/1152x648-or.png) | [Après](apres/1152x648-or.png) |
| 1152×648, défi terminé / noms longs | [Avant](avant/1152x648-or-debloque-noms-longs.png) | [Après](apres/1152x648-or-debloque-noms-longs.png) |
| 1152×648, annuaire indisponible | [Avant](avant/1152x648-indisponible.png) | [Après](apres/1152x648-indisponible.png) |
| 800×600, sans bot / classement vide | [Avant](avant/800x600-sans-or.png) | [Après](apres/800x600-sans-or.png) |
| 800×600, bot or / progression partielle | [Avant](avant/800x600-or.png) | [Après](apres/800x600-or.png) |
| 800×600, défi terminé / noms longs | [Avant](avant/800x600-or-debloque-noms-longs.png) | [Après](apres/800x600-or-debloque-noms-longs.png) |
| 800×600, annuaire indisponible | [Avant](avant/800x600-indisponible.png) | [Après](apres/800x600-indisponible.png) |
| 640×360, sans bot / classement vide | [Avant](avant/640x360-sans-or.png) | [Après](apres/640x360-sans-or.png) |
| 640×360, bot or / progression partielle | [Avant](avant/640x360-or.png) | [Après](apres/640x360-or.png) |
| 640×360, défi terminé / noms longs | [Avant](avant/640x360-or-debloque-noms-longs.png) | [Après](apres/640x360-or-debloque-noms-longs.png) |
| 640×360, annuaire indisponible | [Avant](avant/640x360-indisponible.png) | [Après](apres/640x360-indisponible.png) |

Le chevauchement avec « La Voie Lardon » a été détecté dans les 12 cas avant correction. Après correction, aucun chevauchement entre textes ou avec les boutons, texte de progression complet, cartouche contenu dans la fenêtre et barre d’actions dégagée.

## Autres écrans contrôlés

Les tableaux suivants utilisent les vraies scènes et fonctions d’affichage, avec des résultats injectés uniquement dans le processus de test. Les autres modules du HUD sont masqués pour isoler ces tableaux ; la physique n’est pas exécutée. Ces captures ne représentent pas une course complète.

| Tableau | 1152×648 | 640×360 |
| --- | --- | --- |
| Fin de course sans bot or, pseudo long | [Capture](apres/fin-course-1152x648-sans-or.png) | [Capture](apres/fin-course-640x360-sans-or.png) |
| Fin de course avec bot or, pseudo long | [Capture](apres/fin-course-1152x648-or.png) | [Capture](apres/fin-course-640x360-or.png) |
| Fin de Speedrun, top 10 avec noms longs | [Capture](apres/fin-speedrun-1152x648-noms-longs.png) | [Capture](apres/fin-speedrun-640x360-noms-longs.png) |

Les cellules restent séparées et dans le tableau ; les noms longs sont tronqués comme prévu. La ligne du bot or conserve sa couleur dorée, les autres lignes leur couleur normale. Le message de progression responsable du bug n’est pas affiché dans ces tableaux.

## Vérifications et reproduction

Depuis la racine du dépôt :

```sh
xvfb-run -a python3 outils/essai_classements_ui.py --captures captures/classements-ui/apres

dossier_nav=$(mktemp -d)
XDG_DATA_HOME="$dossier_nav" godot --headless --audio-driver Dummy --path goo-goo-kart -s tests/essai_navigation_menu.gd
```

Le lanceur Python utilise exclusivement un serveur HTTP local et un profil utilisateur temporaire. Il ne consulte ni ne modifie les records réels. Les profils de test couvrent aucune victoire, progression partielle, déblocage complet, HTTP 503, top 10 et pseudo de 24 caractères larges (`W`), avec noms distants encore plus longs.

- **18 cas de rendu, 19 307 contrôles, 0 erreur**, dont vérifications de séparation, contenu, limites de fenêtre et captures : [journal du rendu](tests-rendu.log).
- **196 contrôles de navigation existants, 0 erreur** : [journal de navigation](tests-navigation.log).
- En petite fenêtre, événements souris réellement envoyés au viewport : sélection du circuit, passage de 300 à 500cc, ouverture et validation du pseudo, Retour, réouverture des Classements, puis Contre-la-montre.
- Navigation vers le bouton de pseudo vérifiée avec les actions de direction.
- Le clic Contre-la-montre émet la connexion attendue ; le serveur local vérifie le circuit, 500cc, Speedrun, zéro bot et bot or désactivé. Aucun serveur de jeu réel n’est créé.
- Compilation Python et `git diff --check` ciblé : réussis. Le seul avertissement du rendu est celui de VSync non disponible sous Xvfb.

Les captures `avant/` ont été prises avant la modification de l’interface avec l’option `--avant`. Cette option documente les collisions ; elle ne restaure pas l’ancien code.
