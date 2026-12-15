# Référence Bot or dans le menu Classements

Modification locale du 15 décembre 2026, sans commit, push ni déploiement.

## Comportement

En **1000 cc uniquement**, le menu général Classements ajoute une ligne dorée
« Bot or », avec le temps total de course Speedrun depuis la première case.
Les cinq valeurs en millisecondes sont centralisées dans
[`ui/reference_bot_or.gd`](../../goo-goo-kart/ui/reference_bot_or.gd), avec un lien
vers leur source : [`bots/tas/LISEZMOI.md`](../../goo-goo-kart/bots/tas/LISEZMOI.md).
Pour actualiser les références, modifier uniquement `TEMPS_MS` dans ce fichier
et mettre à jour le jeu de données indépendant du lanceur de test.

| Circuit | Référence (ms) | Affichage |
| --- | ---: | --- |
| GooGoo | 20916 | 00:20.916 |
| Alpinus | 41415 | 00:41.415 |
| Blocus 2 | 38349 | 00:38.349 |
| Voie Lardon | 32949 | 00:32.949 |
| Maison de Hmigo | 39332 | 00:39.332 |

La référence est intercalée après tous les humains plus rapides ou à égalité,
avant les humains plus lents. Le tiret dans la colonne Rang et la légende
« sans rang humain » la distinguent des records. Les dix records humains,
leurs rangs, ex æquo et ordre reçus de l’API sont conservés sans mutation.
« Ex æquo » apparaît sur la référence si un temps humain égale exactement son
total en millisecondes ; dix humains strictement plus rapides produisent
« Hors top 10 ». Même une liste vide ou un annuaire indisponible conserve
la référence, avec un message explicite.

Une deuxième ligne discrète sous le record personnel indique l’avance,
le retard ou l’égalité avec le Bot or, et précise si le joueur est hors top 10.
Sans record personnel, aucun écart n’est inventé. Onze lignes tiennent dans
le tableau en 1000 cc grâce à un pas de 24 unités (29 pour l’en-tête), avec cellules à largeur
fixe et pseudos longs tronqués. Le code d’affichage 300/500 cc est inchangé.
La progression du défi, les boutons et le tableau de fin de course sont conservés.

## Captures Godot

PNG issus du vrai viewport de Godot 4.7.2, OpenGL/Mesa sous Xvfb.
Les réponses HTTP sont synthétiques et exclusivement locales ; le décor
animé peut varier. Chaque cas est rendu aux trois tailles ci-dessous.

| Cas | 1152×648 | 800×600 | 640×360 |
| --- | --- | --- | --- |
| Bot devant dix humains | [Capture](1152x648-premier.png) | [Capture](800x600-premier.png) | [Capture](640x360-premier.png) |
| Bot au milieu du top plein | [Capture](1152x648-milieu.png) | [Capture](800x600-milieu.png) | [Capture](640x360-milieu.png) |
| Bot entre les 9e et 10e humains | [Capture](1152x648-dixieme.png) | [Capture](800x600-dixieme.png) | [Capture](640x360-dixieme.png) |
| Bot après dix humains | [Capture](1152x648-dernier.png) | [Capture](800x600-dernier.png) | [Capture](640x360-dernier.png) |
| Trois humains ex æquo avec le bot | [Capture](1152x648-egalite.png) | [Capture](800x600-egalite.png) | [Capture](640x360-egalite.png) |
| Classement vide | [Capture](1152x648-vide.png) | [Capture](800x600-vide.png) | [Capture](640x360-vide.png) |
| Record personnel hors top | [Capture](1152x648-hors-top.png) | [Capture](800x600-hors-top.png) | [Capture](640x360-hors-top.png) |
| Pseudo de 24 caractères larges | [Capture](1152x648-noms-longs.png) | [Capture](800x600-noms-longs.png) | [Capture](640x360-noms-longs.png) |
| Annuaire HTTP 503 | [Capture](1152x648-indisponible.png) | [Capture](800x600-indisponible.png) | [Capture](640x360-indisponible.png) |
| 300 cc, sans référence | [Capture](1152x648-300cc.png) | [Capture](800x600-300cc.png) | [Capture](640x360-300cc.png) |
| 500 cc, sans référence | [Capture](1152x648-500cc.png) | [Capture](800x600-500cc.png) | [Capture](640x360-500cc.png) |

Les cinq références sont aussi contrôlées et capturées sur chaque circuit :
[GooGoo](circuit-googoo.png), [Alpinus](circuit-alpinus.png),
[Blocus 2](circuit-blocus_2.png), [Voie Lardon](circuit-voie_lardon.png),
[Maison de Hmigo](circuit-hmigo.png).

## Reproduction et validation

Depuis la racine du dépôt :

```sh
xvfb-run -a python3 outils/essai_reference_bot_or_ui.py --captures captures/classements-bot-or
xvfb-run -a python3 outils/essai_classements_ui.py
XDG_DATA_HOME=/tmp/ggk-bot-or-navigation godot --headless --audio-driver Dummy --path goo-goo-kart -s tests/essai_navigation_menu.gd
```

Résultats :

- **38 rendus et 99 422 contrôles, 0 erreur**, avec 88 lectures HTTP locales et
  aucune écriture : [journal dédié](tests-rendu.log).
- **18 cas existants et 19 289 contrôles, 0 erreur**, dont les tableaux de fin de
  course/Speedrun et le lancement rapide : [journal de régression](tests-regression.log).
- **196 contrôles de navigation, 0 erreur** : [journal de navigation](tests-navigation.log).
- Vérification visuelle des captures d’égalité en 640×360 et de référence après
  les dix humains en 1152×648 ; séparation des textes vérifiée automatiquement
  dans chaque capture.
- Import de l’éditeur Godot sans erreur de script, compilation du lanceur Python
  et `git diff --check` réussis ; diff des cinq `.import` identique à l’état initial.

Les seuls avertissements de rendu concernent XIM et VSync sous Xvfb.

Le lanceur dédié crée un profil temporaire et un annuaire HTTP local qui refuse
toute écriture. Les tests vérifient les cinq temps indépendamment de la constante
de production, l’insertion sans mutation, le nombre et l’ordre des humains,
les rangs ex æquo, les positions de référence, les messages d’égalité et d’écart,
les cellules sans collision, leur présence dans la fenêtre et la progression.
En 640×360, de vrais événements souris changent la classe 500→1000→300,
changent le circuit et son temps, ouvrent et valident le pseudo, reviennent à
l’accueil et rouvrent les Classements. Les tests existants couvrent également
la navigation clavier/manette et le bouton Contre-la-montre avec création d’un
salon simulé uniquement sur leur propre serveur HTTP local.

Les cinq fichiers `.import` déjà modifiés avant cette intervention sont préservés
à l’identique. Aucun code serveur, donnée de records, physique, bot ni progression
n’est modifié.
