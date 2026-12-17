# Empire Balzamik · La garnison du Grand Pic

[Le Grand Pic](../../../captures/course/empire/massif.jpg) · [Le bunker avant intégration](../../../captures/course/empire/bunker.jpg) · [Sélection dans la refonte](../../../captures/course/empire/empire-apres.jpg) · [Course dans Chromium](../../../captures/course/empire/empire-en-jeu.jpg) · [Scène Godot](../../../goo-goo-kart/modes/course/empire/empire.tscn) · [Source Blender](Empire.blend)

**3 374 m par tour, 134 portes, 2 tours proposés.** Le premier tour sert à reconnaître les sauts et les virages de la base. Pour une validation rapide, ajouter `--tours 1` à la commande.

```sh
godot --audio-driver Dummy --path goo-goo-kart -- --solo --mode course --piste res://modes/course/empire/empire.tscn --bots 1 --balade 0 --cylindree 300
```

## Les deux versants

La forme du [plan](croquis.jpg) est conservée à l’extérieur. L’emprise de la route d’ouest en est passe de 483 à 604 m. Le massif enneigé épouse les virages et soutient la chaussée à 80 cm sous sa surface. Les pilotis restent visibles sur le pont arrière et autour du tank. La voie de 24 m reprend la largeur de la Maison de Hmigo. Elle se resserre à 20 m dans le bunker.

Le départ suit le saut du tank, vers l’est. La grande courbe monte de 13 à 127 m sur la corniche du Grand Pic, qui culmine à 409 m. Deux vides de 14 m isolent une plateforme montante de 55 m. Les ondulations mènent au Petit Pic. Du repère 3 au 4, la route plonge de 208 à 156 m puis remonte à 240 m avec une pente maximale de 40,3°. La caméra prend de la hauteur à la bascule puis accompagne la pente de la remontée. Trois rangées de plaques turbo relancent le kart après l’épingle. Le 4 reste à l’ouest du Grand Pic, conformément au plan et à la face sud. Le dessin de derrière le place à l’opposé.

## La base militaire

La traversée intérieure passe de 524 à **1 140 m**, soit 34 % du tour. Les trois nouvelles galeries après le U du garde prolongent le croquis. Les sas, cloisons métalliques, plafonds nervurés et bandes de danger distinguent l’intérieur. La route tourne à angle droit avec des raccords de 20 m de rayon. Dans six virages, les murs intérieurs suivent désormais les glissières. Après le couloir de sport, la chute mène directement à une pente qui s’adoucit jusqu’à la sortie. À la rupture, le circuit encadre l’élan longitudinal pour rejoindre la pente 30 à 45 m plus loin, sans palier. La caméra s’incline avant la réception. La sortie longe le côté est de la boucle horaire du tank, puis la route revient par l’ouest et saute 24 m au-dessus de la sortie. Le portique à damier reprend les portraits et la devise du tableau. Les fanions rouges portent l’étoile de la chapka de Vinaigre. Dans la salle de sport, deux tortues font des pompes, une autre du développé couché et la dernière fait tourner la roue.

## Les treize postes de la garnison

Sur la première corniche, huit rangées de plaques turbo alternent avec huit zones de chute de rochers. Les plaques se décalent pour laisser une voie d’esquive. Chaque poste lâche un rocher toutes les 3,65 s. Trois ouvriers à la pioche détachent des rochers près du Petit Pic. Le garde lance des grenades autour de sa tour et le soldat du tank vise six emplacements de la boucle. Les positions et les instants de tir suivent un cycle indépendant du classement. Le kart peut esquiver à gauche ou à droite.

Le cercle rouge apparaît **2,15 s avant l’impact** et son anneau jaune se resserre. La zone active dure 0,46 s et mesure 3,25 m de rayon. Avec le réglage de base, un rocher paralyse pendant 0,28 s, une grenade pendant 0,32 s et un obus pendant 0,38 s. Le pilote dispose ensuite d’une protection contre les impacts répétés du décor pendant 1,1 s à compter du premier coup. Les projectiles en vol ne bloquent pas le kart.

## Mesures dans Godot 4.7.2

Bot seul, départ arrêté, graine 441, premier tour à 60 pas physiques par seconde. Le bot prend les huit turbos de la première montée. Les temps de montée sont mesurés jusqu’au pont à 631 m, avant et après l’ajout des turbos et des éboulis. Les trois dernières colonnes donnent les distances de réception en mètres au-delà du bord opposé.

| Cylindrée | Montée avant / après | Tour | Bunker | Portes | Replacements | Nord 1 | Nord 2 | Tank |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 300 cc | 25,73 / 22,52 s | 123,03 s | 38,98 s | 134/134 | 0 | 6,98 | 6,59 | 9,35 |
| 500 cc | 20,70 / 17,78 s | 97,77 s | 31,18 s | 134/134 | 0 | 7,16 | 6,67 | 9,57 |
| 1 000 cc | 14,93 / 12,33 s | 69,47 s | 22,53 s | 134/134 | 0 | 6,89 | 7,42 | 9,75 |

Sur ces trois tours, la réception finale laisse au moins 41,25 m avant la ligne, dont 25 m plats pour la grille de 17,90 m. Dans le puits, l’axe du kart garde au moins 9,25 m latéralement et 12,75 m devant lui avant de passer sous le linteau. Le plafond reste à 8,94 m ou plus au-dessus du point suivi, 70 cm au-dessus de l’axe du kart. Du col à la sortie, ce point reste entre 46 et 66 % de la hauteur d’écran sans obstacle détecté.

**Essais en conduite directe.** À plein gaz, sans aura au pied de la montée, le temps jusqu’au repère 4 passe de 5,58 à 4,72 s en 300 cc, de 4,47 à 3,70 s en 500 cc et de 3,20 à 2,57 s en 1 000 cc. Le recul minimal au milieu de la pente passe de 5,24 à 8,44 m. Sur douze passages du puits en ligne droite, à faible vitesse, à plein gaz, avec turbo seul ou avec turbo et aura maximale, les karts retrouvent la route sur une pente de 35,2 à 37,2° après 0,88 à 1,33 s de chute. Aucun rebond ni replacement. Sous les 95 m d’altitude et jusqu’à la fin de la réception, la variation maximale d’inclinaison de la caméra passe de 10,1° à 2,19° par pas physique.

**Turbo du puits.** Le premier contact avec la pente donne jusqu’à 2,5 s de turbo. La durée diminue à haute vitesse selon la cylindrée et l’aura. Le frein coupe la poussée. Une seconde après la réception, à plein gaz et sans aura, la vitesse passe de 38,2 à 50,2 m/s en 300 cc, de 47,4 à 61,6 m/s en 500 cc et de 64,7 à 81,0 m/s en 1 000 cc. Sur les douze passages, le turbo cesse au moins 21 m avant le virage du tank.

**Dérapage.** En descente, l’adhérence au sol est suspendue pendant le premier pas du petit saut. Le modèle accentue le mouvement des roues sur les pentes. Trente essais avec et sans turbo dans le col, la galerie, le tunnel et sur le plat confirment un décollage suivi d’un dérapage. La roue la plus proche du sol gagne au moins 23 cm de hauteur par rapport à sa position avant le saut.

**Figures.** Sur les deux sauts du nord et celui du tank, appuyer sur Espace jusqu’à 0,30 s avant le décollage ou 0,25 s après. Traverser l’anneau et atterrir sans heurter de mur rapporte 20 points d’aura et un turbo. Le barème habituel s’applique aussi en cas d’échec, avec une perte de 15 points. Les 27 essais de figure réussissent, dont neuf à aura maximale.

**Audit des sols.** L’audit générique échoue sur les quatre vides prévus, avec 10 865 points sans sol sur 345 876. [L’audit local](audit.gd) applique les mêmes sondes hors de ces quatre intervalles. Aucune anomalie sur 335 011 points, 142 appuis confirmés pour la grille et les retours, glissières des deux côtés aux 134 portes. Un balayage complémentaire vérifie les décors statiques et les parois. Les 39 plaques turbo dépassent du sol aux quatre coins et suivent l’axe de la piste à 0,24° près. Une sonde tous les 25 cm le long des glissières du bunker ne relève aucune intersection avec les murs. Les treize postes passent chacun le contrôle de l’annonce, de l’esquive, de l’impact et de la protection dans les trois cylindrées. L’audit générique ne vérifie pas l’épaisseur sur ce circuit.

Les sauts en biais, le freinage au bord du puits, les contacts entre pilotes, la synchronisation en réseau et le rendu Web restent à éprouver. [Reconstruction et commandes de mesure](COMMANDES.md).
