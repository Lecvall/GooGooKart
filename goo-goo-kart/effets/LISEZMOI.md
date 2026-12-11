# Remplacer les effets de GooGooKart

Chaque ligne désigne une ou plusieurs scènes indépendantes dans ce dossier. Pour livrer un visuel, remplace le contenu du fichier `.tscn` sous le même chemin. Le script `effet_mvp.gd` assemble les formes provisoires et peut être détaché. Dans l’éditeur, laisse la racine à l’origine et règle l’échelle et l’orientation sur ses enfants.

| Effet | Scènes |
|---|---|
| Knacki froide | `knacki_projectile`, `knacki_explosion` |
| Eau gazeuse à prouts | `eau_gazeuse`. La caméra du propriétaire élargit déjà son champ au turbo. |
| Salve de pop-ups | `popup`, une scène par fenêtre répétée |
| Bouclier | `bouclier`, `bouclier_eclatement` |
| Mine glitch | `mine_glitch`, `mine_ecran` |
| Confiture de fraises | `confiture_fraises` pour le pot, `fraises_elastique` sur le kart ramené. `actualiser` y reçoit le kart `lanceur`. |
| Confiture de pommes | `confiture_pommes` pour le pot, `pommes_evanoui` au-dessus du kart et `pommes_ecran` chez la victime |
| Crâne FAAAH | `crane_faaah` au-dessus du kart pendant le saut. L’atterrissage réutilise `knacki_explosion` en violet (`couleur`). |
| Sauce Lawin | `sauce_lawin` : jet de flammes depuis la tête du pilote (`porteur`) et petit feu grognon au-dessus du kart ; `lawin_brulure` sur le kart en feu |
| Caca boudin | `caca_mortier` sur le kart au tir, `caca_boule` pour chaque boule (avec la cible au sol, qui reçoit le point de chute `destination`). L’impact réutilise `knacki_explosion` en marron. |
| GooGoo | `googoo_flaque`, `googoo_spirale` |
| Aléatoire | `aleatoire_tirage`, `aleatoire_hud` |
| Hmigo | `hmigo_bras`, `paralysie` |
| Rémy | `remy_projectile`, `remy_perche`. Le cartouche animé fait partie de la Grille de départ. |
| Margeniol | `margeniol_drone`, `margeniol_transfert` |
| Carbo-man | `carbo_glissade`, `paralysie` |
| Vinaigre Balzamik | `vinaigre_sbire`. Le jeu place le sbire interpolé et oriente son avant dans le sens du trajet. |
| DJ Alpinus | `dj_onde`, `dj_brouille` au-dessus du kart et `dj_brouille_ecran` chez la victime |
| Coup, K.-O. et réapparition | `kart_degats`, `kart_flash`, `kart_explosion`, `kart_reapparition` |

Le Caca boudin se charge en maintenant Objet (clavier, manette ou tactile), puis part au relâchement. `visee_caca.gd` dessine ses trois arcs et leurs cercles uniquement chez le tireur ; le serveur mesure le maintien sur 1,2 s et borne la portée entre 4 et 18 m. La trajectoire affichée et le vol utilisent `Formes.position_caca`.

Les mines et les flaques reçoivent du serveur la normale du sol et le rayon de leur empreinte. `pose_sol.gd` vérifie le passage derrière le kart, le relief et les bords ; une flaque peut rétrécir, une mine impossible à poser reste dans l'inventaire. `zone_sol.gd` projette les cercles des tirs, explosions et ondes sur le terrain, en coupant les parties sans sol.

DJ Alpinus frappe une seule fois à 18 m (20 dégâts et une petite poussée), puis impose 7 s de danse et de son. Toutes les 2 s, le serveur déclenche l'objet éventuellement tenu dans une direction aléatoire ; l'appui manuel reste bloqué pendant la danse.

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

## Modèles peints

Les scènes Knacki, Mine, Margeniol, Vinaigre, Hmigo, Eau gazeuse, Carbo et Flaque instancient leurs modèles depuis `assets/effets/`. Chaque GLB contient une surface peinte par couleurs de sommets. La scène du drone instancie quatre fois la même hélice, celle de Hmigo réutilise la même manche et le même gant des deux côtés. Le gant garde son volume à pleine extension.

Pour modifier un modèle, édite son profil ou ses détails dans `outils/blender/effets/modeliser.py`, puis régénère les GLB depuis la racine du dépôt.

```sh
nice -n 10 /snap/bin/blender -b --threads 4 --python outils/blender/effets/modeliser.py
nice -n 10 godot --headless --path goo-goo-kart --import
```

Le script d’animation cherche les enfants nommés dans chaque scène. Si tu gardes ce script, conserve ces noms et leurs pivots. Si tu fournis ta propre animation, conserve uniquement les points d’entrée de la scène documentés plus haut. La mine s’allume et se replie dans son repère local. La partie garde la maîtrise de sa visibilité.
