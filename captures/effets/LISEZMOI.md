# Effets visuels du MVP

La [planche avant/après](planche.png) compare les cinq objets et les huit Googoo time avec le HUD Grille de départ. Le tableau inclut aussi les vues du projectile de Rémy et de l’onde de DJ. Les images proviennent des scénarios WebSocket à deux ou trois clients. Le [contrat des scènes](../../goo-goo-kart/effets/LISEZMOI.md) explique le remplacement d’un prefab et le raccordement des sons.

| Effet | Avant | Après |
|---|---|---|
| Knacki froide | [Projectile](avant/knacki.png), [explosion](avant/explosion.png) | [Projectile](apres/knacki.png), [explosion et onde](apres/explosion.png) |
| Eau gazeuse à prouts | [Nuage](../bonus/boost.png) | [Nuages, bulles et lignes de vitesse](apres/boost.png) |
| Salve de pop-ups | [Rectangles](../bonus/popups.png) | [Fenêtres colorées](apres/popups.png) |
| Bouclier | [Bulle](../bonus/bouclier.png) | [Bulle irisée](apres/bouclier.png) |
| Mine glitch | [Mine](../bonus/mine.png), [pixelisation](../bonus/ecran_pixelise.png) | [Mine animée](apres/mine.png), [écran RVB](apres/ecran_pixelise.png) |
| GooGoo | [Flaque](../bonus/flaque.png) | [Flaque à bulles](apres/flaque.png) |
| Aléatoire | [Annonce textuelle](avant/aleatoire.png) | [Icône au-dessus du kart et dans le HUD](apres/aleatoire.png) |
| Hmigo | [Bras](../bonus/bras.png) | [Bras, lettrage et paralysie](apres/bras.png) |
| Rémy | [Ordre](avant/ordres_remy.png) | [Rongeur à toque](apres/missile.png), [cartouche d’ordre animé](apres/ordres_remy.png) |
| Margeniol | [Drone](../bonus/drone.png) | [Drone et hélices](apres/drone.png) |
| Carbo-man | [Glissade](../bonus/carbo.png) | [Pilote sur le ventre](apres/carbo.png) |
| Vinaigre Balzamik | [Sbires provisoires](../bonus/vinaigre.png) | [Tortues en survêtement](apres/vinaigre.png) |
| DJ Alpinus | [Brouillage provisoire](../bonus/dj_alpinus.png) | [Onde sonore](apres/dj_onde.png), [kart brouillé](apres/dj_alpinus.png) |

Les captures existantes de `captures/bonus` servent de référence pour les anciennes formes. Les vues de la Knacki et du tirage ont été complétées sur le commit `a9c5c6f` avec le banc photo de cette branche. Les vues en jeu mêlent une caméra de trois quarts pour la 3D et la caméra de poursuite pour les effets d’écran. Le tirage peut montrer un pouvoir différent entre les prises.

Les vues de distance de la première série montrent le [Bouclier à 3 m](3m/bouclier.png), [Hmigo à 20 m](20m/bras.png) et [l’Eau gazeuse à 20 m](20m/boost.png). L’option `--distance-photo` règle la distance des vues 3D.

## Reproduire les essais

Depuis la racine du dépôt, avec Godot 4.7.2, Python 3, Node.js, Playwright et Chromium.

```sh
export GOOGOO_PORT=29044
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart --import
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart --quit-after 300
for cas in reseau combat cubes partie bonus course bots; do
  nice -n 10 python3 outils/essai_$cas.py || break
done
for cas in kart degats piste; do
  nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart --script res://tests/essai_$cas.gd || break
done
nice -n 10 xvfb-run -a python3 outils/essai_bonus.py --captures captures/effets/apres

mkdir -p /tmp/googookart-effets-web
nice -n 10 godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web /tmp/googookart-effets-web/index.html
GOOGOO_ANGLE=vulkan nice -n 10 xvfb-run -a node outils/banc_bonus_web.cjs /tmp/googookart-effets-web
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

La fusion avec `mvp` à `f2055b8` conserve le déclenchement des pouvoirs par les bots côté serveur et le filtrage des pop-ups selon le classement de Course. En Bataille, les clients déduisent le K.-O. de l’état de PV déjà répliqué. En Course, un coup fatal déclenche l’arrêt temporaire et le retour à 100 PV prévus par le MVP, avec une explosion de kart distincte de l’onde de la Knacki. Le bouclier utilise le temps restant pour choisir l’intensité de son éclatement.

Le banc Web inclut maintenant le scénario Course dans la passe complète. L’option `--course` lance uniquement ce scénario.

### Vérifications après fusion

L’import Godot, les trois scripts `tests/*.gd` et les sept essais Python (`reseau`, `combat`, `cubes`, `partie`, `bonus`, `course`, `bots`) sont sortis avec un code 0. Tous ont été lancés en série avec `nice -n 10`.

En Course, deux fenêtres ont été envoyées devant leur lanceur et un client a confirmé qu’une fenêtre du nouveau HUD était visible. Le test a aussi validé les deux tours, le classement, la relance et le délai de clôture. L’essai des bots a recensé 62 cubes ramassés, 9 roquettes tirées par un bot, 27 activations de pouvoir et 11 éliminations par un bot. Un joueur a pu prendre la place d’un bot puis la lui rendre en quittant.

La passe Web unique après fusion est sortie avec un code 0. Le scénario Course a atteint les résultats dans Chromium. La visibilité des fenêtres chez leur destinataire a été vérifiée par l’essai natif.

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 174 16.8 0
boost 156 16.8 0
popups 144 16.8 0
mine 312 16.8 0
bouclier 264 16.8 0
flaque 150 16.8 0
aleatoire 150 16.8 0
bras 167 16.8 0
missile 174 16.8 0
drone 270 16.8 0
carbo 162 16.8 0
conduite 144 16.8 0
Appels de dessin au pic avec trois effets : 199
course 931 33.2 0
```

### Vinaigre Balzamik et DJ Alpinus

La fusion avec `mvp` à `1403140` conserve le rebond et les contacts des sbires, leur ralentissement en Course, ainsi que l’onde de DJ, le refus du tir manuel et le tir forcé pendant le brouillage. Les deux pouvoirs restent disponibles dans le tirage d’Aléatoire. La scène de DJ affiche le front de l’onde au rayon de collision courant, tandis que le brouillage s’affiche en 3D au-dessus de la victime et par un avertissement sur son écran.

Les nouveaux scénarios natifs valident les quatre sbires, le rebond, le bouclier, le passage de B à 85 PV, l’activation et la fin du brouillage et les deux tirages d’Aléatoire.

L’import, le démarrage headless et les dix essais natifs ont réussi après la fusion. L’essai des bots a compté 30 activations de pouvoir et 11 tirs de roquette. Les captures graphiques de Vinaigre et de DJ ont aussi réussi.

L’unique passe Web après cette fusion est sortie avec un code 0.

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 174 16.8 0
boost 149 16.8 0
popups 144 16.8 0
mine 313 16.8 0
bouclier 263 16.8 0
flaque 149 16.8 0
aleatoire 144 16.8 0
bras 167 16.8 0
missile 174 16.8 0
drone 270 16.8 0
carbo 162 16.8 0
vinaigre 150 16.8 0
dj_alpinus 162 16.8 0
conduite 144 16.8 0
Appels de dessin au pic avec trois effets : 199
course 929 16.8 0
```

### Grille de départ et Docks salés

La fusion avec `mvp` à `ecf9e01` conserve le classement, le fil d’éliminations, les échéances et les annonces du HUD. Le cartouche de Rémy apparaît puis tremble à chaque nouvel ordre. Rémy reste perché sur le kart dans la scène 3D.

La mine et le flash affectent la vue derrière les cartes. Les pop-ups se répartissent sur tout l’écran, sous les cartes, le tirage et le brouillage dans la zone centrale haute. Les captures de la [salve](apres/popups.png), de la [mine](apres/ecran_pixelise.png), de [Rémy](apres/ordres_remy.png) et du [HUD Course](apres/course.png) montrent ces dispositions et la lisibilité des cartes. L’essai Course confirme aussi qu’une fenêtre de pop-up apparaît chez un pilote ciblé.

L’import et le démarrage headless sont passés. Les quatre scripts Godot, dont l’essai des Docks, et les essais réseau, combat, cubes, partie, bonus et Course sont passés. Les seize scénarios de bonus ont été terminés par lots. L’essai des Docks a vérifié la rampe, la fin de la perte d’adhérence, les huit départs et les six cubes.

La première passe des bots a échoué au contrôle des erreurs dans les journaux. Le message d’origine avait été tronqué par le rapport du test. La relance à code identique, avec conservation des journaux complets, est sortie avec le code 0 et a compté 63 cubes, 10 roquettes et 32 activations de pouvoir. Le remplacement d’un bot par un joueur et son retour après déconnexion ont été validés.

La passe Web unique est sortie avec le code 0.

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 174 16.8 0
boost 156 16.8 0
popups 144 16.8 0
mine 312 16.8 0
bouclier 264 16.8 0
flaque 144 16.8 0
aleatoire 144 16.8 0
bras 167 16.8 0
missile 180 16.8 0
drone 264 16.8 0
carbo 156 16.8 0
vinaigre 156 16.8 0
dj_alpinus 155 16.8 0
conduite 144 16.8 0
Appels de dessin au pic avec trois effets : 265
course 929 50.0 0
```
