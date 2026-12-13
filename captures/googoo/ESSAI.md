# Circuit GooGoo

Le [plan](plan.png) suit le croquis dans le sens horaire. Depuis le [départ](depart.png) à gauche, face au nord, la [grande courbe](courbe.png) sous les lampions rejoint [l'allée de la pagode](allee.png). La chaussée passe de 13 à 38 m dans la [plaine](plaine.png) avec trois rampes, trois accélérateurs et plusieurs trajectoires. Le retour par le sud mène au sanctuaire.

## Passage du sanctuaire

- [Tour 1](tour-1.png). La [grille](grille.png) ferme le détour. Le portique et les chevrons conduisent à la [passerelle](pont.png). Un quatrième turbo se trouve sur le bois.
- [Tour 2](tour-2.png). Le passage en tête déclenche l'éruption. Les cinq premières flaques se développent en décalé, la passerelle reste ouverte.
- [Tour 3](tour-3.png). Dès le passage du premier kart, la grille se retire et les chevrons indiquent la [déviation](deviation.png). Six autres [flaques](acide.png) apparaissent. La barrière d'entrée du pont attend au moins trois secondes et le dégagement de la zone d'accès. Le serveur conserve le tablier jusqu'à la sortie du dernier kart engagé. À 13 secondes, il replace les éventuels karts immobilisés sur leur dernière porte commune. Pendant la [fonte](fonte.png), les culées fixes portent les deux barrages. La nouvelle manche rétablit le jardin, le pont et la grille.

Les vues de poursuite utilisent le kart standard et KartCamera à 11,90 m/s, sans interface. Le script initialise chaque secteur et son état puis laisse rouler le kart. Les cubes distribués par Partie sont absents de ces vues de la piste seule. Les deux vues hautes montrent le tracé et le détail de la dissolution.

## Mesures locales

Godot 4.7.2, rendu natif Compatibility. Le test physique distinct des captures fait rouler Rémy Gerbe-bille à 60 % de gaz avec la graine 441. Le bot franchit les neuf portes par tour sans replacement et termine en 174,65 s simulées. La courbe de référence mesure 497,89 m avec le détour de 60,12 m. La passerelle mesure 74,42 m. Les temps ci-dessous incluent les raccords jusqu'aux deux portes communes.

| Tour | Trajet | Temps entre les portes 7 et 8 |
| --- | --- | ---: |
| 1 | Passerelle | 8,567 s |
| 2 | Passerelle | 8,567 s |
| 3 | Déviation | 8,317 s |

- 4 296 sondages du sol sur trois lignes espacés de 40 cm au plus, sans trou détecté. Contrôle du dégagement par rapport aux grilles et des deux extrémités de chaque porte.
- Le ralentissement et la bordure partagent le même polygone. Les 792 sommets des onze contours à taille maximale tombent sur la chaussée. Le test contrôle aussi l'effet à 99,5 % et 100,5 % de chaque rayon et les sommets des bulles.
- Le test de fermeture couvre un retardataire au tour 1, l'entrée occupée, la jonction, le rejet d'un passage sous la porte, l'évacuation et la remise à zéro.
- Le banc WebSocket natif vérifie la grille, les signaux, les collisions, le turbo et l'acide sur serveur et clients. Le premier client observe notamment la déviation ouverte avant fermeture et le pont encore porteur derrière le barrage. Le second arrive après la fonte. Les deux voient la nouvelle manche.
- Godot signale encore des objets et des ressources en usage à la fermeture des bancs de Partie. Les performances Web et mobile restent à mesurer.

## Reproduction depuis la racine

```sh
godot --path goo-goo-kart -- --solo --mode course --piste res://modes/course/googoo/googoo.tscn --bots 3
godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_googoo.gd -- --mode course --piste res://modes/course/googoo/googoo.tscn --bots 1
godot --disable-vsync --fixed-fps 60 --resolution 1280x720 --path goo-goo-kart -s res://tests/capturer_googoo.gd -- /tmp/captures-googoo
```

Lancer les trois processus WebSocket dans des terminaux distincts avec le même port disponible. Lancer le dernier après le message « CLIENT TARDIF » du serveur.

```sh
GOOGOO_PORT=24894 godot --headless --path goo-goo-kart -s res://tests/essai_googoo_reseau.gd -- --serveur-essai --mode course --piste res://modes/course/googoo/googoo.tscn
GOOGOO_PORT=24894 godot --headless --path goo-goo-kart -s res://tests/essai_googoo_reseau.gd
GOOGOO_PORT=24894 godot --headless --path goo-goo-kart -s res://tests/essai_googoo_reseau.gd -- --tardif
```
