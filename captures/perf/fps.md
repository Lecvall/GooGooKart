# Fluidité en partie dans GooGooKart

Voir le [nouvel audit Course et Bataille à huit karts](fps/8a1c0d0/README.md) pour les résultats depuis `8a1c0d0`, les profils graphiques et le pont audio Web.

## Audit historique des cinq arènes

Avec huit karts et les salves de pouvoirs, la branche atteint 58,8–60,0 FPS
dans Chromium et 60 FPS en natif sur les cinq arènes. Les cinq manches
Chromium totalisent 46 images de plus de 50 ms sur la référence historique,
20 sur l'export intermédiaire de `mvp` et 13 sur la branche en régime établi.
À 60 Hz, chaque image dispose de 16,7 ms. Les pointes WebGL restent le
principal écart visible malgré une cadence moyenne proche de 60 FPS.
Sous ralentissement CPU ×4, la qualité haute donne 12,1–15,1 FPS sur la
branche, avec des gains sur Toits et Lac et un recul sur les trois autres
arènes par rapport à la référence historique. Le p95 reste entre 171 et
220 ms. À vitesse CPU normale et en 1080p, la branche atteint 57,5–60,0 FPS
sur les cinq arènes.

## Protocole

Godot 4.7.2, GL Compatibility et GPU AMD Renoir. Côté web, export WebAssembly
mono-thread, Chromium headless et WebGL 2 via ANGLE. La fenêtre et la surface
du navigateur font 900 × 540 px, sauf pour la série en 1920 × 1080. La taille
logique de Godot peut différer à cause du mode d'étirement. Le natif est
plafonné à 60 images/s et utilise le pilote audio Dummy.

Chaque essai principal dure 60 s dans l'arène, avec un kart local piloté par le
banc et sept bots, tous avec des pilotes différents. Les salves de mine et de
bouclier sont injectées toutes les quatre secondes. La série sans salves garde
les effets ordinaires du jeu. Le mode « CPU ×4 » utilise le ralentissement
DevTools de Chromium pendant 40 s. Il mesure la sensibilité à un ralentissement
du thread principal sur la même machine.

Le banc relève les temps d'image avec une horloge monotone. Les percentiles en
régime établi excluent les cinq premières secondes et l'image qui les traverse.
Le maximum de la série entière inclut cette première image. Les compteurs de
dessin incluent les passes d'ombres et dépendent du cadrage et du comportement
des karts. Les chronos des familles de nœuds réordonnent les rappels pour les
isoler. Ils servent au classement des postes. Les temps WebGL et audio du profil
Chromium recoupent les chronos moteur, donc les additionner compterait une partie
du travail deux fois. Le temps GPU est relevé en natif.

La référence historique correspond à `85c5588` avec la sonde de mesure copiée.
L'export intermédiaire `mvp` correspond à `d8f0643` avec la même sonde. Il permet de
mesurer l'effet des changements intégrés depuis la référence, dont le préchauffage
des pilotes, avant d'attribuer un gain à cette branche. Les comparaisons de la
branche figée à `797e295` utilisent `--qualite haute`, avec une série dédiée
pour le mode automatique.
Les [mesures brutes](fps/) et [commandes de reproduction](fps/PASSATION.md)
accompagnent le rapport.

## Coûts observés

En Chromium, la première image de partie passe de 5,51–7,10 s sur la
référence à 0,33–0,36 s sur `mvp`, où le préchauffage des pilotes est déjà
intégré. Sur la branche, elle prend 0,32–0,36 s. Le temps actif moyen de
la branche baisse de 0,26 à 0,61 ms par image selon l'arène par rapport
à `mvp`. La moyenne des cinq écarts est de 0,47 ms.

En natif, les cinq arènes restent à 60 FPS avec salves et le p95 s'améliore
sur chacune. Les compteurs de dessin moyens reculent sur quatre arènes.
Les chronos GPU montent cependant de 0,87–1,57 ms sur la référence
historique à 1,49–2,66 ms sur la branche. Les chronos CPU montent aussi.
Les séries espacées dans le temps donnent la cadence observée mais
laissent ouverte la part des changements de scène et des conditions
d'exécution dans ces écarts.

Sur l'export initial de la branche, les chronos Chromium sur Essai et Docks
placent les sons 3D à 2,29–2,43 ms par image, la conduite des karts et des bots à
1,23–1,30 ms, les pouvoirs à 0,64–0,67 ms, les bruitages à 0,42 ms et les rigs à
0,28–0,29 ms. Le combat prend 0,15–0,16 ms et le HUD 0,13–0,14 ms. Les résultats
bruts donnent aussi les coûts des cubes, des étiquettes, de la caméra et des
particules. [Chronos initiaux](fps/diagnostic/chronos-initial.json)

Les profils Chromium ont échantillonné 15 s établies par arène. L'audio représente
12,4 à 13,4 % du temps d'échantillonnage, dominé par les changements de volume et
de vitesse de lecture. Le pont WebGL représente 17,4 à 19,2 %. À lui seul,
`getParameter` sous `blitOffscreenFramebuffer` occupe 13 à 14 % du total.
Le ramasse-miettes JavaScript représente 0,2 à 0,3 %. Ces parts incluent les
35 à 40 % du temps où le navigateur attend la prochaine image. La majeure
partie des fonctions WebAssembly est identifiée par un numéro dans le profil.

Sur la référence historique, les rappels physiques coûtent environ 1,8–2,3 ms
par tick en natif et 6,2–7,0 ms par tick dans Chromium. Ce calcul divise le
temps cumulé des rappels par le nombre de ticks observés. Sous ralentissement
Chromium ×4, le moteur exécute plusieurs ticks physiques dans une même image.
Une hausse du coût par image combine donc des ticks plus chers et davantage
de ticks entre deux affichages.

L'inventaire statique ci-dessous compte les modèles visibles d'une arène
instanciée, hors géométrie CSG et décors ajoutés au démarrage. Il donne le
volume de géométrie à traiter avant culling et LOD. Le nombre d'appels de
dessin par image tient aussi compte des passes d'ombres et du HUD.

| Arène | Surfaces de maillage | Matériaux | Triangles | Éclairage | Formes de collision |
|---|---:|---:|---:|---|---|
| Essai | 9 | 3 | 108 + CSG | 1 directionnelle avec ombres | 9 boîtes et 1 convexe |
| Docks | 4 | 4 | 42 587 | 1 directionnelle avec ombres | 20 boîtes, 6 convexes et 19 cylindres |
| Mine | 3 | 3 | 55 458 | 1 directionnelle avec ombres et 4 halos sans ombres | 55 boîtes et 7 convexes |
| Toits | 13 | 3 | 34 052 | 1 directionnelle sans ombres | 87 convexes |
| Lac | 6 | 6 | 14 977 | 1 directionnelle sans ombres | 6 boîtes, 52 convexes et 2 concaves totalisant 160 faces |

Les modèles de pilotes avec leur kart couvrent 4 à 14 surfaces et 2 à 8
matériaux. Les deux surfaces transparentes recensées appartiennent à Rémy
et Margeniol. Le jeu utilise une capsule par kart pour les collisions. Le
projet utilise les valeurs par défaut pour le MSAA et le FXAA en partie.
La vitrine du menu règle son propre MSAA à 2×.

## Changements

- GooGoo et Hmigo utilisent une surface par modèle sculpté, avec une palette
  conservant les couleurs et la rugosité. Le banc isolé à quatre cascades passe
  de 45 à 23 appels de dessin avec GooGoo et de 43 à 23 avec Hmigo. Les captures
  proches diffèrent d'au plus 1 niveau sur 255. Générer les LOD coûte environ
  15 ms au premier instanciement natif de chacun des deux modèles.
- Le châssis et les roues utilisent des LOD à distance. À 30 m, Rémy passe
  d'environ 13 700 à 6 900 primitives dans la scène de capture. Les mesures
  d'écart d'image à 12 et 30 m donnent un PSNR de 48,6 à 59,7 dB sur les
  images qui changent. La comparaison de DJ Alpinus à 3,5 m relève un écart
  supérieur à 1 niveau sur 914 pixels sur 518 400 (0,18 %).
- Les sons 3D évitent les requêtes d'`Area3D` de routage. La hauteur du son
  moteur est recalculée par intervalles d'au moins 50 ms et garde le même
  amortissement sur le temps écoulé. Sur Essai et Docks, les rappels de
  suivi des bruitages passent de 0,42 à 0,20 ms par image. Le coût des
  lecteurs 3D eux-mêmes reste autour de 2,3–2,4 ms.
- Les requêtes de rayons de sol et d'obstacle réutilisent leurs paramètres.
  La sonde de sol est omise quand son résultat serait ignoré, et les bots
  évitent le test d'obstacle pour les cibles dont le score est déjà trop élevé.
  Les cubes réutilisent leur position sur le parcours des concurrents.
  Les chronos des karts varient de l'ordre de 0,07 ms dans les deux sens
  selon l'arène. Ce relevé ne permet pas de chiffrer un gain de cadence
  pour ces réductions de requêtes.
- La qualité adaptative réduit la portée et les cascades d'ombre, coupe les
  ombres, puis réduit l'échelle 3D à 75 %. Elle demande deux fenêtres lentes
  de deux secondes pour descendre et attend au moins 20 secondes fluides
  pour retenter un niveau supérieur. L'échelle d'origine est restaurée à la
  sortie de la partie. Le seuil et la remontée ont été vérifiés avec des
  temps d'image synthétiques. [Relevé initial dans Chromium, CPU ×4](fps/diagnostic/auto-lent.json)

Avec le CPU ralenti ×4, le mode automatique se stabilise au niveau 3 sur
Essai et Docks. Les observations sur 24 s donnent 22,5 et 19,2 FPS. Les
séries à qualité haute sur les mêmes arènes durent 40 s et donnent 12,7
et 12,1 FPS. La durée différente empêche de donner un gain reproductible
pour ce mode à partir de ces deux séries. [Mesure automatique sur la branche](fps/diagnostic/auto-lent-final.json)

## Accrocs et pistes restantes

- Dans la Mine, la branche compte sept images de plus de 50 ms en régime
  établi avec salves et sept sans salves. Le maximum atteint respectivement
  227 et 246 ms. Le scénario sans salves conserve les effets normaux du jeu.
  Dans cette série, le navigateur relève 147 ms de vérifications de programmes
  WebGL sur un intervalle de 217 ms à la 44e seconde. Les injections de mine
  et de bouclier ne suffisent donc pas à expliquer les pointes restantes.
  [Mesure Chromium sans salves](fps/apres/web-sans.json)
- À Docks, un intervalle Chromium de 66,7 ms environ 16,9 s après le
  début de partie contient 62,2 ms d'appels de vérification des programmes
  WebGL. Un autre intervalle de 133,2 ms au départ en contient 97,5 ms.
  La même capture contient aussi une pointe de départ de 333,3 ms sans
  blocage de programme mesuré. Les captures n'attribuent pas cette pointe
  à une fonction précise. Le préchauffage existant déclenche déjà les
  étincelles, les éclats, la poussière et le turbo dans un SubViewport.
  La piste directe est d'identifier le matériau et la passe de rendu de
  chaque premier affichage restant. Reproduire la passe réelle peut
  déplacer le coût vers le chargement, dont il faut alors relever la durée.
  [Trace Docks](fps/diagnostic/auto-web.json)
- L'audio spatial reste à profiler par voix. Les coûts à examiner sont
  l'envoi des gains et les mises à jour de la vitesse de lecture.
  Limiter les mises à jour ou les voix inaudibles demande une comparaison
  au casque, notamment lors d'un dépassement ou d'un dérapage.
- La conduite des karts et des bots reste un poste de simulation à examiner.
  Les gains suivants doivent conserver les réactions de la conduite,
  les collisions et la fréquence de simulation. Le temps Jolt relevé
  et l'inventaire des formes donnent un ordre de grandeur du budget
  disponible avant d'envisager de modifier les arènes.
- Les ombres, transparences et particules sont testables séparément dans
  le banc. Réduire les ombres ou la résolution modifie l'image. Le
  réglage adaptatif réserve cet arbitrage aux baisses de cadence.

Sur Essai et Docks, le dérapage du kart local ne provoque aucune image de
plus de 50 ms en régime établi dans les deux manches observées. Les 79 et 32
ticks au sol représentent respectivement 1,3 s et 0,5 s de dérapage sur
25 s. Ces durées expliquent la faible différence de temps actif moyen sur
l'ensemble de la manche. Quand les huit karts émettent en continu, le coût
navigateur moyen augmente de 0,51 ms sur Essai et de 1,02 ms sur Docks.
Le p95 augmente respectivement de 0,5 et 0,9 ms.

## Tests

- Sept scripts Godot passent, dont les tests de conduite, de la manette et
  des arènes Docks et Mine. Le test manette sort avec succès et Godot signale
  des ressources encore en mémoire à la fermeture, comme dans la version
  précédente.
- L'audit à `--fixed-fps 60` passe sur Essai, Docks, Mine et Lac. Il retrouve
  le défaut connu de métadonnée `audit_contour` sur Toits. Le test spécifique
  de Toits retrouve aussi les échecs déjà signalés, sur 1 545 contrôles.
- `outils/essai_reseau.py` passe avec deux clients, un écart moyen de réplication
  de 0,44 m et le retrait du kart au départ du joueur.
- `outils/essai_partie.py` passe avec élimination, tableau final chez les
  deux clients et relance automatique.

Après fusion de `mvp` à `8bf5e51` (`23a6eed` sur la branche), l'export
Web a été vérifié en partie dans Chromium sur Mine et Toits. Les deux
essais de 15 s aboutissent sans erreur de script, avec la qualité
automatique au niveau 0. Les essais réseau et de relance passent à nouveau.
Le nouveau test spécifique de Toits passe à `--fixed-fps 60`, avec
174 impacts contrôlés et zéro échec. Il dépassait le délai de 90 s en
temps réel. L'audit général signale encore l'absence d'`audit_contour`
sur Toits. Les tableaux de performance restent ceux de la version figée
à `797e295`. [Vérification Chromium après fusion](fps/diagnostic/integration-web.json)

<!-- mesures -->

## Cadence native

Sur les cinq arènes, le natif tient 60.0 à 60.0 FPS après les changements. Les séries avec salves totalisent 1 images de plus de 50 ms avant et 2 après, en régime établi.

| Arène | Version | FPS moy | Image moy / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| essai | Avant | 60.0 | 16.67 / 18.11 / 19.11 | 48 / 48 | 1 / 0 | 2.28 | 0.50 | 1.33 / 1.30 | — | 239 / 460 | 121k / 327k |
| essai | Branche | 60.0 | 16.67 / 17.84 / 19.12 | 59 / 59 | 2 / 1 | 2.87 | 0.60 | 1.63 / 2.10 | — | 199 / 391 | 99k / 335k |
| essai | Avant sans salves | 60.0 | 16.67 / 18.01 / 19.08 | 33 / 33 | 0 / 0 | 1.90 | 0.50 | 1.30 / 1.29 | — | 213 / 453 | 101k / 274k |
| essai | Branche sans salves | 60.0 | 16.67 / 17.58 / 18.69 | 41 / 41 | 1 / 0 | 2.57 | 0.63 | 1.63 / 1.96 | — | 181 / 381 | 96k / 220k |
| docks | Avant | 60.0 | 16.67 / 18.18 / 19.10 | 21 / 27 | 0 / 0 | 2.57 | 0.53 | 1.39 / 1.57 | — | 234 / 406 | 193k / 273k |
| docks | Branche | 60.0 | 16.67 / 17.99 / 18.89 | 51 / 51 | 2 / 1 | 3.00 | 0.60 | 1.69 / 2.66 | — | 209 / 389 | 180k / 251k |
| docks | Avant sans salves | 60.0 | 16.67 / 17.95 / 18.98 | 26 / 32 | 0 / 0 | 1.98 | 0.51 | 1.25 / 1.39 | — | 188 / 406 | 143k / 273k |
| docks | Branche sans salves | 60.0 | 16.67 / 17.55 / 18.72 | 33 / 33 | 0 / 0 | 2.50 | 0.62 | 1.61 / 2.27 | — | 163 / 371 | 137k / 229k |
| mine | Avant | 60.0 | 16.67 / 18.05 / 19.11 | 26 / 26 | 0 / 0 | 2.85 | 0.57 | 1.26 / 1.30 | — | 161 / 424 | 151k / 319k |
| mine | Branche | 60.0 | 16.67 / 17.77 / 19.14 | 25 / 25 | 0 / 0 | 3.14 | 0.65 | 1.58 / 2.26 | — | 143 / 391 | 152k / 272k |
| mine | Avant sans salves | 59.9 | 16.68 / 18.04 / 19.04 | 73 / 73 | 2 / 2 | 2.31 | 0.52 | 1.25 / 1.38 | — | 167 / 424 | 154k / 319k |
| mine | Branche sans salves | 60.0 | 16.67 / 17.68 / 18.67 | 25 / 25 | 0 / 0 | 2.66 | 0.61 | 1.38 / 2.24 | — | 146 / 391 | 152k / 272k |
| toits | Avant | 60.0 | 16.67 / 18.34 / 19.37 | 58 / 58 | 1 / 1 | 2.64 | 0.52 | 1.28 / 0.96 | — | 162 / 353 | 81k / 172k |
| toits | Branche | 60.0 | 16.67 / 17.99 / 19.21 | 27 / 27 | 0 / 0 | 3.40 | 0.62 | 1.78 / 1.83 | — | 170 / 341 | 99k / 152k |
| toits | Avant sans salves | 60.0 | 16.67 / 17.91 / 18.86 | 20 / 21 | 0 / 0 | 2.49 | 0.51 | 1.31 / 1.09 | — | 184 / 353 | 95k / 172k |
| toits | Branche sans salves | 60.0 | 16.67 / 17.95 / 18.82 | 33 / 33 | 1 / 0 | 2.91 | 0.64 | 1.50 / 1.68 | — | 170 / 341 | 93k / 152k |
| lac | Avant | 60.0 | 16.67 / 17.98 / 18.87 | 40 / 40 | 1 / 0 | 2.55 | 0.52 | 1.28 / 0.87 | — | 157 / 318 | 64k / 131k |
| lac | Branche | 60.0 | 16.67 / 17.34 / 19.11 | 45 / 45 | 2 / 0 | 2.95 | 0.62 | 1.64 / 1.49 | — | 144 / 306 | 57k / 123k |
| lac | Avant sans salves | 60.0 | 16.67 / 17.91 / 18.61 | 40 / 40 | 1 / 0 | 2.26 | 0.52 | 1.24 / 0.95 | — | 150 / 335 | 55k / 131k |
| lac | Branche sans salves | 60.0 | 16.67 / 17.47 / 18.88 | 32 / 39 | 0 / 0 | 2.78 | 0.60 | 1.53 / 1.34 | — | 135 / 306 | 52k / 123k |

## Cadence Chromium

Le maximum de chaque série inclut le premier dessin de la partie. Les profils montrent des attentes WebGL à la vérification des programmes de shaders. La proximité d'un nouvel effet est un indice dans le relevé Godot, avec des causes possibles aussi du côté des décors et des pilotes visibles pour la première fois.

| Arène | Version | FPS moy | Image moy / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| essai | Avant | 57.4 | 17.42 / 18.00 / 20.40 | 804 / 7095 | 7 / 6 | 7.20 | 0.26 | 2.63 / — | 12.3 / 14.5 | 198 / 528 | 90k / 345k |
| essai | mvp | 60.0 | 16.67 / 17.60 / 19.40 | 27 / 359 | 0 / 0 | 7.55 | 0.25 | 1.32 / — | 12.2 / 15.8 | 210 / 466 | 94k / 333k |
| essai | Branche | 60.0 | 16.68 / 17.60 / 19.70 | 36 / 356 | 1 / 0 | 7.33 | 0.26 | 1.25 / — | 11.9 / 14.6 | 162 / 375 | 74k / 217k |
| essai | Avant sans salves | 57.7 | 17.32 / 18.10 / 21.00 | 582 / 6205 | 10 / 7 | 7.17 | 0.24 | 2.58 / — | 12.2 / 15.2 | 205 / 479 | 88k / 310k |
| essai | Branche sans salves | 59.7 | 16.76 / 17.70 / 20.40 | 44 / 361 | 10 / 0 | 7.36 | 0.25 | 1.34 / — | 12.2 / 15.2 | 220 / 423 | 113k / 342k |
| docks | Avant | 57.3 | 17.45 / 18.30 / 23.40 | 512 / 5897 | 14 / 10 | 8.15 | 0.28 | 1.75 / — | 13.5 / 16.8 | 188 / 616 | 151k / 451k |
| docks | mvp | 59.5 | 16.80 / 18.00 / 22.00 | 96 / 352 | 5 / 1 | 8.09 | 0.28 | 1.29 / — | 12.8 / 16.4 | 165 / 415 | 125k / 285k |
| docks | Branche | 59.9 | 16.70 / 17.70 / 19.30 | 116 / 357 | 1 / 1 | 7.60 | 0.28 | 1.27 / — | 12.2 / 15.7 | 143 / 373 | 124k / 229k |
| docks | Avant sans salves | 57.8 | 17.30 / 18.00 / 21.70 | 512 / 5871 | 11 / 8 | 7.35 | 0.23 | 1.50 / — | 12.0 / 15.2 | 181 / 616 | 138k / 451k |
| docks | Branche sans salves | 59.7 | 16.75 / 17.30 / 18.70 | 158 / 370 | 6 / 1 | 7.57 | 0.27 | 1.21 / — | 12.0 / 14.9 | 137 / 373 | 122k / 229k |
| mine | Avant | 56.9 | 17.57 / 18.20 / 27.60 | 398 / 6490 | 21 / 16 | 8.24 | 0.27 | 1.94 / — | 13.6 / 16.4 | 184 / 641 | 171k / 560k |
| mine | mvp | 58.3 | 17.14 / 18.20 / 23.50 | 260 / 331 | 12 / 8 | 8.18 | 0.27 | 1.96 / — | 13.6 / 16.8 | 215 / 433 | 204k / 334k |
| mine | Branche | 58.8 | 17.00 / 17.40 / 20.40 | 227 / 323 | 8 / 7 | 7.51 | 0.27 | 1.98 / — | 13.1 / 16.1 | 219 / 390 | 216k / 284k |
| mine | Avant sans salves | 57.5 | 17.39 / 18.70 / 21.50 | 509 / 7444 | 13 / 11 | 8.15 | 0.25 | 1.80 / — | 13.1 / 15.7 | 182 / 642 | 173k / 561k |
| mine | Branche sans salves | 58.6 | 17.05 / 17.50 / 20.90 | 246 / 324 | 11 / 7 | 7.50 | 0.25 | 1.52 / — | 12.1 / 14.7 | 144 / 391 | 150k / 272k |
| toits | Avant | 59.2 | 16.89 / 18.10 / 21.20 | 323 / 6215 | 6 / 4 | 7.97 | 0.25 | 1.21 / — | 12.3 / 16.0 | 145 / 491 | 68k / 284k |
| toits | mvp | 59.5 | 16.81 / 17.80 / 20.40 | 91 / 354 | 10 / 5 | 7.90 | 0.25 | 1.35 / — | 12.5 / 15.7 | 161 / 362 | 81k / 188k |
| toits | Branche | 59.5 | 16.80 / 17.90 / 20.00 | 145 / 342 | 6 / 3 | 7.35 | 0.28 | 1.43 / — | 12.1 / 14.9 | 139 / 341 | 74k / 152k |
| toits | Avant sans salves | 58.1 | 17.21 / 18.20 / 23.30 | 446 / 7472 | 14 / 8 | 8.63 | 0.25 | 1.51 / — | 13.6 / 16.5 | 171 / 491 | 84k / 284k |
| toits | Branche sans salves | 59.4 | 16.85 / 17.30 / 20.00 | 148 / 353 | 8 / 5 | 7.56 | 0.24 | 1.35 / — | 12.1 / 15.2 | 150 / 351 | 75k / 152k |
| lac | Avant | 57.3 | 17.46 / 18.80 / 24.20 | 785 / 5510 | 15 / 10 | 7.89 | 0.28 | 2.05 / — | 12.8 / 16.4 | 144 / 327 | 54k / 133k |
| lac | mvp | 59.2 | 16.89 / 17.80 / 20.60 | 200 / 335 | 8 / 6 | 7.51 | 0.28 | 1.57 / — | 12.2 / 14.4 | 151 / 327 | 60k / 161k |
| lac | Branche | 59.7 | 16.76 / 17.40 / 19.50 | 221 / 344 | 2 / 2 | 7.06 | 0.26 | 1.50 / — | 11.7 / 14.1 | 138 / 306 | 59k / 123k |
| lac | Avant sans salves | 56.9 | 17.57 / 17.60 / 20.70 | 782 / 6180 | 12 / 12 | 7.29 | 0.27 | 2.39 / — | 12.4 / 14.2 | 149 / 327 | 52k / 132k |
| lac | Branche sans salves | 59.1 | 16.91 / 17.30 / 20.20 | 233 / 334 | 7 / 7 | 7.36 | 0.27 | 1.58 / — | 12.2 / 15.7 | 151 / 306 | 58k / 123k |

## CPU ×4 et 1080p

À CPU ×4, la cadence passe de 13.1 à 13.6 à 12.1 à 15.1 FPS. La simulation et l'audio gardent le thread principal occupé. La charge en 1080p permet de comparer l'effet des pixels à la même vitesse CPU.

| Arène | Version | FPS moy | Image moy / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| essai | Avant CPU ×4 | 13.3 | 75.39 / 160.90 / 323.60 | 748 / 8087 | 335 / 239 | 58.40 | 2.56 | 15.19 / — | 74.4 / 160.9 | 232 / 454 | 112k / 319k |
| essai | Branche CPU ×4 | 12.7 | 78.60 / 219.60 / 233.30 | 272 / 1425 | 301 / 189 | 64.05 | 2.92 | 3.75 / — | 77.1 / 217.0 | 189 / 394 | 95k / 268k |
| essai | Avant 1080p | 55.3 | 18.07 / 18.70 / 22.80 | 793 / 6646 | 9 / 8 | 7.25 | 0.28 | 3.64 / — | 13.5 / 16.6 | 248 / 498 | 134k / 365k |
| essai | Branche 1080p | 60.0 | 16.67 / 17.40 / 19.80 | 27 / 337 | 0 / 0 | 6.30 | 0.26 | 1.29 / — | 10.9 / 12.9 | 163 / 378 | 74k / 258k |
| docks | Avant CPU ×4 | 13.1 | 76.52 / 187.30 / 308.30 | 636 / 6428 | 236 / 204 | 61.08 | 2.60 | 7.57 / — | 75.1 / 184.9 | 224 / 615 | 178k / 451k |
| docks | Branche CPU ×4 | 12.1 | 82.92 / 211.50 / 220.10 | 225 / 1441 | 283 / 202 | 63.76 | 3.17 | 4.55 / — | 77.1 / 209.8 | 143 / 371 | 129k / 229k |
| docks | Avant 1080p | 57.6 | 17.37 / 17.70 / 20.60 | 425 / 5512 | 8 / 8 | 6.58 | 0.27 | 1.87 / — | 11.6 / 13.5 | 168 / 633 | 129k / 469k |
| docks | Branche 1080p | 59.8 | 16.72 / 17.30 / 20.40 | 120 / 343 | 2 / 1 | 7.09 | 0.28 | 1.38 / — | 12.0 / 15.0 | 156 / 391 | 139k / 272k |
| mine | Avant CPU ×4 | 13.3 | 74.97 / 179.00 / 231.90 | 711 / 8601 | 344 / 189 | 59.24 | 2.53 | 8.73 / — | 73.3 / 178.9 | 185 / 641 | 174k / 560k |
| mine | Branche CPU ×4 | 12.2 | 81.72 / 200.00 / 242.30 | 289 / 1315 | 301 / 198 | 67.48 | 3.21 | 6.82 / — | 82.8 / 199.1 | 161 / 391 | 167k / 272k |
| mine | Avant 1080p | 54.8 | 18.26 / 18.80 / 28.50 | 592 / 7522 | 12 / 12 | 7.25 | 0.29 | 2.58 / — | 13.2 / 15.7 | 170 / 646 | 163k / 569k |
| mine | Branche 1080p | 57.5 | 17.41 / 18.40 / 28.70 | 305 / 320 | 14 / 7 | 6.86 | 0.30 | 1.94 / — | 12.3 / 15.0 | 150 / 396 | 160k / 316k |
| toits | Avant CPU ×4 | 13.6 | 73.64 / 191.50 / 205.90 | 549 / 8569 | 319 / 185 | 61.14 | 2.45 | 5.41 / — | 72.1 / 188.8 | 164 / 490 | 76k / 283k |
| toits | Branche CPU ×4 | 15.0 | 66.68 / 214.90 / 231.10 | 243 / 1364 | 280 / 162 | 52.14 | 2.24 | 4.11 / — | 63.2 / 212.9 | 130 / 341 | 68k / 152k |
| toits | Avant 1080p | 59.3 | 16.87 / 18.20 / 21.60 | 183 / 6717 | 5 / 4 | 7.18 | 0.27 | 1.39 / — | 11.9 / 15.3 | 163 / 491 | 75k / 289k |
| toits | Branche 1080p | 59.6 | 16.79 / 17.50 / 19.80 | 121 / 346 | 3 / 3 | 6.49 | 0.25 | 1.42 / — | 11.3 / 13.6 | 139 / 341 | 68k / 174k |
| lac | Avant CPU ×4 | 13.2 | 75.50 / 188.80 / 305.40 | 693 / 7267 | 327 / 180 | 60.11 | 2.80 | 12.35 / — | 74.3 / 187.8 | 150 / 329 | 56k / 139k |
| lac | Branche CPU ×4 | 15.1 | 66.33 / 170.70 / 180.80 | 212 / 1379 | 331 / 256 | 52.56 | 2.71 | 5.40 / — | 64.4 / 170.4 | 135 / 306 | 52k / 123k |
| lac | Avant 1080p | 57.6 | 17.37 / 17.70 / 20.20 | 524 / 5806 | 5 / 5 | 6.31 | 0.28 | 2.30 / — | 10.9 / 12.4 | 144 / 331 | 52k / 143k |
| lac | Branche 1080p | 59.3 | 16.87 / 17.90 / 20.60 | 146 / 331 | 4 / 4 | 6.31 | 0.28 | 1.59 / — | 11.1 / 13.3 | 134 / 311 | 57k / 145k |

## Dérapage

Trois séries de 25 s sont comparées sur chaque arène. Le premier scénario déclenche les salves avec le parcours standard. Le deuxième fait déraper le kart local en virage. Le troisième force les émetteurs d'étincelles, de poussière et de turbo des huit karts, sans modifier la conduite des bots.

| Arène | Scénario | Ticks de dérapage au sol | Karts à effets forcés | FPS | Navigateur actif moy / p95 (ms) | Images >50 ms |
|---|---|---:|---:|---:|---:|---:|
| essai | Référence | 0 | 0 | 60.0 | 9.70 / 11.70 | 0 |
| essai | Dérapage local | 79 | 0 | 60.0 | 9.57 / 10.90 | 0 |
| essai | Huit karts avec effets forcés | 0 | 8 | 60.0 | 10.21 / 12.20 | 0 |
| docks | Référence | 0 | 0 | 59.8 | 10.29 / 12.00 | 1 |
| docks | Dérapage local | 32 | 0 | 60.0 | 10.64 / 12.30 | 0 |
| docks | Huit karts avec effets forcés | 0 | 8 | 60.0 | 11.31 / 12.90 | 0 |

## Ablations Chromium

L'écart est calculé par rapport au témoin à qualité haute, sur 20 s. Les variantes masquent ou suspendent un poste. Les écarts de quelques dixièmes de milliseconde restent sensibles à la variation entre manches. Les émetteurs de particules restent instanciés. La variante audio coupe les lecteurs 3D présents au départ et le suivi des bruitages, avec les sons d'événements encore susceptibles de jouer.

| Variante | Essai, Δ actif moyen (ms) | Docks, Δ actif moyen (ms) |
|---|---:|---:|
| Ombres | +0.07 | -0.44 |
| Pilotes et modèles de karts | -0.69 | -0.21 |
| Décor | -0.71 | -0.45 |
| HUD | -1.13 | -0.87 |
| Étiquettes | -0.18 | -0.08 |
| Particules | +0.37 | -0.38 |
| Sons 3D et suivi des bruitages | -0.87 | -0.32 |

Masquer le HUD donne la baisse de temps actif la plus marquée dans les deux arènes, de 0,87 à 1,13 ms. Cette mesure retire aussi ses dessins. Elle donne un budget à examiner en optimisant séparément les mises à jour de contenu et le rendu.

## Chronos avant et après

| Poste | Essai, ms avant → après | Docks, ms avant → après |
|---|---:|---:|
| Sons 3D | 2.29 → 2.42 | 2.43 → 2.34 |
| Karts et bots | 1.23 → 1.16 | 1.30 → 1.37 |
| Pouvoirs | 0.64 → 0.67 | 0.67 → 0.70 |
| Suivi des bruitages | 0.42 → 0.20 | 0.42 → 0.20 |
| Rigs | 0.28 → 0.30 | 0.29 → 0.31 |
| Combat | 0.15 → 0.16 | 0.16 → 0.16 |
| HUD | 0.13 → 0.14 | 0.14 → 0.14 |
| Cubes | 0.04 → 0.03 | 0.05 → 0.04 |
| Effets des karts | 0.03 → 0.03 | 0.03 → 0.03 |
| Étiquettes | 0.02 → 0.02 | 0.03 → 0.02 |

## Validation de la qualité automatique

| Essai | Essai, niveau / échelle | Docks, niveau / échelle |
|---|---:|---:|
| Natif | 0 / 1.00 | 0 / 1.00 |
| Chromium | 0 / 1.00 | 0 / 1.00 |
| Chromium CPU ×4 | 3 / 0.75 | 3 / 0.75 |
