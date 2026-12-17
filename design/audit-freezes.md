# Où le jeu se fige

Le plus gros arrêt reproductible vient du choix du pilote. Le premier dessin du plateau 3D déclenche les compilations. Même sur une Radeon RX 6750 XT, Chromium peut y perdre presque une seconde. Le risque principal encore ouvert concerne le rattrapage physique sur CPU lent. Les corrections livrées ici ciblent la sélection, la grille de départ et les classements.

| Moment | Durée avant | Durée après | Fréquence observée | Ce que montre le profil | Remède |
|---|---:|---:|---|---|---|
| Première sélection | 717 à 867 ms | 16,8 à 33,4 ms | 3 démarrages sur 3 | 27 liaisons WebGL à chaque fois. Les seuls appels synchrones de plus de 5 ms à `getShaderParameter` et `getProgramParameter` occupent 472 à 598 ms. | Dessiner une fois le plateau et le pilote choisi dans une vue de 96 × 96 derrière l’accueil Web. Coût au démarrage ci-dessous. |
| Blocus 2, parcours avec fantômes sous les lampes | 366,6 à 483,3 ms | 66,6 à 66,7 ms | 3 sur 3 | Sur le premier profil, six variantes de rendu apparaissent dans la même image. La vérification des programmes WebGL occupe 406 ms sur une image de 483 ms. Les sources contiennent les paramètres de carrosserie et d’opacité des fantômes. | Dessiner les matériaux des fantômes déjà présents dans la vue de préparation quand la piste comporte des lampes ponctuelles. |
| Passage du salon à la grille, Blocus 2 | 216,6 à 233,4 ms | 66,6 à 66,7 ms | 3 sur 3 | Sur 233,3 ms, la vérification des quatre trajectoires prend 154,1 ms, leur chargement 8,8 ms et l’empreinte de piste 59,5 ms. Aucun nouveau programme WebGL à ce moment. | En solo Web, valider une trajectoire par image pendant la préparation de la carte. Garder les modèles pour les départs suivants. L’empreinte reste contrôlée à chaque départ. |
| Huit dérapages, CPU ralenti | 183 à 200 ms | À traiter | 8 puis 17 images au-dessus de 100 ms en 9 s | Le moteur enchaîne plusieurs pas physiques. Exemple à ×6, 81,5 ms de scripts sur sept pas. Aucune liaison WebGL pendant les deux essais. | Cibler les scripts de physique avant de toucher à la cadence de simulation. |
| Résultats avec podium | 116,7 ms | 66,6 à 66,7 ms | 3 sur 3 | Le profil de Bataille relève 5 nouvelles liaisons et 71 ms de contrôles WebGL sur une image de 133 ms. Le deuxième affichage reste sous 17 ms. | Dessiner aussi le podium dans la vue temporaire de la carte. |
| Premier tableau des scores | 50,1 à 83,3 ms | 33,2 à 33,4 ms | 3 sur 3 | Dans le passage instrumenté, `_remplir` prend 45,4 ms, dont 29,5 ms pour relire cinq portraits déjà chargés par le préchauffage. La fois suivante, 10,5 ms. Aucune liaison WebGL pendant cet arrêt. | Garder les références aux 8 portraits et 11 icônes tant que la partie existe. |
| Sélections suivantes | 50 à 50,1 ms | 16,8 à 38,9 ms | 6 sur 6 | `pilotes.gd` passe 36,5 à 40,7 ms à charger et créer les huit images. La grille préchargeait d’anciens WebP. Même sonde après correction, 0,2 à 0,6 ms. | Charger les PNG utilisés par la sélection, toujours un par image. |
| Effets de combat | 50 ms | À isoler | 2 images dans le défilé de 70 effets | 5 liaisons WebGL à chaque pic. Les appels unitaires restent sous 5 ms et l’instanciation sous 2,2 ms. Le nom de l’effet visible ne suffit pas pour isoler la variante responsable. | Enregistrer les variantes de shader avant de compléter le préchauffage. |
| Notification du kart or | 33,4 puis 16,7 ms | À isoler | 1 première ouverture | 1 liaison et environ 5 ms dans le contrôle de programme. La part restante n’est pas identifiée. | Mesurer sur d’autres GPU avant d’ajouter une passe. |

## Comparaison des mêmes parcours

Chaque ligne part d’un profil de navigateur neuf. Sur PC, les trois pics d’une sélection correspondent aux trois ouvertures successives. Docks regroupe deux consultations des scores et un podium en six secondes. La dernière colonne mesure le temps avant l’accueil pour la sélection et la durée de l’écran de chargement de la carte pour Docks. Les seuils comptent les intervalles strictement supérieurs à 33, 50, 100 puis 250 ms, suivis du cumul de leurs durées en ms. Les seuils se recouvrent. Le p99 est le 99ᵉ percentile. Une seule image de 800 ms peut donc passer inaperçue dans le p99. La durée d’une image est l’écart entre deux rappels `requestAnimationFrame` du navigateur. Les seuils sont appliqués avant arrondi.

| Parcours | Images | p99 (ms) | Pic(s) (ms) | Nombres | Cumuls (ms) | Liaisons | Chargement (ms) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Sélection avant 1 | 189 | 50,0 | 866,7 / 50,0 / 50,0 | 3 / 1 / 1 / 1 | 966,7 / 866,7 / 866,7 / 866,7 | 27 | 2702 |
| Sélection avant 2 | 189 | 50,1 | 816,7 / 50,0 / 50,1 | 3 / 2 / 1 / 1 | 916,8 / 866,8 / 816,7 / 816,7 | 27 | 2953 |
| Sélection avant 3 | 189 | 50,1 | 716,6 / 50,0 / 50,1 | 3 / 2 / 1 / 1 | 816,7 / 766,7 / 716,6 / 716,6 | 27 | 2625 |
| Sélection après 1 | 187 | 23,1 | 16,8 / 23,1 / 38,9 | 1 / 0 / 0 / 0 | 38,9 / 0 / 0 / 0 | 0 | 3718 |
| Sélection après 2 | 189 | 16,8 | 21,0 / 16,8 / 16,8 | 0 / 0 / 0 / 0 | 0 / 0 / 0 / 0 | 0 | 3454 |
| Sélection après 3 | 190 | 23,5 | 33,4 / 23,5 / 16,8 | 1 / 0 / 0 / 0 | 33,4 / 0 / 0 / 0 | 0 | 3605 |
| Docks avant 1 | 349 | 16,8 | 116,7 | 2 / 2 / 1 / 0 | 200,0 / 200,0 / 116,7 / 0 | 4 | 11782 |
| Docks avant 2 | 349 | 16,8 | 116,7 | 3 / 2 / 1 / 0 | 216,6 / 183,4 / 116,7 / 0 | 4 | 10980 |
| Docks avant 3 | 350 | 16,8 | 116,7 | 3 / 2 / 1 / 0 | 200,1 / 166,8 / 116,7 / 0 | 4 | 11344 |
| Docks après 1 | 355 | 16,8 | 66,7 | 2 / 1 / 0 / 0 | 99,9 / 66,7 / 0 / 0 | 1 | 10924 |
| Docks après 2 | 354 | 16,8 | 66,6 | 3 / 1 / 0 / 0 | 133,3 / 66,6 / 0 / 0 | 1 | 11568 |
| Docks après 3 | 355 | 16,8 | 66,6 | 2 / 1 / 0 / 0 | 99,9 / 66,6 / 0 / 0 | 1 | 12894 |

**Coût du plateau.** L’accueil arrive à 3 605 ms au lieu de 2 702 ms en médiane, soit 903 ms de plus. Entre le premier dessin et la révélation du menu, on passe de 141 à 974 ms. La compilation est déplacée derrière l’écran initial. Le temps cumulé avant l’accueil et pendant la pire image de la première sélection augmente d’environ 0,1 s. C’est un compromis pour éviter l’arrêt pendant un clic. Les joueurs qui ne passent pas par la sélection paient aussi ce coût s’ils ouvrent le menu. Le lancement direct en solo évite le plateau. Le préchargement des portraits en arrière-plan reste à 333 ms en médiane. Une quatrième vérification après correction donne trois pics de 16,8 ms.

**Coût du podium et des portraits.** La durée médiane du chargement de Docks passe de 11 344 à 11 568 ms (+224 ms), avec une dispersion trop forte pour isoler le coût du podium dans le total. La vue temporaire dessine le podium dans les images de préchauffage existantes. Un test Godot a retrouvé 19 textures en cache après destruction de la grille temporaire, puis zéro après libération des références. Le premier tableau passe à 33,2 / 33,4 / 33,3 ms. Il reste une liaison au podium et un arrêt de 66,7 / 66,6 / 66,6 ms. Les appels WebGL chronométrés ne suffisent pas à en expliquer toute la durée.

En dehors du tableau, deux essais après correction plus chargés (40 % et 29 % de CPU libre en médiane) ont atteint 83,4 et 99,2 ms au podium, sans dépasser 100 ms. Un autre passage avec une fréquence d’écran différente a donné 967 intervalles en 6 s et un maximum de 60,7 ms. Ces variations motivent les reprises à 60 Hz.

### Processeur ralenti et Firefox

| Parcours | Images | p99 (ms) | Pic(s) (ms) | Nombres | Cumuls (ms) | Liaisons | Chargement (ms) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Sélection ×4 avant | 190 | 250,0 | 1699,9 / 250,0 / 233,3 | 3 / 3 / 3 / 1 | 2183,2 / 2183,2 / 2183,2 / 1699,9 | 27 | 8529 |
| Sélection ×4 après | 190 | 83,4 | 100,0 / 50,0 / 83,4 | 3 / 2 / 0 / 0 | 233,4 / 183,4 / 0 / 0 | 0 | 9136 |
| Sélection ×6 avant | 192 | 333,3 | 1533,2 / 333,3 / 316,6 | 3 / 3 / 3 / 3 | 2183,1 / 2183,1 / 2183,1 / 2183,1 | 27 | 11267 |
| Sélection ×6 après | 191 | 83,3 | 116,7 / 83,3 / 83,3 | 3 / 3 / 1 / 0 | 283,3 / 283,3 / 116,7 / 0 | 0 | 12533 |
| Dérapages ×4 | 216 | 150,0 | 183,3 | 144 / 52 / 8 / 0 | 7739,1 / 4133,8 / 1116,6 / 0 | 0 | 11700 |
| Dérapages ×6 | 160 | 150,0 | 200,0 | 136 / 62 / 17 / 0 | 8450,3 / 5516,6 / 2150,0 / 0 | 0 | 11014 |
| Firefox, Docks après | 351 | 19,0 | 87,0 | 2 / 2 / 0 / 0 | 159,0 / 159,0 / 0 / 0 | 1 | 6765 |

Ces essais complémentaires sont des contrôles ponctuels. Format paysage 844 × 390 sous Chromium, processeur ralenti dès le démarrage pour la sélection, puis uniquement en jeu pour les dérapages avec pointeur tactile. À ×6 le menu coûte 1,27 s de plus et le premier choix reste à 117 ms. Firefox 162 sur PC indique « Radeon R9 200 Series, or similar », un identifiant imprécis. Après correction, le premier tableau y prend 72 ms et le podium 87 ms. Pas de comparaison avant/après Firefox.

## Autres essais ciblés

### Combat et sons

Sur Docks avec huit karts, une sonde temporaire a rejoué deux fois les 35 scènes de `formes_pouvoirs.gd` devant la caméra, avec les paramètres du préchauffage. Elle a ensuite lancé séparément les 59 bruitages et 32 fichiers de voix, deux fois chacun. Le son est resté coupé en sortie. Le temps maximal de création avec `lancer` et mise à jour immédiate atteint 2,1 ms pour les bulles. La récupération du flux, la création du lecteur et `play()` prennent au plus 1,6 ms. Aucun intervalle supérieur à 33 ms pendant les 182 lancements. Les voix sont déjà préparées par le jeu. Le premier `AudioStreamOggVorbis.load_from_buffer` de la musique de Docks dure 3,4 ms. Ces mesures n’isolent pas le décodage ultérieur dans le moteur audio.

| Sonde | Maximum au premier passage | Maximum au deuxième passage |
|---|---:|---:|
| 33 scènes dont explosion, éclatement, élimination, dégâts, mine et réapparition | 16,8 ms | 16,8 ms |
| Fenêtre de `brulure` | 50 ms | 16,7 ms |
| Fenêtre de `pot_pommes` | 16,7 ms | 50 ms |
| Temps de création de la scène la plus lente, bulles | 2,1 ms | 2,0 ms |
| 91 sons et voix | 16,8 ms | 19,3 ms |
| Temps de lancement du son le plus lent | 1,6 ms | 1,1 ms |
| Drone sur Docks | 29,2 ms | 16,7 ms |
| Sept ultimes en Course, Blocus 2 | 16,8 ms | 16,8 ms |

Les sept pouvoirs de Bataille et le tirage Aléatoire ont été appelés deux fois. La première séquence de combat a refusé dix tirs après la Knacki. Une seconde sonde a donc vidé les effets et rétabli les points de vie avant chaque essai. Sur Docks, dix des onze armes ont été consommées deux fois, avec 16,8 ms au plus hors drone. La mine et le pouvoir de GooGoo ont été refusés sur cette trajectoire. Sur Palais, chacun des deux a été accepté une fois sur deux. Les 36 essais sur cette carte restent sous 17 ms par image. En Course, les sept ultimes ont bien été acceptés deux fois, avec un coût d’appel maximal de 3,5 ms pour Margeniol. La Course possède sa propre liste d’objets et refuse plusieurs armes de Bataille. Les essais ne garantissent pas deux impacts réels par arme. Les traînées et effets d’écran n’ont pas tous été isolés.

Deux passages avec Vénérarbre ont confirmé l’activation, le tir et le retour au kart en moins de 17 ms par image. Les deux éliminations forcées d’un bot restent elles aussi sous 17 ms. Une fenêtre de réapparition atteint 33,3 ms après le podium. La pause et sa fermeture restent sous 17 ms. Les intervalles Godot de 268 et 285 ms pendant les deux pauses correspondent à la suspension volontaire de la simulation pendant laquelle le navigateur continuait à dessiner.

### Physique, rendu et réseau

Dans le profil CPU de 15 s sur Docks, Chromium passe 64,2 % du temps inactif et 0,1 % dans le ramasse-miettes JavaScript. Les deux pics à 50,1 ms coïncident avec le début et la fin du profil. Aucune preuve d’un arrêt périodique lié aux allocations. Ce profil ne sépare pas les allocations internes de Godot. Le parcours de combat de 41 s, sans profil CPU, a donné 2 443 intervalles, p99 de 16,8 ms et maximum de 133,4 ms. Six images dépassent 33 ms (366,7 ms cumulés), deux dépassent 50 ms (200 ms), une dépasse 100 ms, aucune ne dépasse 250 ms.

En dérapage forcé, 8 karts confirmés. À ×4, un intervalle Godot de 96,8 ms contient six pas dont 63,4 ms de scripts physiques et 5,8 ms dans le moteur physique. À ×6, on trouve sept pas sur 119,1 ms dont 81,5 ms de scripts et 4,1 ms de moteur. Les intervalles Godot et navigateur ont des bornes différentes. Le banc détaille les 40 premiers intervalles Godot de plus de 40 ms. Il montre le rattrapage sans identifier le déclencheur de chaque pic. Les premiers essais en charge avaient des p99 de 133 et 167 ms. Les reprises du tableau confirment la dégradation. En vitesse normale sur Docks, les scripts physiques représentent 1,76 ms en moyenne dans le parcours de combat. Aucune cadence physique, qualité ou règle de jeu modifiée.

### Salon, grille et fantômes

Sur Blocus 2, le banc réunit huit karts et quatre fantômes. Le nombre de pilotes est confirmé, la visibilité simultanée des douze modèles dans le champ reste à vérifier. Les deux appuis sur Tab dans le salon, puis E pour se déclarer prêt, précèdent la mise en grille d’une seconde. Un profil de la transition a chronométré la validation par médaille, 38,2 ms pour l’or, 36,3 pour l’argent, 50,1 pour le bronze et 29,5 pour le diamant. L’empreinte de piste parcourt les nœuds, leurs propriétés et les collisions.

| Parcours | Images | p99 (ms) | Pic(s) (ms) | Nombres | Cumuls (ms) | Liaisons | Chargement (ms) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Grille avant 1 | 568 | 16,8 | 233,4 | 2 / 1 / 1 / 0 | 266,7 / 233,4 / 233,4 / 0 | 1 | 16449 |
| Grille avant 2 | 565 | 16,8 | 216,7 | 2 / 1 / 1 / 0 | 250,1 / 216,7 / 216,7 / 0 | 1 | 16405 |
| Grille avant 3 | 563 | 16,8 | 516,7 | 4 / 2 / 2 / 1 | 799,8 / 733,3 / 733,3 / 516,7 | 7 | 16318 |
| Grille après 1 | 568 | 16,8 | 66,7 | 2 / 1 / 0 / 0 | 100,0 / 66,7 / 0 / 0 | 1 | 16789 |
| Grille après 2 | 562 | 16,8 | 466,7 | 4 / 2 / 1 / 1 | 599,9 / 533,3 / 466,7 / 466,7 | 7 | 16414 |
| Grille après 3 | 569 | 16,8 | 66,7 | 2 / 1 / 0 / 0 | 100,0 / 66,7 / 0 / 0 | 1 | 17391 |

Les pics de mise en grille sont de 216,6 à 233,4 ms avant correction et de 66,6 à 66,7 ms après, environ 2,4 s après le repère `jouable`. Les maxima de 516,7 et 466,7 ms du tableau complet surviennent environ sept secondes après la mise en grille. Le préchargement des quatre traces occupe 236,8 / 202,9 / 205,4 ms. L’écran de chargement complet passe de 16 405 à 16 789 ms en médiane. Les durées de chargement dépendent aussi de la charge des autres essais. Les quatre trajectoires restent actives après le départ. Une tentative initiale avant correction, avec seulement 37,5 % de CPU libre, avait atteint 283,3 ms. Elle a été refaite à charge moindre. Une sonde Godot locale sur deux départs successifs a vérifié que les quatre copies ont les mêmes données que les modèles, que leurs curseurs de lecture sont indépendants et que le changement du nombre de tours force le retour à la physique. Dans `modes/course/course.gd`, les seules modifications concernent la réserve de trajectoires et sa lecture dans `_preparer_trajectoires`. Le serveur dédié conserve le chemin d’origine. Ce point reste à tester sur le Pi.

Sur un passage distinct avant correction, la première ouverture du salon par Tab atteint 33,3 ms, la seconde reste sous 17 ms. Pendant les dix secondes qui suivent le départ, le p99 est de 16,8 ms et le pic de 66,7 ms. Quatre images dépassent 33 ms (166,6 ms au total), une dépasse 50 ms, aucune ne dépasse 100 ms. La pause prend 16,7 puis 16,7 ms, les scores 16,8 puis 33,3 ms, les résultats 66,7 puis 16,8 ms, la notification or 33,3 puis 16,8 ms, le record 16,8 puis 16,7 ms et la relance de manche 33,3 puis 16,8 ms. Les résultats ont demandé 24,8 ms dans `_remplir` au premier passage, puis 12,8 ms. Sur une première tentative plus chargée, la pause et la notification or avaient atteint 50 ms.

### Premier passage des fantômes sous les lampes

Le parcours de quatre secondes pouvait finir juste avant cet arrêt. Tous les nombres et cumuls du tableau de grille incluent les images de conduite observées avant la fin de chaque mesure. Un quatrième contrôle de la version sans réserve de trajectoires a reproduit une image de 500 ms, dont 416 ms dans les contrôles WebGL. Le tableau suivant reprend le même départ avec dix secondes de conduite au lieu de quatre. La réserve de trajectoires est active des deux côtés. Le lancement direct en solo évite le menu dans tous les tests de Course. Une sonde temporaire a conservé les sources GLSL associées à chaque liaison WebGL après l’entrée dans le salon. Sur le premier essai, le ralentissement survient 9,43 s après le repère `jouable`, environ quatre secondes après le départ. Parmi les six nouvelles variantes qui utilisent les lumières ponctuelles, deux portent les paramètres `repere_carrosserie` et `opacite_fantome` des shaders de médaille et de diamant. Le banc ne relève aucun nouvel effet à cet instant. Sur le deuxième passage, cinq variantes dont ces mêmes deux shaders déclenchent un arrêt de 366,6 ms.

| Parcours | Images | p99 (ms) | Pic(s) (ms) | Nombres | Cumuls (ms) | Liaisons | Chargement (ms) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Lampes avant 1 | 953 | 16,8 | 483,2 | 4 / 3 / 1 / 1 | 633,2 / 599,9 / 483,2 / 483,2 | 7 | 17151 |
| Lampes avant 2 | 902 | 16,8 | 366,6 | 4 / 3 / 1 / 1 | 516,8 / 483,5 / 366,6 / 366,6 | 6 | 16425 |
| Lampes avant 3 | 896 | 16,8 | 483,3 | 4 / 2 / 1 / 1 | 633,4 / 550,0 / 483,3 / 483,3 | 7 | 16579 |
| Lampes après 1 | 927 | 16,8 | 66,7 | 3 / 1 / 0 / 0 | 133,5 / 66,7 / 0 / 0 | 6 | 17226 |
| Lampes après 2 | 927 | 16,8 | 66,7 | 2 / 1 / 0 / 0 | 100,1 / 66,7 / 0 / 0 | 1 | 17364 |
| Lampes après 3 | 926 | 16,8 | 66,6 | 2 / 1 / 0 / 0 | 100,0 / 66,6 / 0 / 0 | 1 | 16960 |

Après correction, le maximum du parcours est la mise en grille, entre 66,6 et 66,7 ms. Les trois parcours passent de trois images au-dessus de 250 ms à aucune image au-dessus de 100 ms. La durée médiane du chargement passe de 16 579 à 17 226 ms (+647 ms). La vue temporaire sert déjà à compiler les variantes avec et sans lampe. Le correctif lui ajoute les matériaux actifs des karts fantômes, sans modifier ceux des modèles en course. Après correction, aucune des deux variantes de livrée n’est réapparue dans les journaux de liaison. Sur le premier essai, cinq autres liaisons à 13,1 s ont coïncidé avec une image de 33,4 ms. Cette préparation dépend de la présence des fantômes dans la scène au moment du préchauffage. Les essais concernent ici le solo.

### Arrivées et serveur local

Deux essais locaux avec Godot natif sans affichage à 60 Hz, WebSocket sur 127.0.0.1, Docks, sept bots et un premier client. Deux autres clients rejoignent puis quittent chacun leur tour. On mesure après l’arrivée du huitième kart, en laissant passer 100 ms. Au deuxième essai, le serveur a 874 intervalles de boucle principale (p99 17,4 ms, pire 18,2 ms), 898 pas physiques (p99 et pire 16,7 ms) et le client déjà présent 791 intervalles (p99 17,2 ms, pire 17,5 ms). Zéro dépassement des quatre seuils. Au premier essai plus chargé, le pire intervalle serveur atteint 34,8 ms, deux au-dessus de 33 ms pour 68 ms cumulés, aucun au-dessus de 50 ms. Les clients entrants ont chacun un intervalle proche de 0,5 s pendant leur propre démarrage. Godot signale des ressources encore en usage à la fermeture des processus de test.

Pour le client déjà présent, les 1 753 intervalles entre réceptions par kart ont un p99 de 51,5 ms et un maximum de 84,1 ms. Trois déplacements dépassent 2 m entre deux relevés, dont un de 84,7 m. Des téléportations et réapparitions sont possibles. Ces sauts sans image longue ne prouvent pas un défaut d’interpolation. Pas de test avec latence Internet, perte de paquets, arrivée sur un client Web avec rendu ni mesure du Raspberry Pi.

Une sonde locale sans affichage a appelé `charger_arene` successivement sur Docks, Mine, Docks et Mine. Durées synchrones de 17,2, 16,3, 14,1 et 10,7 ms. Cette mesure exclut le premier dessin et la préparation Web d’une autre arène. Deux relances de manche forcées en Bataille sont restées sous 17 ms.

## Pistes pour les FPS

Les chiffres donnent le temps occupé. Le gain réel doit être vérifié par un nouvel essai. Les postes se recouvrent. Les modifier toucherait à l’architecture ou au contenu du jeu.

| Priorité | Piste | Marge mesurée | Effort | Risque |
|---|---|---|---|---|
| 1 | Réduire les vérifications WebGL synchrones dans le moteur Web | Le profil CPU de 15 s sur Docks consacre 8,8 % du temps aux appels WebGL, dont 6 % dans `getParameter`, soit environ 1 ms par image à 60 Hz. | Élevé | Élevé, moteur personnalisé à maintenir |
| 2 | Profiler les tests de collision des karts et des pouvoirs en rattrapage | Sur Docks, les scripts physiques des karts et des pouvoirs prennent respectivement 0,80 et 0,66 ms par image à vitesse normale. | Élevé | Élevé, trajectoires et dégâts |
| 3 | Réutiliser les lignes du classement quand seuls les écarts changent | Le HUD occupe 0,58 ms par image en moyenne. Les lignes sont déjà comparées avant reconstruction. Le coût de 10 ms pour remplir le tableau avec les textures en cache est ponctuel. | Moyen | Moyen, vérifier les noms longs, rangs et ex æquo |
| 4 | Réduire le travail des pilotes animés éloignés | Les scripts des huit modèles prennent 0,17 ms par image, hors rendu et animation interne du moteur. | Moyen | Visible à l’écran, à valider avant tout changement |

## Rejouer

Godot 4.7.2, export Web release mono-thread Compatibility, Playwright 1.66 et Chromium 160 sous Linux, Ryzen 7 5800X3D, Radeon RX 6750 XT via ANGLE OpenGL ES. Les profils et tests de charge sont séparés des comparaisons. Vérifier `raf.renderer`. Le premier essai sans fenêtre utilisait SwiftShader et a été écarté. La machine est partagée avec l’audit de chargement et d’autres essais. Elle n’a jamais été réservée exclusivement à cette série. Contrôle avec `vmstat`, processus actifs et occupation GPU avant les séries, puis suivi du CPU pendant chaque passage. Répéter les passages perturbés et ne pas interpréter quelques millisecondes d’écart.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
mkdir -p "$XDG_DATA_HOME/godot/export_templates"
ln -s "$HOME/.local/share/godot/export_templates/4.7.2.stable" "$XDG_DATA_HOME/godot/export_templates/"
web="$(mktemp -d)"
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web "$web/index.html"
node outils/optimiser_web.cjs "$web"
for i in 1 2 3; do
  vmstat 1 3
  flock /tmp/googookart-banc.lock nice -n 10 node outils/banc_jeu.cjs web 1 "$web" --gpu --selection
  flock /tmp/googookart-banc.lock nice -n 10 node outils/banc_jeu.cjs web 6 "$web" --gpu --arenes docks --qualite 2 --sans-effets --variante tableaux
done
```

Le banc sert les fichiers locaux sans Brotli. Les mesures ont utilisé les mêmes transformations de `optimiser_web.cjs` en s’arrêtant avant la compression. Renseigner `NODE_PATH` si nécessaire et `DOCKS_CHROMIUM` pour imposer le binaire. Pour comparer à la référence `b8e83fa`, y reprendre `outils/banc_jeu.cjs`, `core/banc_jeu.gd` et le seul repère `BANC pilotes` dans `grille_depart.gd`. Pour isoler la grille, conserver les corrections du menu et du HUD et désactiver le préchargement des trajectoires puis le réactiver, sans préparer les matériaux des fantômes dans les deux cas. Pour le parcours long, conserver la réserve de trajectoires et comparer avec puis sans préparation des matériaux des fantômes. Pour le menu, retenir les trois pics de `raf.pics_ms` et le temps jusqu’à `raf.marques.menu_revele`. Pour la partie, rapprocher les pics des ouvertures à 1 et 2,5 s et du podium à 4 s. Les intervalles de navigation entre deux sélections sont exclus. L’ouverture très rapide avant la fin du préchargement peut encore lire des portraits à la demande.

Pour un contrôle rapide, toute sélection avec une nouvelle liaison WebGL ou une image de plus de 100 ms sur le PC de référence justifie une reprise. Même vérification si le podium dépasse 100 ms ou si le premier tableau dépasse 50 ms. Rejouer les autres parcours séparément, avec `r=4` puis `r=6` pour le processeur ralenti.

```bash
node outils/banc_jeu.cjs web 1 "$web" --gpu --selection --cpu-lent "$r" --resolution 844x390
node outils/banc_jeu.cjs web 9 "$web" --gpu --arenes docks --qualite 2 --resolution 844x390 --tactile --cpu-jeu "$r" --variante derapage_tous
node outils/banc_jeu.cjs web 10 "$web" --gpu --pistes blocus_2 --grille --qualite 2 --sans-effets
```

Réduire les dix secondes de Course à quatre pour reproduire le tableau de la mise en grille seule. Le parcours `--grille` inclut les images depuis le repère `jouable`, deux appuis sur Tab puis E pour se déclarer prêt. Vérifier `trajectoires = 4`, `pilotes` de taille 12, un pic sous 100 ms entre 2 et 3 s et la différence entre les repères `traces_fin` et `traces_debut`. Les sondes détaillées des armes, de l’audio, du réseau et de Firefox étaient temporaires. Elles ne font pas partie du banc livré.

Sur Windows avec ANGLE et Direct3D, les attentes de compilation du plateau, des effets et du podium sont les premières à revérifier. Une compilation plus lente amplifierait aussi le coût de la préparation initiale. Aucun chiffre Windows, téléphone réel ou Raspberry Pi n’a été extrapolé.
