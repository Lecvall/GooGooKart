# Objets et Googoo time en Bataille

Les cubes distribuent cinq objets de poids égal. Chaque kart porte un seul objet. Le Googoo time se déclenche avec F ou Y, est prêt au début de la manche et se recharge en 30 s. La flaque inverse la direction. Le pilote Aléatoire connaît son prochain pouvoir avant de le lancer. Les sbires et l’onde de choc font partie de ses tirages.

Le serveur conserve les PV, les recharges, les pièges, les contacts, les porteurs du drone et les ordres. Le client propriétaire applique le turbo, la poussée et les contraintes de conduite. Les autres clients voient les effets en 3D. Une arrivée en cours de manche reçoit les effets présents et leur durée restante.

Vinaigre lance quatre sbires à 14 m/s pendant 6 s. Chaque sbire inflige 15 PV et une impulsion de 3 à sa cible en Bataille, avec 1 s entre deux contacts sur le même kart. En Course, le contact réduit la vitesse maximale à 55 % pendant 1 s. Le serveur publie les positions à 10 Hz. Le bot lance les sbires dès que deux adversaires roulent.

L’onde de DJ atteint 14 m en 0,6 s et brouille pendant 6 s. Le serveur bloque le tir manuel et tire dans un sens aléatoire après 0,5 à 4 s, à partir de l’impact ou du ramassage. Si la victime ramasse un objet moins de 0,5 s avant la fin de l’effet, elle le garde. Le bot active l’onde à moins de 12 m d’un adversaire.

Le signal `impact_sbire(position_impact)` permet de jouer un son spatial au rebond ou au contact. Chez la victime, `effet_declenche("brouille", id)` permet de jouer le son de l’onde. Aucun fichier audio n’est requis.

Les valeurs de jeu sont dans [pouvoirs.gd](../../goo-goo-kart/partie/pouvoirs.gd), les poids des cubes et les paramètres de la Knacki dans [combat.gd](../../goo-goo-kart/partie/combat.gd). Les placeholders et le préchauffage Web se trouvent dans [formes_pouvoirs.gd](../../goo-goo-kart/partie/formes_pouvoirs.gd). Le HUD affiche l’arme, le pouvoir, sa disponibilité et les ordres forcés. Les réglages par pouvoir figurent dans [MVP.md](../../MVP.md).

## Captures Xvfb

| Objet ou pouvoir | Capture en jeu |
|---|---|
| Eau gazeuse | [Nuage derrière le kart](boost.png) |
| Pop-ups | [Rectangles sur l’écran de B](popups.png) |
| Bouclier | [Bulle du lanceur](bouclier.png) |
| Mine glitch | [Mine vue de près par B](mine.png) et [écran de B après impact](ecran_pixelise.png) |
| GooGoo | [Flaque au sol](flaque.png) |
| Hmigo | [Bras étendus et indicateur sur B](bras.png) |
| Rémy | [Ordre sur l’écran de la victime](ordres_remy.png) |
| Margeniol | [Drone sur son porteur](drone.png) |
| Carbo-man | [Forme de ventre-glisse](carbo.png) |
| Vinaigre Balzamik | [Les quatre sbires](vinaigre.png) |
| DJ Alpinus | [Brouillage sur l’écran de B](dj_alpinus.png) |

Les essais de capture emploient une caméra de trois quarts pour les effets 3D et la caméra du joueur pour les effets d’écran.

## Reproduire les essais

Depuis la racine, avec Godot 4.7.2 et Python 3. La variable de port permet de laisser tourner un autre serveur sur 9080.

```sh
export GOOGOO_PORT=19154
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --headless --audio-driver Dummy --path goo-goo-kart --quit-after 300
python3 outils/essai_bonus.py
xvfb-run -a python3 outils/essai_bonus.py --captures captures/bonus
for cas in reseau combat cubes partie; do python3 outils/essai_$cas.py || break; done
for cas in kart degats; do
  godot --headless --audio-driver Dummy --path goo-goo-kart --script res://tests/essai_$cas.gd
done
```

Le serveur peut forcer le contenu du cube avec `--arme "Mine glitch"`. Le client accepte `--pilote 0` à `--pilote 7`. Les positions, la collecte et les activations automatiques sont reproductibles avec `python3 outils/essai_bonus.py --cas mine`. Les scénarios lancent une partie WebSocket avec deux ou trois clients.

## Sorties de vérification

Import puis démarrage headless de 300 images avec le pilote audio Dummy, sans erreur de script ni erreur d’analyse. Sortie des essais de bonus et de pouvoir sur le serveur et ses clients :

```text
boost (2 clients) · Effet boost sur A / PV B 70
popups (2 clients) · Effet popups sur B
bouclier (2 clients) · Effet bouclier sur A / Fin du bouclier
mine (2 clients) · Effet mine sur A / Effet ecran_pixelise sur B / PV B 75
flaque (2 clients) · Effet flaque sur A / Effet commandes_folles sur B
aleatoire (2 clients) · Tirage annoncé / Pouvoir activé
bras (2 clients) · Effet bras sur A / Effet paralyse sur B
missile (2 clients) · Effet missile sur B / Effet ordres_remy sur B / Ordre
drone (3 clients) · Effet drone sur  / Drone transféré sur  / mitraille
carbo (2 clients) · Effet carbo sur A / Effet paralyse sur B / PV B 65
missile_arriere (2 clients) · Effet missile sur B / Effet ordres_remy sur B / Ordre
vinaigre (3 clients) · Effet sbire / PV B 85 / Fin du sbire
dj_alpinus (3 clients) · Effet onde / Effet brouille sur B / Fin du brouillage sur B
aleatoire_vinaigre (3 clients) · Pouvoir activé vinaigre / Effet sbire
aleatoire_dj (3 clients) · Pouvoir activé dj_alpinus / Effet brouille sur B / Fin du brouillage sur B
```

Le test du bouclier vérifie que Rémy est annulé. Celui de la mine vérifie l’invisibilité à distance, la visibilité de près et les dégâts chez B. Pour les bras, la flaque, Rémy et Carbo, l’essai vérifie également les commandes réellement appliquées dans le kart propriétaire. Pour Aléatoire, il compare l’annonce au tirage utilisé et vérifie le refus de la seconde activation pendant la recharge.

Un quatrième client a aussi rejoint une manche après le transfert du drone. Il a reçu le porteur en cours, puis la salve suivante. Les scénarios `vinaigre` et `dj_alpinus` utilisent trois clients. Le scénario `aleatoire_vinaigre` force le tirage des sbires. Le scénario `aleatoire_dj` force l’onde et donne son objet à B après le début du brouillage.

Sortie des six essais existants :

```text
Serveur : 2 karts, Aléatoire et Margeniol-Gardenwarfer II
A : 2 karts, Aléatoire et Margeniol-Gardenwarfer II
B : 2 karts, Aléatoire et Margeniol-Gardenwarfer II
A vu par B : déplacement 23.04 m, écart moyen 0.19 m
B : Départ A, karts=1
Cube5 ramassé
Roquette créée par A
Explosion de la Knacki
PV B 0
A a knacké B
Réapparition B PV 100 après 2.96 s
Scores et PV répliqués chez A et B
Tir refusé pour A (aucune arme)
Cube5 ramassé et Knacki froide répliquée chez A et B
A traverse Cube2 en le laissant disponible, puis son tir consomme la Knacki
Cube5 réapparu chez A et B après 9.99 s
1 joueur : état attente
2 joueurs : état en_cours reçu par A et B
A a knacké B, puis le serveur annonce la victoire de A
A et B affichent le tableau final : A 1/0, B 0/1
Relance automatique : 100 PV, scores à zéro et armes retirées chez A et B
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

Après 2 s : avance 25.12 m, altitude minimale 0.000 m, au sol : true.
OK : le kart avance et reste au sol.
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

0 m : 100 dégâts
1 m : 100 dégâts
3 m : 67 dégâts
6 m : 0 dégâts
7 m : 0 dégâts
```

## Mesurer le navigateur

Avec Node.js, Playwright et son Chromium installé, exécuter les commandes suivantes. Le banc sert l’export sur l’interface locale, lance le serveur et les autres karts en natif et observe un joueur Chromium. Il charge une nouvelle page pour chaque première utilisation. Pour les pop-ups, la mine et les ordres de Rémy, le navigateur pilote la victime.

```sh
mkdir -p /tmp/googookart-bonus-web
godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web /tmp/googookart-bonus-web/index.html
xvfb-run -a node outils/banc_bonus_web.cjs /tmp/googookart-bonus-web
```

La mesure couvre la première activation, l’arrivée de l’effet attendu côté serveur et 1,7 s de conduite supplémentaire. Les colonnes donnent le nombre d’intervalles entre callbacks d’affichage du navigateur, leur maximum en millisecondes et le nombre au-delà de 50 ms.

Résultat sous Chromium, Xvfb et Godot Web GL Compatibility sans threads :

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 145 16.8 0
boost 151 16.8 0
popups 146 16.8 0
mine 313 33.4 0
bouclier 223 16.8 0
flaque 145 16.8 0
aleatoire 145 16.8 0
bras 163 16.8 0
missile 145 33.3 0
drone 265 16.8 0
carbo 163 16.8 0
```

Mesure complémentaire avec `--cas=vinaigre,dj_alpinus`, dans les mêmes colonnes.

```text
vinaigre 152 16.8 0
dj_alpinus 157 16.8 0
```

## Limites

Les contacts suivent les poses répliquées des propriétaires. Un contact très bref avec de la latence peut donc arriver tard ou être manqué. Le banc utilise une liaison locale avec un seul navigateur par scénario. Les téléphones, les parties à huit et les performances sur Internet restent à mesurer. La direction de lancement arrière de Rémy prend en compte le frein ou la marche arrière du propriétaire. Les scénarios de Rémy vérifient le ciblage devant et derrière le lanceur.

Pour la fusion avec `effets`, les points de branchement 3D sont `creer`, `placer` et `prechauffer` dans `formes_pouvoirs.gd`, sous les identifiants `sbire`, `onde` et `brouille`. L’indicateur de la victime est créé par `creer_indicateur_brouille` et piloté par `creer` et `retirer` dans `pouvoirs.gd`. Si `hud-jeu` intègre cet indicateur au HUD, son état est disponible via `pouvoirs.actif(id, "brouille")`.
