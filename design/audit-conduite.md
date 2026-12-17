# Audit de conduite des six circuits

## Corrigé · Le Grand Tirage

Quatre îlots ajoutaient un deuxième mur devant la glissière, dans les virages. Les rayons mesuraient jusqu’à **2,148 m pris sur la voie**. Le chanfrein de la glissière était dessiné en deux pans, avec une collision en un seul plan qui passait sous le profil visible. `asphalte.gdshader` colore la chaussée à partir de ses UV.

Dans [viaduc.gd](../goo-goo-kart/modes/course/aleatoire/viaduc.gd), j’ai supprimé le recouvrement des îlots et utilisé les mêmes sommets pour la glissière visible, son chanfrein et les collisions. Le profil de **0,70 m** se développe vers l’extérieur du bord. Le même ruban construit la chaussée et les deux glissières, avec une section tous les **0,60 m** environ et une tangente calculée sur la courbe. L’axe du circuit mesure toujours **1 058,35 m** et les glissières encadrent une voie nominale de **14 m**. Sur les **2 118** stations des deux côtés, les rayons trouvent tous une paroi et le retrait maximum vers la voie est de **1,9 mm**.

| Ancien îlot | Coordonnées du contact mondial (X, Y, Z) |
|---|---|
| 391 m, droite | (221,143 ; 3,239 ; −119,970) |
| 597 m, gauche | (96,360 ; 0,857 ; 27,420) |
| 743 m, droite | (160,033 ; 5,240 ; 135,489) |
| 922 m, droite | (15,594 ; 2,859 ; 128,327) |

| Avant, à 389 m | Après, à 389 m |
|---|---|
| ![L’îlot empiète sur la voie](audit-conduite/tirage-avant.jpg) | ![La glissière suit le bord de la chaussée](audit-conduite/tirage-apres.jpg) |

L’essai solo du Grand Tirage à 300 cc a contrôlé la chaussée, les glissières, les 135 portes pour chaque kart, les sauts, la relance, la chute et les plaques turbo. Avec la réaction ci-dessous, le pilote automatique a aussi bouclé un tour complet au contact de chaque glissière à 300 cc. Son centre est resté à 0,78 m au plus de la ligne visée, située à 0,44 m de la glissière. Les essais locaux à 500 et 1000 cc sont détaillés dans le relevé. Il reste 22 arrêts nets, concentrés autour de contacts au sol ou de contacts simultanés avec le sol et le mur, dont un au mètre 337 à 1000 cc. [Capture du cas résiduel](audit-conduite/tirage-restant-m337.jpg).

## À décider · Le frottement et la glisse au contact

Sur GooGoo, à la jonction de deux pans de la bordure du jardin, Godot/Jolt annulait déjà la vitesse tangentielle dans `move_and_slide()`. Au mètre 26, à 500 cc, les deux normales étaient presque parallèles et l’incidence était d’environ 2,4°. Dans [kart.gd](../goo-goo-kart/karts/kart.gd), quand la vitesse s’effondre au contact rasant d’une paroi fixe, le kart reprend 90 % de sa vitesse tangentielle avec un léger angle vers la voie, si la capsule a la place de continuer. Un frottement léger agit aussi sous le seuil du rebond. Le choc de face a produit exactement la même trace dans l’essai.

| GooGoo, test de 0,5 s à 500 cc | Avant | Avec la correction |
|---|---:|---:|
| Vitesse au pas de l’accrochage | 33,75 → 0,00 m/s | 30,10 → 27,09 m/s |
| Distance dans le sens de la voie, au ras du mur | 7,52 m | 12,54 m |
| Distance sur la voie libre, sans contact | 17,50 m | 17,50 m |

Au Grand Tirage à 300 cc, avec le même pilote et les gaz à fond, les tours au contact prennent **42,13 s** à gauche et **37,07 s** à droite. Les trois lignes sans contact prennent 38,92 s, 37,62 s et **36,30 s**. La meilleure ligne libre garde **0,77 s** d’avance sur le meilleur tour au contact.

| Avant, après dix pas de simulation | Après, au même pas |
|---|---|
| ![Kart arrêté à la jonction de GooGoo](audit-conduite/rasant-avant.jpg) | ![Le kart conserve sa vitesse à la jonction](audit-conduite/rasant-apres.jpg) |

La modification de conduite tient dans `karts/kart.gd`. La comparaison avec `equilibrage-course` donne une fusion textuelle sans conflit. Le changement de géométrie est dans `viaduc.gd`, hors des fichiers de `grand-tirage-anime`. Le décor animé retrouve toujours le nœud `Viaduc/Chaussée` et les paramètres `rive` et `tour`. Les captures montrent le visuel du worktree d’audit.

## À retoucher à la main

Le mètre est la distance au départ dans le sens du circuit. La bille orange des captures repère le point mesuré. Les intervalles regroupent des lancements proches et répétés. Le [relevé complet](audit-conduite/releves.jsonl.gz) contient les positions 3D, les cylindrées, le dérapage, les normales et le corps touché pour chaque signalement du banc.

| Circuit et endroit | Position mondiale (X, Y, Z) et retouche conseillée |
|---|---|
| **Circuit GooGoo**, entrée de virage m 26 gauche | (−70,045 ; 0,001 ; −51,202). Raccorder les pans de `BorduresDuJardin` par une face intérieure continue. La reprise de glisse règle le cas mesuré. [Capture](audit-conduite/rasant-avant.jpg). |
| **Circuit GooGoo**, m 413 à 418, puis m 449 à 461 | (−42,622 ; 0,008 ; 51,424) près de `GrilleDuSanctuaire`, et (−63,651 ; 0,001 ; 24,817) au bord gauche. Les contacts peuvent devenir frontaux. Vérifier la jonction avec la grille fermée et arrondir les extrémités de bordure qui donnent sur la voie. [Grille](audit-conduite/googoo-grille-m418.jpg) et [bordure](audit-conduite/googoo-bord-m449.jpg). |
| **Maison de Hmigo**, deux liaisons de niveau m 354 à 413 et m 546 à 613 | (−68,500 ; 5,438 ; −60,320) et (45,511 ; −11,853 ; −88,478). Soulèvements dans la pente et arrêts aux jonctions de `Planchers` et `Collisions`. Vérifier l’alignement longitudinal des planchers jusque sous le mur et adoucir les raccords au pied des rampes. [Rampe haute](audit-conduite/hmigo-rampe-m383.jpg). |
| **Maison de Hmigo**, m 473 et 488, droite | (−2,826 ; 0 ; 0,101) et (2,829 ; 0 ; 0,101). Deux rayons sans appui au bord de la zone meublée. Vérifier la limite visible de la chaussée et combler le joint si ce sol est censé être roulant. [Capture](audit-conduite/hmigo-sol-m473.jpg). |
| **Le Blocus 2**, m 147 à 177 et 186 à 226, passerelle | (−56,799 ; 7,799 ; −120,022) et (−72,973 ; 4,966 ; −169,852). La sonde à m 156 passe du plancher à la collision du montant, 1,02 m plus haut. Reculer ou biseauter les pieds de montants qui touchent la bande roulable, avec leur visuel. [Montant](audit-conduite/blocus-passerelle-m156.jpg) et [descente](audit-conduite/blocus-raccord-m206.jpg). |
| **Le Blocus 2**, m 101 et m 298 à 301, gauche | (−12,655 ; 0,798 ; −101,202) et (−18,080 ; 0,171 ; −178,185). Contrôler les ruptures entre la chaussée et l’amorce de passerelle ainsi que la transition avec la pelouse. Aligner les hauteurs sous la capsule. [Transition au sol](audit-conduite/blocus-sol-m299.jpg). |
| **Club Alpinus**, rails aux m 172, 382 et 1 439 | (−109,917 ; 15,216 ; −70,151), (102,851 ; 19,651 ; −96,153) et (−3,155 ; 22,461 ; −645,900). Le rayon passe du plancher au dessus du rail, à environ 1,33 m. Les essais déclenchent un soulèvement à m 382 et m 1 439. Vérifier les extrémités et la jonction entre la face verticale et le plancher. [m 382](audit-conduite/alpinus-rail-m382.jpg) et [m 1 439](audit-conduite/alpinus-rail-m1439.jpg). |
| **Club Alpinus**, sortie de la zone haute m 2 059 à 2 204 | (181,883 ; 29,598 ; −226,223). Soulèvements sur le plancher ou au contact des rails. Reprendre le profil de descente près des deux bords. Les autres alertes, dont la rive gauche entre m 2 225 et 2 279 et les bords sans appui, sont localisées dans le relevé. [Capture](audit-conduite/alpinus-sol-m2121.jpg). |
| **La Voie Lardon**, ruban magnétique m 520 à 539 et 769 à 786 | (−68,022 ; 45,048 ; 47,869) et (−161,295 ; 3,725 ; −69,858). Les sondes trouvent du sol à chaque départ de test, sans mur latéral. Les départs orientés vers le bord produisent des sorties de ruban et des reprises d’appui. Contrôler les raccords du maillage et des normales dans ces virages avant de changer le profil. [m 525](audit-conduite/lardon-ruban-m525.jpg) et [m 780](audit-conduite/lardon-ruban-m780.jpg). |

Les quatre alertes de marche correspondent à un rayon qui monte sur un obstacle ou un rail. Les sauts verticaux du relevé incluent des reprises d’appui en pente et des sorties de bord. Les élévations visibles et les chocs frontaux sont à lire avec la position, la normale et le corps touché.

## Mesures et rejouabilité

[Le banc](../goo-goo-kart/tests/audit_conduite.gd) place la capsule du vrai kart environ tous les mètres sur chaque bord. À chaque départ il avance pendant douze pas à 60 Hz, avec une incidence initiale de 6° vers le bord, en 300, 500 et 1000 cc, avec et sans dérapage. Un rayon cherche la paroi à deux hauteurs et un autre vérifie l’appui. Si le circuit est ouvert, le départ est pris près du bord prévu. Les mécanismes mobiles sont figés au départ et le banc local utilise les scènes de piste seules. Les rampes d’aura ajoutées par Course sont présentes dans l’essai solo du Grand Tirage.

Le relevé garde le premier signalement de chaque type par lancement. Un arrêt correspond à une vitesse de sortie sous 35 % de la vitesse d’entrée, à partir de 8 m/s. Un blocage correspond à trois pas sous 3,5 cm de déplacement après contact. Les trois vitesses du journal séparent l’approche, la vitesse laissée par Godot, puis la réponse du kart. Un saut vertical dépasse de 14 cm le déplacement vertical attendu sur un pas. Les marches sont contrôlées par deux sondes espacées de 35 cm.

| Circuit | Lancements par version | Arrêts nets avant → après | Blocages avant → après | Arêtes avant → après |
|---|---:|---:|---:|---:|
| GooGoo | 5 976 | 1 238 → 154 | 112 → 32 | 497 → 108 |
| Hmigo | 11 520 | 1 078 → 408 | 115 → 105 | 855 → 242 |
| Blocus 2 | 11 196 | 387 → 366 | 56 → 57 | 347 → 330 |
| Club Alpinus | 30 996 | 3 704 → 500 | 371 → 99 | 1 260 → 420 |
| Voie Lardon | 10 848 | 0 → 0 | 0 → 0 | 0 → 0 |
| Grand Tirage | 12 708 | 1 984 → 22 | 114 → 0 | 743 → 0 |

Le Grand Tirage avec le viaduc seul donne **1 893 arrêts et 483 blocages** sur les mêmes départs. Le retrait des îlots règle le rétrécissement. Le glissement du kart règle la grande majorité des arrêts à faible incidence sur la nouvelle bordure.

Depuis la racine du dépôt, ces commandes relancent l’audit des six scènes, le test de glisse et les tours complets. Ajouter les identifiants de piste après `--` pour filtrer les mesures. `--sans-glisse` désactive la proposition dans le banc.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 \
  -s tests/audit_conduite.gd > "$XDG_DATA_HOME/audit.log"
godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 \
  -s tests/audit_conduite.gd -- --banc "$XDG_DATA_HOME/record.bin"
godot --headless --audio-driver Dummy --path goo-goo-kart --fixed-fps 60 \
  -s tests/audit_conduite.gd -- --tour
```

Le fichier comprimé se lit avec `gzip -dc design/audit-conduite/releves.jsonl.gz`. Chaque objet `POINT` fournit `circuit`, `m`, `côté` et `xyz`. Pour obtenir l’image exacte d’un autre point du journal, utiliser ces valeurs dans la commande de capture. Par exemple, pour l’arrêt restant au Grand Tirage, à gauche.

```sh
XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a godot --audio-driver Dummy \
  --path goo-goo-kart --resolution 960x540 -s tests/audit_conduite.gd -- \
  --photo aleatoire 336.79369 -1 /tmp/tirage-m337.jpg 207.684 7.162 -167.014
```

## Bots et records

- **Viaduc.** L’empreinte des collisions change. Le jeu refuse les **12 trajectoires hybrides du Grand Tirage** et revient au pilotage physique. Dans un essai solo à 1000 cc, les quatre médailles ont franchi leurs 135 portes avant et après. Les arrivées, en pas de simulation, passent de **2 329 / 2 558 / 2 743 / 4 148** à **2 534 / 2 716 / 2 759 / 4 156**, dans l’ordre Diamant, Or, Argent, Bronze. Le bot ordinaire arrive au pas 4 298 dans les deux cas. Les références du Grand Tirage sont à régénérer si cette géométrie est retenue.
- **Glisse.** À géométrie fixée, la correction laisse l’empreinte et la lecture de poses compatibles. Les 48 trajectoires hybrides des autres circuits restent acceptées par le contrôle de compatibilité. GooGoo roule en physique. Une suite de commandes rejouée physiquement peut changer, comme le montre la trace du banc GooGoo. Sur le même viaduc corrigé, les cinq bots de l’essai à 1000 cc finissent aux mêmes pas avec ou sans la nouvelle glisse. Cela couvre ce départ, à cette cylindrée.
- **Records.** La lecture applique des poses enregistrées. La trace du banc GooGoo d’avant correction retrouve le même point final **(−69,960 ; 0,001 ; −53,510)** après correction. Pour tester la géométrie, j’ai converti les anciennes poses archivées du bot Or 1000 cc du Grand Tirage au format de trace d’un record, puis lancé une revue locale sur le viaduc corrigé. Les trois passages d’origine **916 / 1 758 / 2 557** sont rejoués aux pas **916 / 1 758 / 2 558**. Les anciens chronos restent stockés par piste et cylindrée. Leur comparaison sportive avec les nouveaux chronos reste à décider, surtout pour le Grand Tirage dont le passage près du mur est élargi.
