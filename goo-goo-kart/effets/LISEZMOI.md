# Remplacer les effets de GooGooKart

Chaque ligne désigne une ou plusieurs scènes indépendantes dans ce dossier. Pour livrer un visuel, remplace le contenu du fichier `.tscn` sous le même chemin. Le script `effet_mvp.gd` assemble les formes provisoires et peut être détaché. Dans l’éditeur, laisse la racine à l’origine et règle l’échelle et l’orientation sur ses enfants.

| Effet | Scènes |
|---|---|
| Knacki froide | `knacki_projectile`, `knacki_explosion` |
| Eau gazeuse à prouts | `eau_gazeuse`. La caméra du propriétaire élargit déjà son champ au turbo. |
| Salve de pop-ups | `popup`, une scène par fenêtre répétée |
| Bouclier | `bouclier`, `bouclier_eclatement` |
| Mine glitch | `mine_glitch`, `mine_ecran` |
| GooGoo | `googoo_flaque`, `googoo_spirale` |
| Aléatoire | `aleatoire_tirage`, `aleatoire_hud` |
| Hmigo | `hmigo_bras`, `paralysie` |
| Rémy | `remy_projectile`, `remy_perche`. Le cartouche animé fait partie de la Grille de départ. |
| Margeniol | `margeniol_drone`, `margeniol_transfert` |
| Carbo-man | `carbo_glissade`, `paralysie` |
| Vinaigre Balzamik | `vinaigre_sbire`. Le jeu place le sbire interpolé et oriente son avant dans le sens du trajet. |
| DJ Alpinus | `dj_onde`, `dj_brouille` au-dessus du kart et `dj_brouille_ecran` chez la victime |
| Coup, K.-O. et réapparition | `kart_degats`, `kart_flash`, `kart_explosion`, `kart_reapparition` |

## Scènes 3D

- Utilise une racine `Node3D`. Une scène statique fonctionne directement. Pour le kart, l’avant est sur −Z, le haut sur +Y et l’origine sur le sol. La Knacki est l’exception avec sa longueur sur +Y, que le jeu aligne sur le tir.
- `configurer(parametres: Dictionary)` est facultatif et appelé avant l’entrée dans l’arbre. Le MVP lit `couleur` si l’appelant la fournit. Tu peux aussi régler la palette dans les matériaux de la scène.
- `demarrer(parametres: Dictionary)` est facultatif et appelé une fois après `_ready()`. Prends `duree` en secondes et `rayon` en mètres. L’explosion reçoit le rayon réel des dégâts et `hauteur_onde`, la hauteur relative du sol. Le tirage reçoit l’identifiant du pouvoir dans `texte`, les dégâts reçoivent le chiffre à afficher et le transfert reçoit `destination` dans le repère du parent.
- `actualiser(parametres: Dictionary)` est facultatif et appelé à chaque pas de physique des effets attachés ou posés. Il reçoit `restant` en secondes et `longueur` en mètres pour chacun des bras de Hmigo. La partie place et oriente déjà la racine. Le drone peut aussi implémenter `salve()` pour chacune de ses rafales.
- Pour `dj_onde`, `rayon_onde` donne le rayon actuel de l’onde en mètres. Utilise-le pour placer le bord de l’onde et les notes à la même distance que son front de collision.
- Après un retrait ou à la fin de la durée d’un effet autonome, la partie appelle `fin()` si elle existe. La scène doit alors se libérer avec `queue_free()`, éventuellement après une animation courte. Sans cette méthode, la partie libère la scène directement.

## Scènes d’écran

`popup` et `aleatoire_hud` ont une racine `Control` et exposent `jouer(contenu: String, couleur: Color)`. Affiche la scène dans cette méthode et relance l’animation. Le HUD la place, la masque et la réutilise. Le HUD répartit les pop-ups sur tout l’écran, derrière les cartes. `popup` affiche les images de `memes/`, listées dans `MEMES` de `ecran_mvp.gd` : le HUD choisit l’image dans `image` et garde ses proportions. Réduis toute nouvelle image à 512 px en WebP. `mine_ecran` et `kart_flash` couvrent la vue via leurs ancres, sous la Grille de départ. Garde le filtre de souris sur Ignorer et la scène `kart_flash` sur une racine `ColorRect`.

`dj_brouille_ecran` a une racine `CanvasLayer`. La partie l’affiche et la masque chez le joueur brouillé.

## Son et préchauffage

Pour un son spatial local à un visuel, ajoute un `AudioStreamPlayer3D` au prefab et déclenche-le dans `demarrer()` ou `salve()`. Pour le son déclenché par un événement de partie, connecte `Pouvoirs.effet_declenche(type, joueur)`. Le signal annonce les effets de pouvoirs et les salves. La Knacki et le K.-O. s’affichent depuis `Combat.effet()` et `Combat.retour_degats()`. Le son peut aussi partir de leur scène respective.

`Pouvoirs.impact_sbire(position_impact)` indique où jouer un son de rebond ou de contact. `effet_declenche("brouille", joueur)` est émis chez la victime pour le son du brouillage.

Le préchauffage instancie les scènes dans une petite vue isolée et les rend avant leur première utilisation. Place un spécimen de chaque matériau, shader et émetteur dans une partie visible du prefab au démarrage ou expose-le dans `actualiser()`. Déclenche le son uniquement sur l’événement réel ou dans `demarrer()`, que le préchauffage n’appelle pas. Les émetteurs ajoutés ici utilisent `CPUParticles3D`. Les groupes de petites formes animées utilisent `MultiMesh`. Vérifie toute nouvelle scène sur le Web avec les commandes du [rapport](../../captures/effets/LISEZMOI.md).
