# Atelier des huit pilotes

Depuis la racine du dépôt, ouvrir la [galerie](../../goo-goo-kart/tests/atelier_pilotes.tscn) avec Godot 4.7.2.

```sh
/home/tomda/.local/bin/godot --path goo-goo-kart res://tests/atelier_pilotes.tscn
```

Cliquer sur un portrait ou utiliser les flèches et Entrée. Dans un atelier, **Galerie** ou **Échap** ramène au dernier portrait sélectionné.

| Touche | Action |
| --- | --- |
| 1 | Afficher la T-pose de référence |
| 2 | Lancer la marche en boucle |
| 3 | Installer le pilote dans son kart |
| 4 / 5 | Braquer à gauche / à droite |
| S / K | Afficher les os / masquer le kart |
| Espace | Figer ou reprendre l’animation |
| Souris / molette / R | Faire pivoter la vue en glissant, zoomer ou recadrer |

Aléatoire dispose aussi de **V** pour alterner entre le visage pixelisé du jeu et la tête en relief du GLB.

## Ouvrir ou modifier un personnage

Chaque guide précise les particularités du modèle, la commande de réexport depuis la source enregistrée et les contrôles associés. Les chemins des ateliers sont relatifs à `res://tests/`.

| Pilote | Source Blender | Guide | Atelier Godot |
| --- | --- | --- | --- |
| GooGoo | [googoo.blend](googoo/googoo.blend) | [Modifier et exporter](googoo/README.md) | [atelier_googoo.tscn](../../goo-goo-kart/tests/atelier_googoo.tscn) |
| Aléatoire | [aleatoire.blend](aleatoire/aleatoire.blend) | [Modifier et exporter](aleatoire/README.md) | [atelier_aleatoire_rig.tscn](../../goo-goo-kart/tests/atelier_aleatoire_rig.tscn) |
| Hmigo | [hmigo.blend](hmigo/hmigo.blend) | [Modifier et exporter](hmigo/README.md) | [atelier_hmigo_rig.tscn](../../goo-goo-kart/tests/atelier_hmigo_rig.tscn) |
| Rémy Gerbe-bille | [remy.blend](remy/remy.blend) | [Modifier et exporter](remy/README.md) | [atelier_remy_rig.tscn](../../goo-goo-kart/tests/atelier_remy_rig.tscn) |
| Margeniol-Gardenwarfer II | [margeniol.blend](margeniol/margeniol.blend) | [Modifier et exporter](margeniol/README.md) | [atelier_margeniol_rig.tscn](../../goo-goo-kart/tests/atelier_margeniol_rig.tscn) |
| Vinaigre Balzamik | [vinaigre.blend](vinaigre/vinaigre.blend) | [Modifier et exporter](vinaigre/README.md) | [atelier_vinaigre_rig.tscn](../../goo-goo-kart/tests/atelier_vinaigre_rig.tscn) |
| Carbo-man | [carbo.blend](carbo/carbo.blend) | [Modifier et exporter](carbo/README.md) | [atelier_carbo_rig.tscn](../../goo-goo-kart/tests/atelier_carbo_rig.tscn) |
| DJ Alpinus | [dj_alpinus.blend](dj_alpinus/dj_alpinus.blend) | [Modifier et exporter](dj_alpinus/README.md) | [atelier_dj_alpinus_rig.tscn](../../goo-goo-kart/tests/atelier_dj_alpinus_rig.tscn) |

Par exemple, pour modifier Rémy puis actualiser le jeu, ouvrir le fichier avec la première commande, l’enregistrer et exécuter les deux suivantes.

```sh
/snap/bin/blender design/persos/remy/remy.blend
/snap/bin/blender -b -t 3 --python-exit-code 1 design/persos/remy/remy.blend -P outils/blender/remy/exporter_rig.py
flock /tmp/googookart-rigs-godot-import.lock /home/tomda/.local/bin/godot --headless --path goo-goo-kart --import
```

Les générateurs initiaux servent uniquement à reconstruire les sources d’origine. Pour conserver les retouches, utiliser les exporteurs indiqués dans les guides.

## Quels modèles sont utilisés en jeu ?

Les karts et les ateliers chargent les personnages avec armature, poids et quatre animations. GooGoo utilise `assets/pilotes/googoo/pilote.glb` et les sept autres pilotes `assets/pilotes/<id>/pilote_rig.glb`. La conduite et les deux virages répondent à KartRig. Le repère `Body/Driver/Head` commande le regard et la taille du casque. L’accueil montre toujours GooGoo et la sélection conserve ses portraits.

La marche en boucle sert à examiner les déformations dans l’atelier. En jeu, **Vénérarbre conserve son animation à pied indépendante** avec les corps rigides `marche.glb`, le fusil, la visée, les sauts et les réactions aux chocs. Le script [pilote_a_pied.gd](../../goo-goo-kart/effets/pilote_a_pied.gd) prélève les visages dans les copies `modele_<id>_rigide.tscn`, sauf celui de GooGoo qui reste procédural. Il reprend aussi le dessin d’Aléatoire et le bijou de DJ. Conserver ces copies et les anciens modèles pour ces usages et pour les pouvoirs.

[Captures et contrôles communs](../../captures/pilotes-rigs/validation.md)
