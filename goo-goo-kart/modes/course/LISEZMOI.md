# Créer une piste

1. Dupliquez `piste_base.tscn`, ou dupliquez `piste_test.tscn` pour partir d’un exemple roulant. Gardez le script de la racine Path3D. Si plusieurs scènes partagent une courbe externe, rendez-la unique avant de la modifier.
2. Dans la vue 3D, placez le premier point sur la ligne de départ, à la hauteur du sol. Tracez la ligne médiane dans le sens de conduite et fermez la Curve3D. Ajustez les poignées. Prévoyez une vingtaine de mètres derrière la ligne pour la grille.
3. Réglez **Largeur**, **Espacement** et **Tours** sur la racine. Le tracé se régénère à l’édition. Le bouton **Régénérer les repères** permet de le recalculer. La ligne blanche lance chaque tour, les traits jaunes doivent être franchis dans l’ordre et dans le sens de la course. Les avertissements de la racine signalent les erreurs.
4. Saisissez les abscisses des **Rangées** en fractions du tour (0,25 = un quart du parcours). Chaque rangée place trois cubes sur la largeur. Instanciez `plaque_turbo.tscn`, `zone_hors_piste.tscn` et `zone_chute.tscn` selon les besoins. Adaptez leurs volumes à la chaussée. Orientez l’avant local (−Z) de chaque plaque turbo dans le sens de la course pour guider les chevrons.
5. Ajoutez la chaussée et ses collisions sur la couche 1, l’éclairage et les décors. Sur la piste de test, le ruban est visuel et le plateau plat porte les karts. Dans une piste à étages, espacez les branches proches pour que la projection sur la courbe reste sans ambiguïté.
6. Lancez le serveur ci-dessous. Les clients rejoignent normalement et chargent la scène indiquée par le serveur. Incluez la scène dans le même export côté serveur et clients.

Sur La Voie Lardon, `voie_lardon/nebuleuse.tscn` éclaire les deux faces de la boucle avec une étoile et un rebond sans ombres. Le shader du ciel garde le panorama sombre à l’écran et représente la lumière renvoyée par le ruban dans la cubemap des reflets. Vérifiez le Bot or et Carbo-man en glissade à 90 m et à 620 m, où la gravité est inversée.

Depuis la racine du dépôt :

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --mode course --piste res://modes/course/piste_test.tscn
godot --path goo-goo-kart -- --rejoindre 127.0.0.1 --pseudo Camille
```

Deux joueurs ouvrent une balade sans limite de temps : chacun roule librement sur la carte, sans objets ni chrono. La touche Objet (E, Ctrl, LB) signale qu’on est prêt, et un second appui annule. Quand tous les joueurs humains sont prêts, un décompte de 10 secondes commence. Il s’arrête si un joueur annule ou si un nouveau arrive. Des bots seuls partent sans balade. À la fin du décompte, tous rejoignent la grille pour le compte à rebours de 3 secondes. Les arrivées tardives attendent la manche suivante. Les temps utilisent l’horloge monotone du serveur. Un kart en chute ou éloigné de plus d’une largeur du tracé revient au dernier passage, de même qu’avec la touche de replacement. Sur les pistes classiques, **Marge replacement** ajoute une tolérance latérale sans déplacer les portes, la grille ni les cubes. Le Blocus 2 réserve ainsi 1,5 m de plus pour les places de parking. Après le premier arrivé, les autres disposent de 30 secondes. Les coups ne retirent pas de PV : ils paralysent le kart en proportion des dégâts (35 PV = 35 % de l’arrêt de destruction, soit 0,7 s par défaut). Les paralysies se cumulent jusqu’à cet arrêt. Un coup de 100 PV ou plus détruit le kart. Un abandon vaut zéro point. Les résultats restent visibles 10 secondes.

## La Voie Lardon

Le circuit de Carbo-man forme un huit de 904 m, avec deux niveaux au croisement et une section où les karts roulent à l’envers. L’option **Gravité piste** oriente le kart et les repères selon l’inclinaison de la courbe. Pour lancer la course en solo avec trois bots depuis la racine du dépôt :

```sh
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/voie_lardon/voie_lardon.tscn --bots 3
```

En réseau, passez le même chemin à `--piste` au lancement du serveur.

| Argument serveur | Valeur par défaut |
| --- | --- |
| `--cylindree N` | 150cc (50, 100, 150, 200, 500 ou 1000). Le serveur simule les commandes et impose la classe à tous les pilotes. |
| `--bot-or` | Désactivé. En Course, un des bots devient le Bot or. Il compte dans `--bots` et cède sa place aux humains. Avec zéro bot, cette option en ajoute un. |
| `--tours N` | Valeur de la piste (3) |
| `--balade N` | 10 secondes entre « tous prêts » et la mise en grille (0 : pas de balade, départ direct) |
| `--delai-arrivee N` | 30 secondes |
| `--arret N` | 2 secondes sur place après destruction, et plafond des paralysies |
| `--points 10,8,6,5,4,3,2,1` | Barème indiqué pour les huit rangs |
| `--sans-rattrapage` | Retire les cubes et le panneau d’objet. Les ultis Course restent disponibles. |
| `--statut chemin.json` | Écriture facultative de l’état du serveur |

## Bot or et trajectoires optimisées

Le fantôme conserve les statistiques standard de sa cylindrée. Il traverse les karts et les projectiles, sans consommer les cubes ni déclencher de pouvoir. Les volumes de piste détectent aussi son calque (valeur 4). Le serveur applique ses commandes à 60 Hz, mesure ses portes, son meilleur tour et son temps total comme pour tous les pilotes. Le score de chaque concurrent figure dans le bilan commun. Un pilote n'ayant pas fini est non classé, mais garde son meilleur tour complet. Seuls les humains alimentent les records Speedrun.

Battez le Bot or en 1000cc sur tous les circuits pour obtenir la peinture or dans le choix du pilote en réseau. Consultez [le guide du défi](../../../salons/SPEEDRUN.md) pour le stockage et les vérifications.

### Régénération

Après modification d'une courbe, de la grille, des collisions, des plaques, des portes ou de la physique, régénérez le fichier 1000cc du circuit concerné. De 50 à 500cc, le Bot or garde son pilote autonome sans TAS. Depuis `goo-goo-kart/`, avec le même Godot que le serveur et les ressources importées, exécutez séquentiellement les commandes ci-dessous. Remplacez `hmigo` par `googoo`, `voie_lardon` ou `blocus_2` selon le cas.

```sh
nice -n 10 timeout 900 godot --headless --fixed-fps 10 -s tests/tas.gd -- hmigo
nice -n 10 timeout 300 godot --headless --fixed-fps 10 -s tests/tas.gd -- hmigo --verifier
nice -n 10 timeout 300 godot --headless --fixed-fps 10 -s tests/tas.gd -- hmigo --ecart
```

Le rendu à 10 images/s groupe six pas de physique par image. Le chronomètre de comparaison utilise le nombre de pas, indépendamment de la charge de la machine. Le générateur rejoue le circuit complet depuis la première case avec plusieurs réglages de corde, d'anticipation, d'entrée en dérapage et de palier de sortie. Il élimine les essais avec replacement ou plus lents que le meilleur temps et conserve les commandes, les positions de référence et les indices de passage dans `bots/tas/<circuit>_1000.res`. Versionnez ces ressources avec la modification de piste.

Le pilote recale la lecture dans le secteur et le tour validés par le serveur. Il corrige la direction selon l'écart latéral et son évolution. Au-delà de quatre mètres, en cas de cap incompatible ou en l'absence de trace, le pilote autonome reprend la main jusqu'à pouvoir raccrocher. La trace ne fixe jamais la position du kart.

Le test `--verifier` exige le même nombre de pas que la trajectoire, sans replacement ni pilotage de secours. Le test `--ecart` décale le kart de 4,5 m au départ et exige que le pilote de secours intervienne, que le kart raccroche la trajectoire et qu’il termine sans replacement.

## Objets de rattrapage

En Course, le créateur du salon peut désactiver les objets dans Options (`rattrapage` dans l'annuaire, `--sans-rattrapage` sur le serveur). Le Speedrun les désactive toujours. Le Bot or ne participe ni au tirage ni au ciblage. Le premier laisse les cubes en place. Chaque autre pilote peut prendre un objet à la fois. Un cube revient après 0,35 s de simulation.

Pour une nouvelle piste, réglez `rangees` sur le Path3D de `piste.gd` avec deux à quatre fractions du tour. Pour placer une rangée à la main, ajoutez trois Marker3D au groupe `points_cubes` avec des noms uniques sur la piste, à 0,5 m de hauteur selon le Y local. Le Circuit GooGoo utilise cette méthode. Les pistes magnétiques utilisent la normale de la courbe.

Le serveur convertit la distance au premier en secondes à la vitesse maximale du kart. Il tient compte des tours complets. La place relative vaut (rang − 1) / (nombre de concurrents − 1). Le premier seuil satisfait dans ce tableau s'applique. Les poids sont dans `rattrapage.gd`, tableau `POIDS` du palier 0 au palier 3.

| Seuil | Turbo | Triple turbo | Aspiration |
|---|---:|---:|---:|
| Premier ou seul | 0 % | 0 % | 0 % |
| 3 · retard ≥ 3 s | 0 % | 75 % | 25 % forte |
| 2 · place ≥ 75 % ou retard ≥ 1,5 s | 15 % | 50 % | 35 % forte |
| 1 · place ≥ 40 % ou retard ≥ 0,75 s | 45 % | 20 % | 35 % |
| 0 · autres poursuivants | 85 % | 0 % | 15 % |

Sans cible accessible au tirage, l'aspiration donne un turbo aux paliers 0 et 1, un triple turbo aux paliers 2 et 3. Si la cible disparaît avant activation, le joueur conserve l'aimant pendant au moins 5 s après le tirage. Au-delà, sans sillage, il reçoit un turbo. Une charge de turbo dure 1,45 s divisée par la racine du facteur de cylindrée. Appuyez sur Objet après chaque poussée pour utiliser la charge suivante.

L'aspiration dure au plus 3,2 s et porte à 24 m multipliés par la racine du facteur de cylindrée. Elle relève le plafond de vitesse de 30 % ou 42 % et rapproche latéralement le kart du sillage. Le frein reste prioritaire. Le serveur vérifie la visibilité, les orientations et la branche de piste à chaque pas.

Pour reproduire les mesures, lancez `nice -n 10 godot --headless --fixed-fps 60 -s tests/mesure_rattrapage.gd` dans `goo-goo-kart`. Chaque circuit est parcouru sur un tour avec trois bots (difficile, normal et facile dans l'ordre de grille). Les essais 0 et 1 partent ensemble avec deux graines différentes. Les essais 2 et 3 reprennent ces graines avec 2 et 4 secondes de retard pour le deuxième et le troisième. Les temps sont mesurés en pas physiques, indépendamment de la vitesse de calcul.
