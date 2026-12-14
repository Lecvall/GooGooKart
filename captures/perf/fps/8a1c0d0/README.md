# Fluidité avec huit karts depuis 8a1c0d0

Dans l’essai sur Le Blocus 2 en qualité basse sur Chromium ralenti ×2, la cadence passe de **49,7 à 55,1 FPS**. Le p95 du temps d’image passe de **32,2 à 21,2 ms**. Les images au-delà de 50 ms reculent de 18 à 7 en vingt secondes établies. La plus longue atteint encore **558 ms**. Un budget de 16,7 ms reste nécessaire pour tenir 60 FPS.

[Protocole et commandes](protocole.md) · [Détail des mesures](tableaux.md) · [Relevés JSON et captures](./)

## Ce qui coûtait du temps

**Les profils graphiques en Course.** La Course remplace le nœud `Arene` par une piste. La qualité adaptative cherchait toujours les lumières sous `Arene`, y compris quand le menu annonçait « Sans ombres ». La sonde le confirme sur Le Blocus 2. À profil bas identique, la correction fait passer la moyenne Web de 281 à 189 appels de dessin et de 598 000 à 175 000 primitives. Le nombre de karts et la définition 3D restent identiques. Le réglage s’applique aussi aux pistes reçues après la connexion. Après un changement de profil, la mesure de cadence repart à zéro. Les préférences, les seuils automatiques, les lumières d’appoint des karts et le niveau élevé restent inchangés.

**Le pont Web Audio.** Sur Docks, les rappels physiques des lecteurs 3D prennent 1,81 ms par image sur la référence. Le profil CPU de 15 secondes attribue 10,3 % des échantillons au pont audio, dont 6,88 % en propre dans `setVolume` et 2,61 % dans `_syncPlaybackRate`. Chaque mise à jour réécrivait les six gains, même les canaux muets, et la vitesse. La préparation de l’export évite les écritures de valeurs identiques sur les AudioParam. La vitesse est comparée en précision simple, comme dans Web Audio. Les valeurs sont relues sur la source courante après redémarrage. Le script vérifie le SHA-256 du gabarit mono-thread 4.7.2 et conserve tout autre moteur tel quel avec un avertissement. Le calcul de l’empreinte publique et la compression Brotli suivent cette étape.

Après correction, les rappels des lecteurs 3D descendent à **0,56 ms par image** et le pont audio représente **2,8 %** des échantillons. Le pont WebGL représente 17,1 puis 18,6 %, dont 12,7 puis 13,8 % en propre dans `getParameter`. Ces parts relatives incluent les attentes. Voir les résumés [avant](profil-base.txt) et [après](profil-apres.txt).

L’essai Web Audio hors ligne dans Chromium vérifie les valeurs de six gains et de la vitesse à chacune de 4 096 mises à jour avec remplacement de source. Il trouve zéro écart et 28 672 → 9 287 écritures dans ce cas synthétique. Il ne vérifie ni la sortie analogique ni le ressenti au casque.

## Conditions et portée

- Ryzen 5 4600H, Radeon intégrée AMD Renoir, Ubuntu 26.04.1, Mesa 26.0.8, Godot 4.7.2 GL Compatibility. Chromium headless 159.0.8154.6, Playwright 1.66, WebAssembly mono-thread, WebGL 2 via ANGLE OpenGL ES 3.2 sur le GPU AMD. Natif X11 OpenGL 4.6 plafonné à 60 FPS, VSync désactivée et audio Dummy.
- Fenêtre ou surface Chromium de 900 × 540 px, espace logique de 1 152 × 691, échelle 3D de 1 sur les profils fixes. Référence Web en qualité élevée. Profil modeste en qualité basse (2), avec `Emulation.setCPUThrottlingRate` à 2. Ce ralentissement du thread principal conserve le GPU, la mémoire et le pilote du PC. Il ne simule pas les limites thermiques, le tactile, une puce ARM ou un navigateur mobile. Aucun téléphone réel testé.
- Même graine 511, même liste de huit pilotes, un joueur local et sept bots, mine et bouclier toutes les quatre secondes. En Course le banc confie le kart local au même script de conduite que les bots pour suivre la piste avec la caméra locale. En Bataille il accélère et tourne deux secondes sur cinq. Les durées sont réelles, les trajectoires et le cadrage peuvent donc diverger légèrement. Mesures solo, puis tests réseau distincts.
- Les fenêtres de jeu durent 25 s sur le Web, 20 s en natif et 16 s pour le contrôle natif du Circuit GooGoo. Les intervalles Godot retenus excluent les cinq premières secondes et l’image qui les traverse. Les coûts moyens par poste couvrent toute la manche. Plusieurs ticks de rattrapage peuvent entrer dans une seule image. Le profil CPU et les chronos moteur se recouvrent. Le temps actif du navigateur inclut ses attentes synchrones. Aucun temps GPU Web fiable.
- Machine partagée, un banc graphique chronométré à la fois. D’autres travaux, dont des essais headless et une compression en priorité basse, ont pu contribuer au bruit. Un passage par combinaison sauf indication contraire. Les différences de quelques dixièmes de milliseconde sont à interpréter avec prudence.

## Cadence et à-coups

| Chromium | FPS avant → après | Médiane (ms) | p95 (ms) | > 50 ms | Pic établi (ms) |
|---|---:|---:|---:|---:|---:|
| Modeste, Blocus 2 | 49,7 → 55,1 | 16,8 → 16,7 | 32,2 → 21,2 | 18 → 7 | 511 → 558 |
| Modeste, Docks (1) | 48,6 → 59,8 | 16,8 → 16,7 | 48,6 → 19,8 | 46 → 0 | 129 → 38 |
| Modeste, Docks (2) | 57,6 → 56,2 | 16,7 → 16,6 | 22,2 → 26,6 | 3 → 8 | 73 → 189 |
| Modeste, Docks (3) | 56,2 → 59,8 | 16,8 → 16,6 | 28,1 → 19,5 | 1 → 0 | 52 → 44 |
| Élevée, Blocus 2 | 56,3 → 56,6 | 16,6 → 16,7 | 18,6 → 19,1 | 6 → 6 | 508 → 533 |
| Élevée, Docks | 60,0 → 60,0 | 16,7 → 16,7 | 18,7 → 19,3 | 0 → 0 | 25 → 26 |

Sur Docks, les reprises (2) et (3) passent la version corrigée en premier. La reprise (2) a partagé la machine avec le test réseau Course pendant une partie de la mesure après correction. La reprise (3) a tourné sans autre essai lancé par cet audit. Le coût des scripts baisse dans les trois paires, respectivement de 11,35 à 7,78 ms, de 9,84 à 8,43 ms et de 9,93 à 7,24 ms par image. Deux essais sur trois montrent un gain de FPS. Les écarts entre passages empêchent de promettre le gain du premier essai.

En qualité élevée, le temps actif médian du navigateur baisse de 9,7 à 8,8 ms sur Le Blocus 2 et de 9,6 à 8,3 ms sur Docks. Le p95 des intervalles Godot augmente légèrement sur les deux cartes. La marge de calcul supplémentaire ne suffit donc pas à établir un gain de régularité pour le profil de référence.

### Départ et programmes WebGL

Le temps moteur avant le signal du banc inclut la préparation de la scène et le décompte éventuel, hors téléchargement initial. En qualité élevée il passe de 18,29 à 19,25 s sur Le Blocus 2 et de 16,21 à 15,67 s sur Docks. La première image mesurée sur Docks dure 772 puis 965 ms (934 puis 980 ms en modeste). Ces pointes de départ sont exclues des statistiques établies. La sonde les conserve dans `premiere_ms` et `frames_ms`.

Sur Le Blocus 2 modeste après correction, la pointe de 558 ms se termine à 5,57 s. L’intervalle navigateur correspondant contient 443 ms d’appels de programmes WebGL de plus de 5 ms, puis un second en contient 234 ms vers 10 s. Ces appels synchrones incluent l’attente du pilote. Le coût persiste en jeu et reste compté dans les percentiles. Les horloges rAF et Godot encadrent des phases différentes de l’image. Aucun nouveau type d’effet n’est relevé à ces deux moments. Il faudrait identifier précisément les variantes concernées avant d’augmenter le préchauffage au chargement.

### Natif et lisibilité

La comparaison native en élevée utilise la deuxième série, relancée dans l’ordre inverse, à cinq salves par manche. Le Blocus 2 reste à 60,0 FPS (p95 de 18,95 à 18,73 ms) et Docks passe de 60,0 à 59,9 FPS (p95 de 18,75 à 18,72 ms). La première série en élevée a coïncidé avec d’autres rendus Godot et six salves au lieu de cinq sur la référence Docks. Ses valeurs de 32,1 à 60 FPS sur Docks et de 60 à 53,3 sur Le Blocus 2 sont conservées dans les tableaux à titre de diagnostic uniquement.

Sur Le Blocus 2 en qualité basse, le temps GPU moyen passe de 4,36 à 1,85 ms par image et le p95 GPU de 5,18 à 2,27 ms. La cadence diminue de 59,7 à 58,6 FPS. Une image de 261 ms à 9,73 s et un maximum de rendu CPU de 229 ms apparaissent après correction. La cause exacte de cette pointe native reste à confirmer. Docks passe de 60,0 à 59,6 FPS avec un coût GPU moyen presque inchangé (1,20 → 1,17 ms). L’audio Dummy natif ne passe pas par le pont Web.

| Vue | Avant | Après |
|---|---|---|
| Décompte natif, vue arrière, basse | [Peloton](grille-base-2.png) | [Peloton](grille-apres-2.png) |
| Départ Web, basse | [Le Blocus 2](base-photos/blocus_2.png) | [Le Blocus 2](apres-photos/blocus_2.png) |
| Bataille Web, basse | [Docks](base-photos/docks.png) | [Docks](apres-photos/docks.png) |

Les deux captures natives en qualité élevée ont le même SHA-256 que la vue basse avant correction (`6b3f468e407dec5902358ca8a73b19a0a803da2b2a642f4e8a50a2658466e9b2`). Le dépôt conserve une seule copie. Sur cette grille, le profil bas corrigé assombrit les surfaces et supprime les ombres portées. Les karts du peloton, les barrières et les lignes de départ restent discernables. Les captures Web, déclenchées après la disparition du chargement, diffèrent de quelques images. Elles servent à contrôler le cadrage, le bouclier et le HUD.

## Choix conservés et limites

L’essai de 18 s sur Le Blocus 2 avec les lumières d’appoint des karts masquées donne 54,2 FPS contre 54,4 avec elles, six images au-delà de 50 ms dans les deux cas et un temps navigateur moyen de 11,2 contre 11,3 ms. Cette suppression n’explique pas les à-coups. L’éclairage des pilotes est conservé. Sur La Voie Lardon, l’exploration initiale donne 58,3 FPS mais une pointe à 405 ms. Il n’y a pas de comparaison après sur cette piste. Le Circuit GooGoo atteint 60 FPS en élevé sur les 13 secondes établies malgré 2,09 millions de primitives par image. Cette mesure courte couvre le début du premier tour. Les trois tours et la transformation de la carte sont vérifiés séparément en simulation sans rendu.

En natif, la qualité basse sur le Circuit GooGoo ramène le temps GPU moyen de 6,33 à 2,28 ms, les appels de 406 à 204 et les primitives de 2,10 millions à 471 000. À 60 Hz le jeu était déjà au plafond (59,8 puis 59,9 FPS). Les données ne permettent pas de prédire une cadence sur un GPU mobile.

Le mode automatique, contrôlé séparément sur Le Blocus 2 pendant 24 s, finit à 0 sous ralentissement ×2 (55,6 FPS). À ×4 il atteint le niveau 3 et 75 % de définition 3D. La cadence reste à 14,6 FPS, médiane 48,3 ms et p95 105,9 ms. Les rappels de scripts seuls occupent 41,9 ms par image en moyenne, avec plusieurs ticks de simulation. Le réglage graphique ne compense pas une telle contrainte CPU.

## Vérifications

Les essais de qualité passent pour le chargement tardif des pistes, les paliers imposés, les fenêtres lentes simulées, la restauration des ombres et le retour au menu. Les tests de conduite, piste magnétique, Blocus 2 et Circuit GooGoo passent, ainsi que les essais réseau à deux clients et de relance Bataille. Certains arrêts immédiats du banc natif signalent encore des ressources en cours d’utilisation à la fermeture après le relevé.

`outils/essai_course.py` échoue sur les deux versions. Il demande sept bots et attend deux joueurs sans bot. Le même essai avec `--bots 0` passe sans changer ses assertions (grille, mauvais sens, checkpoints, salves, classement, relance, abandon et déconnexion). La [commande de contrôle](protocole.md) utilise une copie temporaire. Le test original et les règles de remplissage réseau restent intacts.
