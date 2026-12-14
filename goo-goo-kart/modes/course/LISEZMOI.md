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
| `--ponderation` | Désactivé. Ajoute 0,5 au poids du turbo et de la salve par adversaire actif devant. |
| `--statut chemin.json` | Écriture facultative de l’état du serveur |
