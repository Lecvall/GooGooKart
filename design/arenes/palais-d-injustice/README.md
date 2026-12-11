# Palais d’injustice

Une arène de Bataille dans un tribunal de géants. Le juge est le Vénérarbre, et son marteau écrase le centre de la salle toutes les 20 secondes.

> **État : design validé, rien n’est construit dans le jeu.** La première étape à faire est la maquette grise (étape 1, plus bas). Rien de ce qui suit n’a encore été essayé dans Godot.

![Vue d’ensemble](heros.png)

Cette page se lit dans l’ordre pour découvrir l’arène. Pour la construire, aller à [Construire l’arène](#construire-larène) : tout ce qu’il faut y est, sans avoir suivi les échanges précédents.

## L’idée

- **Le thème :** un tribunal en acajou, marbre, tapis rouge et dorures, vu par des karts minuscules. Goofy et cartoon, comme le reste du jeu.
- **Le piège :** le marteau du juge s’abat sur le disque central, pile là où attend un cube. Il prévient 3 secondes avant, puis il tue.
- **La différence avec les autres arènes :** la salle est fermée. On n’y meurt ni de chute ni de noyade, le danger vient d’en haut.
- **Les gags :** le Vénérarbre à perruque, un jury de douze knackis à perruque, et le fil des éliminations qui affiche « Vinaigre s’est condamné tout seul ».

## Le plan

![Plan](plan.png)

96 × 78 m. Le nord est en haut, côté juge.

| Repère | Sens |
|---|---|
| Disque orange numéroté | Départ de kart (8) |
| Cube cyan | Cube bonus (6) |
| Arbre vert | Emplacement possible du Vénérarbre (3) |
| Bleu à chevrons | Rampe, les chevrons montent |
| Brun | Couvert qui arrête karts et tirs |
| Disque hachuré | Zone du marteau, 6 m de rayon |
| Pointillé jaune | Manche du marteau, au-dessus des têtes |
| Pointillé blanc | Bord sans garde-corps, d’où l’on saute |
| Ronds bruns à l’est | Jury, hors piste |

| Zone | À quoi elle sert |
|---|---|
| Disque du marteau | Le cube le plus tentant, au pire endroit |
| Estrade du juge, +3 m | Poste de tir. Deux rampes pour monter, un saut vers le disque pour descendre |
| Box du jury, +2 m | Couloir en hauteur qu’on traverse du nord au sud |
| Cage des accusés | On se voit à travers les barreaux, mais ni karts ni tirs ne passent. Trois sorties, donc jamais coincé |
| Bancs du public | Slalom et embuscades |
| Barre des témoins | Coupe la ligne de tir entre le tapis rouge et le disque |
| Tables et piles de livres | Couverts du centre |

## Le marteau

![Coupe nord-sud](coupe.svg)

| Moment du cycle | Ce qui se passe |
|---|---|
| 0 à 17 s | Marteau levé, visible de partout. Le cube est à prendre. |
| 17, 18 et 19 s | « Toc, toc, toc ». Un anneau rouge clignote autour du disque. |
| 20 s | Boum. Le marteau remonte ensuite en 2 s. |

| Distance au centre du disque | Dégâts |
|---|---|
| 0 à 3,5 m (sous la tête du marteau) | 100 PV : **mort d’un coup** |
| 3,5 à 6 m | De 100 à 0 PV, dégressif, avec une poussée vers l’extérieur |
| Plus de 6 m | Rien |

Le bouclier et la protection de réapparition annulent le coup. Huit coups par manche de 3 minutes, et aucun à la fin.

## L’ambiance

![Vue depuis un kart](poursuite.png)

| Élément | Choix |
|---|---|
| Couleurs | acajou `#8a4a26`, marbre `#efe0c2`, cramoisi `#b81f33`, or `#f2b632`, vert lampe de bureau `#1c7a5c` |
| Décor hors piste | juge, balance géante qui oscille, colonnes, vitraux, fronton « Palais d’injustice », ciel prune |
| Musique | marche baroque ratée : clavecin, basson pataud, timbales, et les « toc toc » du marteau en percussion |
| Bruitages | trois « toc » secs, puis un « boum » boisé |

Les images sont des vues de concept faites en dehors de Godot. Elles utilisent les vrais modèles du Vénérarbre, de la knacki et des pilotes. Dans `heros.png`, les karts sont grossis 2,4 fois.

## Ce qui est décidé, ce qui est libre

| Sujet | Décision |
|---|---|
| Le marteau tue d’un coup au centre | **Décidé** par Lecval |
| Nom, plan, zones, juge Vénérarbre, jury de knackis | Proposés puis repris sans objection |
| Rayons du marteau, 20 s de cycle, 3 s d’alerte | À régler en jouant |
| Positions exactes des couverts | À régler en jouant, en gardant 8 m entre les couverts |

Idée gardée pour plus tard : le juge crie « Coupable ! » dans une bulle au moment de l’impact.

---

## Construire l’arène

Cette partie s’adresse à la personne ou à l’agent qui code. Lire d’abord [Construire et vérifier une arène](../../../goo-goo-kart/arenes/LISEZMOI.md), qui fixe les règles communes, puis `arenes/mine/mine.gd`, l’arène la plus proche. Les chemins ci-dessous partent de `goo-goo-kart/`, sauf `outils/` et `captures/` qui sont à la racine du dépôt.

### Les cinq étapes

Les faire dans l’ordre. Chacune laisse un jeu qui marche.

| Étape | À faire | C’est fini quand |
|---|---|---|
| 1. Maquette grise | `arenes/tribunal/tribunal.tscn` en boîtes, avec les repères et métadonnées ci-dessous. Entrée `tribunal` dans `arenes/catalogue.gd`. Vignette provisoire `ui/vitrine/arenes/tribunal.webp` : la grille la charge pour chaque arène disponible | L’audit des arènes passe et une partie avec 4 bots se joue |
| 2. Marteau | `arenes/tribunal/tribunal.gd` (voir plus bas) | Il frappe au même moment chez deux clients, tue au centre, respecte le bouclier, et les bots s’écartent |
| 3. Habillage | `outils/blender/tribunal/modeliser.py`, couleurs aux sommets. Réutiliser `assets/decors/arbre_meme/arbre_meme.glb` pour le juge et `assets/effets/knacki/knacki.glb` en MultiMesh pour le jury | 60 000 triangles, 13 appels de dessin et 1,7 Mo au plus, comme les autres arènes |
| 4. Son | `outils/generer_musique_tribunal.py` sur le modèle de `generer_musique_mine.py`, clé `musique` dans le catalogue, bruitages dans `outils/generer_bruitages.py` | `ui/musique/tribunal.ogg` tourne en boucle (`loop=true` dans le `.import`) et figure dans `exclude_filter` de l’export Web |
| 5. Finitions | Vraie vignette (684 × 300), `tests/essai_tribunal.gd`, captures et `mesures.md` dans `captures/arenes/tribunal/`, banc web | Aucun intervalle de plus de 50 ms en jeu |

### Coordonnées

La source de vérité est [`sources/donnees.mjs`](sources/donnees.mjs). Repère de Godot : x est, y haut, z sud, en mètres, origine au centre.

| Volume | x | z | Hauteur |
|---|---|---|---|
| Sol | contour octogonal, voir les métadonnées | | 0 |
| Murs | tout le contour | | 4,2, épaisseur 1,2 vers l’extérieur |
| Estrade | −22 à 22 | −39 à −27 | 3 |
| Garde-corps de l’estrade | −22 à −8 et 8 à 22 | −28 à −27 | 1,1 au-dessus de l’estrade |
| Rampe ouest | −39 à −22, monte vers l’est | −39 à −29 | 0 à 3 (10°) |
| Rampe est | 22 à 39, monte vers l’ouest | −39 à −29 | 0 à 3 (10°) |
| Box du jury | 38 à 48 | −8 à 14 | 2 |
| Garde-corps du jury | 38 | −8 à −1 et 7 à 14 | 1 au-dessus du box |
| Rampe nord du jury | 38 à 48 | −20 à −8, monte vers le sud | 0 à 2 (9,5°) |
| Rampe sud du jury | 38 à 48 | 14 à 26, monte vers le nord | 0 à 2 (9,5°) |
| Grille de la cage | −36 | −10 à −2 et 6 à 14 | 4,5, une boîte pleine par morceau |
| Disque | centre 0, rayon 6 | centre −6 | affleurant, pas de relief |
| Barre des témoins | centre 0, demi-cercle de rayon 3,5 | centre 9, ouverte au nord | 1,7 |
| Bancs du nord | −27,5 à −11,5 et 11,5 à 26,5 | 14,9 à 17,1 | 1,6 |
| Bancs du sud | −24 à −8 et 12 à 30 | 25,9 à 28,1 | 1,6 |
| Tables | −21 à −18 et 18 à 21 | −7,5 à 0,5 | 1,6 |
| Piles de livres | −29,8 à −25,8 et 25,8 à 29,8 | −19,5 à −15,5 | 4 |
| Pivot du marteau | 24 | −42 | 8,5 |

Les rampes ont un garde-corps de chaque côté, épais d’au moins 0,50 m. Le marteau, son manche, le juge, le jury et la balance n’ont pas de collision.

| Repère | Positions (x, y du sol, z) | Groupe Godot |
|---|---|---|
| Départs 1 à 8 | (−15, 3, −33) (15, 3, −33) (31, 0, −9) (30, 0, 6) (28, 0, 34) (0, 0, 34) (−28, 0, 34) (−34, 0, −16) | `points_reapparition` |
| Rotation y des départs | −2,634 · 2,634 · 1,667 · 1,19 · 0,611 · 0 · −0,611 · −1,857 | face au disque |
| Cubes 1 à 6 | (0, 0, −6) (0, 3, −34) (43, 2, 3) (−42, 0, 2) (−18, 0, 21,5) (20, 0, 21,5) | `points_cubes` |
| Vénérarbre | (−38, 0, 28) (38, 0, 33) (2, 0, 23) | `emplacements_venerarbre` |

Les repères sont des `Marker3D`. Ajouter au y du sol 0,12 m pour les départs et les Vénérarbres, et 0,6 m pour les cubes, comme dans `mine.tscn`.

### Métadonnées à poser sur la racine

```ini
metadata/audit_contour = PackedVector2Array(-41, -39, 41, -39, 48, -32, 48, 32, 41, 39, -41, 39, -48, 32, -48, -32)
metadata/audit_circulation = {"traversee": PackedVector2Array(-42, 33, 42, 33), "couloir": Rect2(-38, 29, 76, 8), "rotation": Vector3(0, -9, 14)}
metadata/audit_rampes = [PackedVector3Array(-42, 0, -34, -19, 3, -34), PackedVector3Array(42, 0, -34, 19, 3, -34), PackedVector3Array(43, 0, -23, 43, 2, -5), PackedVector3Array(43, 0, 29, 43, 2, 11)]
```

Pas de `audit_chutes` ni de `audit_bords_ouverts` : la salle est fermée. `audit_lots` et `audit_exception` viennent à l’étape 3, avec les maillages.

### Comment coder le marteau

Le principe est celui des wagonnets de la Mine : tout se calcule à partir de `partie.fin_ms`, déjà synchronisé. Il n’y a **aucun message réseau à ajouter** pour l’animation.

1. Chaque machine calcule `restant = maxf(0, (partie.fin_ms - Time.get_ticks_msec()) * .001)` et, quand `partie.phase == "en_cours"`, place le marteau. L’impact a lieu quand `restant` passe sous un multiple de 20 (160, 140… 20), jamais à 0. L’alerte commence 3 s avant.
2. Seul le serveur (`partie.serveur`) inflige les dégâts, une fois par impact :

```gdscript
# Esquisse, jamais exécutée. « combat » est partie.get_node("Combat").
const DISQUE := Vector3(0, 0, -6)
const RAYON_MORT := 3.5
const RAYON := 6.0

func _frapper(combat: Node) -> void:
	combat.effet.rpc(DISQUE + Vector3.UP * .4) # explosion et son existants
	for kart: Kart in partie.get_node("Karts").get_children():
		var id := int(str(kart.name))
		var ecart := (kart.position - DISQUE).slide(Vector3.UP)
		var perte := roundi(100 * clampf((RAYON - ecart.length()) / (RAYON - RAYON_MORT), 0, 1))
		# vulnerable() consomme le bouclier : ne l'appeler que si le kart est touché.
		if perte > 0 and combat.pouvoirs.vulnerable(id):
			combat.blesser(id, id, perte, "condamné", ecart.normalized() * 6 + Vector3.UP * 4)
```

3. Passer `id` comme tireur **et** comme victime est voulu : personne ne gagne l’élimination, et le fil affiche « X s’est condamné tout seul ». Avec `0` comme tireur, le fil n’affiche rien.
4. Ne pas appeler `Combat.exploser()` : il ne tue qu’à moins de 1,5 m et son verbe est « knacké ».
5. Pour les bots, définir `contourner(depart, arrivee) -> Vector3`, que `bots/conduite.gd` appelle déjà si l’arène l’a (exemple dans `arenes/lac/lac.gd`). Pendant l’alerte, renvoyer un point à plus de 7 m du centre si le bot est sur le disque ou s’il y va. Le reste du temps, renvoyer `arrivee`.

Le manche va du pivot au disque, soit 43 m. Même baissé, il reste à environ 3 m au-dessus de l’estrade, donc au-dessus des karts qui s’y trouvent.

### Pièges connus

- **Lisibilité au sud.** Depuis le tapis rouge, la barre des témoins cache une partie du disque. Vérifier dès l’étape 2 que l’anneau rouge et les « toc » suffisent.
- **Disque plat.** L’audit de circulation refuse un sol à plus de 0,14 m. L’anneau et le cerclage doré doivent être peints ou affleurants.
- **Bots et estrade.** Ils visent le cube le plus proche en ligne droite et peuvent buter contre l’estrade pour atteindre le cube 2. Si cela arrive, les guider vers une rampe dans `contourner()`.
- **Bots et cage.** Même chose contre la grille, pour le cube 4.
- **Caméra.** Elle se cogne à tout ce qui est sur la couche 1. Ne pas donner de collision au décor au-dessus des murs.
- **Serveur sans fenêtre.** Protéger l’animation et les effets par `DisplayServer.get_name() != "headless"`, comme dans les autres arènes.
- **Web.** Reprendre `_prechauffer()` de la Mine pour éviter les saccades à l’arrivée.

### Vérifier

Depuis la racine du dépôt, avec Godot 4.7.2 (et Blender pour l’étape 3) :

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --headless --path goo-goo-kart --fixed-fps 60 -s res://tests/essai_arenes.gd -- tribunal
godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --arene tribunal --bots 4 --port 19980
godot --path goo-goo-kart -- --rejoindre ws://127.0.0.1:19980
```

## Modifier le design

Changer une valeur dans `sources/donnees.mjs`, puis lancer `sources/generer.sh`. Le script affiche les distances entre volumes et refait toutes les images. Il demande Node, npm, Python 3, Google Chrome et Internet. Les tableaux de cette page ne se mettent pas à jour tout seuls.

| Fichier | Rôle |
|---|---|
| `heros.png`, `poursuite.png` | Vues de concept |
| `plan.png`, `coupe.svg` | Plan et coupe |
| `sources/donnees.mjs` | **Toutes les positions**, à modifier en premier |
| `sources/verifier.mjs` | Mesure les passages entre les volumes |
| `sources/scene.mjs`, `scene.html` | Maquette three.js des vues de concept, pas du code de jeu |
| `sources/plan.mjs`, `coupe.mjs` | Dessin du plan et de la coupe |
| `sources/generer.sh`, `capture.mjs` | Régénère tout |
