# Effets visuels du MVP

La [planche avant/après](planche.png) compare les cinq objets et les six Googoo time. Les images proviennent des scénarios WebSocket à deux clients, trois pour le drone. Le [contrat des scènes](../../goo-goo-kart/effets/LISEZMOI.md) explique le remplacement d’un prefab et le raccordement des sons.

| Effet | Avant | Après |
|---|---|---|
| Knacki froide | [Projectile](avant/knacki.png), [explosion](avant/explosion.png) | [Projectile](apres/knacki.png), [explosion et onde](apres/explosion.png) |
| Eau gazeuse à prouts | [Nuage](avant/boost.png) | [Nuages, bulles et lignes de vitesse](apres/boost.png) |
| Salve de pop-ups | [Rectangles](avant/popups.png) | [Fenêtres colorées](apres/popups.png) |
| Bouclier | [Bulle](avant/bouclier.png) | [Bulle irisée](apres/bouclier.png) |
| Mine glitch | [Mine](avant/mine.png), [pixelisation](avant/ecran_pixelise.png) | [Mine animée](apres/mine.png), [écran RVB](apres/ecran_pixelise.png) |
| GooGoo | [Flaque](avant/flaque.png) | [Flaque à bulles](apres/flaque.png) |
| Aléatoire | [Annonce textuelle](avant/aleatoire.png) | [Icône au-dessus du kart et dans le HUD](apres/aleatoire.png) |
| Hmigo | [Bras](avant/bras.png) | [Bras, lettrage et paralysie](apres/bras.png) |
| Rémy | [Ordre](avant/ordres_remy.png) | [Rongeur à toque](apres/missile.png), [bulle d’ordre](apres/ordres_remy.png) |
| Margeniol | [Drone](avant/drone.png) | [Drone et hélices](apres/drone.png) |
| Carbo-man | [Glissade](avant/carbo.png) | [Pilote sur le ventre](apres/carbo.png) |

Les captures existantes de `captures/bonus` servent de référence pour les anciennes formes. Les vues de la Knacki et du tirage ont été complétées sur le commit `a9c5c6f` avec le banc photo de cette branche. Les vues en jeu mêlent une caméra de trois quarts pour la 3D et la caméra de poursuite pour les effets d’écran. Le tirage peut montrer un pouvoir différent entre les prises.

Vues complémentaires à [3 m pour le Bouclier](3m/bouclier.png) et à 20 m pour [Hmigo](20m/bras.png) et [l’Eau gazeuse](20m/boost.png). L’option `--distance-photo` règle la distance des vues 3D.

## Reproduire les essais

Depuis la racine du dépôt, avec Godot 4.7.2, Python 3, Node.js, Playwright et Chromium.

```sh
export GOOGOO_PORT=29044
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --headless --audio-driver Dummy --path goo-goo-kart --quit-after 300
python3 outils/essai_bonus.py
xvfb-run -a python3 outils/essai_bonus.py --captures captures/effets/apres
for cas in reseau combat cubes partie; do python3 outils/essai_$cas.py || break; done
for cas in kart degats; do
  godot --headless --audio-driver Dummy --path goo-goo-kart --script res://tests/essai_$cas.gd
done

mkdir -p /tmp/googookart-effets-web
godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web /tmp/googookart-effets-web/index.html
GOOGOO_ANGLE=vulkan xvfb-run -a node outils/banc_bonus_web.cjs /tmp/googookart-effets-web
```

Le banc Web charge une page neuve pour chaque scénario et vérifie que le préchauffage se termine. Il mesure les intervalles entre affichages du navigateur dès le début de la manche, autour de la première utilisation et pendant 1,7 s de conduite. Il mesure aussi le nombre total d’appels de dessin d’une image avec l’Eau gazeuse, le Bouclier et Hmigo visibles simultanément. Le dernier argument peut lister des scénarios précis, par exemple `knacki conduite`. `GOOGOO_ANGLE` choisit le moteur ANGLE du Chromium de test. L’export du jeu utilise WebGL Compatibility avec les threads désactivés.

## Vérifications et mesures

Les mesures Web ont tourné sous Chromium, ANGLE Vulkan et Radeon intégrée Renoir. La passe complète après redémarrage du poste est sortie avec un code 0.

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 170 16.8 0
boost 156 16.8 0
popups 139 16.8 0
mine 307 16.8 0
bouclier 259 16.8 0
flaque 144 16.8 0
aleatoire 144 16.8 0
bras 162 16.8 0
missile 174 16.8 0
drone 264 16.8 0
carbo 162 16.8 0
conduite 144 16.8 0
Appels de dessin au pic avec trois effets : 199
```

Les premières mesures sur le même export ont été réalisées en deux tranches avec d’autres tâches actives sur le poste.

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 146 83.3 2
boost 148 33.4 0
popups 103 83.3 5
mine 308 33.3 0
bouclier 399 166.6 19
flaque 133 33.5 0
aleatoire 140 33.3 0
bras 164 33.3 0
missile 125 50.1 1
drone 263 16.8 0
carbo 159 16.8 0
conduite 131 33.3 0
Appels de dessin au pic avec trois effets : 199
```

Le seuil de 50 ms a été dépassé dans quatre scénarios. Pendant ces mesures, le poste a atteint un indicateur de pression mémoire `some avg10` de 73,24 % et rempli ses 4 Gio de swap. Le banc confirme la fin du préchauffage dans chaque page. Les scènes sont réparties dans une petite vue avec un environnement et un éclairage proches de ceux de l’arène. Les téléphones et une partie à huit restent à mesurer.

L’import et le démarrage headless de 300 images n’ont produit aucune erreur de script ni erreur d’analyse.

Les douze scénarios de `essai_bonus.py` ont réussi en local, dont le tir arrière de Rémy. Les essais réseau, combat, cubes, partie, kart et dégâts ont également réussi. Le kart a parcouru 25,12 m en deux secondes et le kart K.-O. a retrouvé ses 100 PV après 3,02 s. Les captures Xvfb et leurs compléments ont été vérifiés avec le pilote audio Dummy.

## Fusion

Les points de jonction sont `Pouvoirs.creer/retirer` pour les scènes en jeu, `Combat.recevoir_etat` pour les retours de coups et `HUD._effets` pour les scènes d’écran. Le mode Course peut également toucher le HUD et `Pouvoirs`. Les bots et les salons peuvent toucher les mêmes points d’entrée au moment de publier leurs états. Conserver la simulation et les états de ces branches, puis reprendre les appels d’affichage de ce commit. Les dégâts, les durées, les recharges et les signatures RPC de gameplay sont repris du MVP. Les clients déduisent le K.-O. de l’état de PV déjà répliqué. Le bouclier utilise le temps restant pour choisir l’intensité de son éclatement.
