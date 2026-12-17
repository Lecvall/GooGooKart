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

Les menus Course, Speedrun et Classements proposent uniquement 300, 500 et 1000 cc.
Le 300 cc utilise un facteur 2,0 par rapport aux statistiques standard de Bataille ;
500 et 1000 cc conservent leurs facteurs 2,5 et 3,5. Vitesse, accélération, freinage,
turbo et gravité suivent ce facteur ; braquage, adhérence, saut et durées de dérapage
suivent sa racine selon les réglages de `cylindree.gd`.
Une ancienne sélection (50, 100, 150, 200 ou 250 cc) ou une valeur inconnue reçue
par le menu, la CLI ou le chargement réseau revient à 300 cc. La cylindrée n'est
pas enregistrée dans `pilote.cfg` : un nouveau menu commence toujours à 300 cc.

| Argument serveur | Valeur par défaut |
| --- | --- |
| `--cylindree N` | 300cc par défaut (300, 500 ou 1000 uniquement). Le serveur simule les commandes et impose la classe à tous les pilotes. |
| `--bot-or` | Désactivé. En Course, un des bots devient le Bot or. Il compte dans `--bots` et cède sa place aux humains. Avec zéro bot, cette option en ajoute un. |
| `--tours N` | Valeur de la piste (3) |
| `--balade N` | 10 secondes entre « tous prêts » et la mise en grille (0 : pas de balade, départ direct) |
| `--delai-arrivee N` | 30 secondes |
| `--arret N` | 2 secondes sur place après destruction, et plafond des paralysies |
| `--points 10,8,6,5,4,3,2,1` | Barème indiqué pour les huit rangs |
| `--sans-rattrapage` | Retire les cubes et le panneau d’objet. Les ultis Course restent disponibles. |
| `--statut chemin.json` | Écriture facultative de l’état du serveur |

Vérifications ciblées depuis la racine du dépôt, après import des ressources :
`python3 -m unittest salons.test_lobby`, `python3 outils/essai_options_cylindree.py`
et `godot --headless --path goo-goo-kart -s tests/essai_reglages_cylindree.gd`.
Le test CLI lance des processus successifs, sans import global. Les menus se
vérifient avec `tests/essai_grille_depart.gd` et `tests/essai_navigation_menu.gd`
dans un `XDG_DATA_HOME` temporaire.

## Bot or et trajectoires optimisées

Le fantôme conserve les statistiques standard de sa cylindrée. Il traverse les karts et les projectiles, sans consommer les cubes ni déclencher de pouvoir. Les volumes de piste détectent aussi son calque (valeur 4). Le serveur applique ses commandes à 60 Hz, mesure ses portes, son meilleur tour et son temps total comme pour tous les pilotes. Le score de chaque concurrent figure dans le bilan commun. Un pilote n'ayant pas fini est non classé, mais garde son meilleur tour complet. Seuls les humains alimentent les records Speedrun.

Battez le Bot or en 1000cc sur tous les circuits pour obtenir la peinture or dans le choix du pilote en réseau. Consultez [le guide du défi](../../../salons/SPEEDRUN.md) pour le stockage et les vérifications.

### Régénération

Les traces 1000 cc des deux premières cases sont issues de l'[évolution locale par secteurs](../../bots/tas/LISEZMOI.md). Ce guide donne les mesures avec un joueur, les commandes de reprise et les essais de perturbation. Régénérez les traces du circuit concerné après un changement de physique, de piste, de tremplins, de grille, de collisions ou de portes. Les autres cylindrées gardent le pilote autonome.

Depuis `goo-goo-kart/`, ces deux commandes vérifient le même parcours, d'abord en nombre de pas puis au chronomètre du serveur. Le second essai laisse passer le décompte complet.

```sh
nice -n 12 godot --headless --fixed-fps 10 -s tests/tas.gd -- hmigo --verifier
nice -n 12 godot --headless --max-fps 120 -s tests/tas.gd -- hmigo --reel
```

En cas d'écart, le bot reprend le volant avec les réglages du secteur ou un profil plus prudent sur le pont, la piste étroite et la boucle magnétique. Il recale sa progression dans le secteur et le tour validés sans imposer de position ni de vitesse. Le test `--ecart` vérifie le recours à ce pilote et le retour en fin de trace après un décalage latéral de 4,5 m.

## Objets de rattrapage

En Course, le créateur du salon peut désactiver les objets dans Options (`rattrapage` dans l'annuaire, `--sans-rattrapage` sur le serveur). Le Speedrun les désactive toujours. Le Bot or ne participe ni au tirage ni au ciblage. Le premier laisse les cubes en place. Chaque autre pilote peut prendre un objet à la fois. Un cube revient après 0,35 s de simulation.

Pour une nouvelle piste, réglez `rangees` sur le Path3D de `piste.gd` avec deux à quatre fractions du tour. Pour placer une rangée à la main, ajoutez trois Marker3D au groupe `points_cubes` avec des noms uniques sur la piste, à 0,5 m de hauteur selon le Y local. Le Circuit GooGoo utilise cette méthode. Les pistes magnétiques utilisent la normale de la courbe.

Le serveur convertit la distance au premier en secondes à la vitesse maximale du kart. Il tient compte des tours complets. La place relative vaut (rang − 1) / (nombre de concurrents − 1). Le premier seuil satisfait dans ce tableau s'applique. Les poids sont dans `rattrapage.gd`, tableau `POIDS` du palier 0 au palier 3.

| Seuil | Turbo | Triple turbo | Aspiration | Pop-ups | Bouclier | Mine glitch | Crâne FAAAH | Drone |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Premier ou seul | 0 % | 0 % | 0 % | 0 % | 0 % | 0 % | 0 % | 0 % |
| 3 · retard ≥ 3 s | 0 % | 50 % | 15 % forte | 15 % | 0 % | 0 % | 5 % | 15 % |
| 2 · place ≥ 75 % ou retard ≥ 1,5 s | 10 % | 30 % | 20 % forte | 15 % | 5 % | 0 % | 5 % | 15 % |
| 1 · place ≥ 40 % ou retard ≥ 0,75 s | 25 % | 10 % | 20 % | 10 % | 10 % | 10 % | 5 % | 10 % |
| 0 · autres poursuivants | 40 % | 0 % | 10 % | 10 % | 15 % | 15 % | 5 % | 5 % |

La salve de pop-ups, le bouclier, la mine glitch, le Crâne FAAAH et le drone de combat sont ceux de la Bataille, déclenchés tels quels par `pouvoirs.gd`. La salve et le drone visent les pilotes devant. Leurs dégâts paralysent comme tout coup de Course. Un objet refusé à l'activation, par exemple une mine en plein saut, reste en main.

Sans cible accessible au tirage (sillage pour l'aspiration, pilote devant pour la salve et le drone), l'objet devient un turbo aux paliers 0 et 1, un triple turbo aux paliers 2 et 3. Si la cible disparaît avant activation, le joueur conserve l'objet pendant au moins 5 s après le tirage. Au-delà, sans sillage, il reçoit un turbo. Une charge de turbo dure 1,45 s divisée par la racine du facteur de cylindrée. Appuyez sur Objet après chaque poussée pour utiliser la charge suivante.

L'aspiration dure au plus 3,2 s et porte à 24 m multipliés par la racine du facteur de cylindrée. Elle relève le plafond de vitesse de 30 % ou 42 % et rapproche latéralement le kart du sillage. Le frein reste prioritaire. Le serveur vérifie la visibilité, les orientations et la branche de piste à chaque pas.

Pour reproduire les mesures, lancez `nice -n 10 godot --headless --fixed-fps 60 -s tests/mesure_rattrapage.gd` dans `goo-goo-kart`. Chaque circuit est parcouru sur un tour avec trois bots (difficile, normal et facile dans l'ordre de grille). Les essais 0 et 1 partent ensemble avec deux graines différentes. Les essais 2 et 3 reprennent ces graines avec 2 et 4 secondes de retard pour le deuxième et le troisième. Les temps sont mesurés en pas physiques, indépendamment de la vitesse de calcul.
