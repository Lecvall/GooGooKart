# Le Blocus 2 — contrôle des collisions

Godot 4.7.2, Jolt, 60 pas/s. Scène de référence avant correction dans `f0868a5`.

## Deux causes reproduites

Le maillage de collision double face s'arrêtait à 6,40 m de l'axe. Les pavés continuaient jusqu'à 7,55 m sur le pont, avec les vitrages à 7,60 m. La pelouse à −0,08 m masquait le manque de support sur les parties plates. Sur le pont à 7,80 m, l'espace suffisait pour laisser passer la capsule de rayon 0,42 m. Les 2 331 profils et les triangles du ruban ne présentent aucune inversion. La couche 1 est bien dans le masque du kart. Aucune zone de chute dans la scène.

Positions du premier pas à plus de 24 cm sous le profil, avant correction. Chaque départ se fait sur la ligne, avec les commandes de conduite et de saut du kart.

| cc | Côté | Distance (m) | X (m) | Y (m) | Z (m) |
|---:|---|---:|---:|---:|---:|
| 150 | gauche | 160,63 | −59,368 | 7,497 | −124,424 |
| 150 | droite | 160,30 | −48,525 | 7,530 | −132,924 |
| 500 | gauche | 161,66 | −59,981 | 7,523 | −125,296 |
| 500 | droite | 160,88 | −48,889 | 7,384 | −133,348 |
| 1 000 | gauche | 167,75 | −63,834 | 7,497 | −130,156 |
| 1 000 | droite | 161,08 | −49,042 | 7,523 | −133,470 |

En partie WebSocket locale à 1 000 cc, après inscription et départ, placer le kart à 161 m, déport +6,96 m, 7 cm au-dessus du pont, accélérateur maintenu. Au pas 18, le serveur descend à 3,41 m et le client à 3,06 m, puis Course replace le kart. Après correction, le minimum sur les deux pairs atteint 7,801 m sur les 45 pas observés après placement.

Les places de parking vont à 15 m de l'axe. Au point (−167,593 / 0,065 / 66,631), le serveur ordonnait un retour au dernier passage dès le franchissement des 14 m, même à l'arrêt. Avec la marge de 1,50 m, le serveur et le client restent sur la place à −0,006 m. Cette marge vaut sur tout le Blocus 2 et laisse les portes et la grille inchangées.

## Mesures

Le contrôle échantillonne la route, les rives jusqu'aux murs et les 74 places, tous les 40 cm au plus. Les obstacles du campus sont exclus des requêtes de sol. Chaque point reçoit deux rayons courts, un test de volume à 35 cm de profondeur et un balayage de la capsule du kart en réception, à 49 m/s dans le plan de la piste.

| Sur 115 773 points | Avant | Après |
|---|---:|---:|
| Rayons verticaux sans appui conforme | 4 184 | 0 |
| Rayons obliques sans appui conforme | 4 174 | 0 |
| Balayages sans contact | 3 282 | 0 |
| Absence de boîte ou convexe à 35 cm | 14 163 | 0 |
| Échantillons du parking hors limite de Course | 1 849 | 0 |

À 6,65 m de l'axe, 678 rayons verticaux sur 4 662 échouaient avec ce pas et cette tolérance de 10 cm. Sur les 76 923 points de chaussée, les rayons et balayages passaient déjà avant correction. Aucune traversée du sol reproduite au centre.

Deux bots ont parcouru trois tours chacun à 150, 500 et 1 000 cc, avant et après correction, sans replacement. Les neuf tours scriptés indépendants (centre et deux rives pour chaque cylindrée) passent après correction avec saut et dérapage. Les essais physiques conservent les obstacles.

## Premier contrôle des autres circuits (0d5db50)

- Voie Lardon passe les 110 691 points, avec la verticale locale dans la boucle.
- Circuit GooGoo présente 33 alertes verticales et 44 obliques sur 54 257 points routiers. Les rayons rencontrent les tremplins et les murets. Aucun balayage routier ne manque le sol. La rive décorative au-delà des murets n'a pas d'appui conforme sur les 9 960 points sondés. Treize balayages y passent sans contact, dont un en (41,51 / −0,16 / −84,00), et 7 094 commencent dans un obstacle. Le contrôle complémentaire `essai_sortie_pont.gd` valide les 164 247 rayons sur les surfaces roulables et les 60 passages sur la branche du pont.
- Maison de Hmigo passe les 98 482 rayons verticaux du couloir de 16 m. Dix-sept rayons obliques rencontrent des parois. Sur 1 536 balayages, un contact initial empêche de conclure. Aucun autre balayage ne manque le sol.

Ces alertes faisaient sortir l'audit groupé en erreur. Elles ne démontraient pas de chute en conduite sur ces circuits.

## Vérification après correction de GooGoo et Hmigo

Le rayon oblique pouvait rencontrer un flanc avant le sol. De plus, le moteur ignore lors du balayage un corps déjà au contact, même si le sol et le mur utilisent deux formes différentes de ce corps. L'audit sonde désormais les supports séparément avec les mêmes seuils. Les essais physiques conservent les obstacles.

- GooGoo possède des dalles convexes qui se recouvrent, avec une base à −0,85 m, y compris sous les tremplins et les rives. Le tablier mobile reste indépendant des culées. Les 54 257 points routiers, 9 960 points des rives et 1 260 points des plans inclinés passent. Les 27 franchissements des trois tremplins au centre et des deux côtés se terminent au sol.
- Hmigo conserve ses planchers épais de 60 à 76 cm. Le pied des rampes se prolonge de 10 cm sous la dalle, sans marche au sommet. Les glissières se recouvrent sur 20 cm. Les 98 482 points de sol et 4 804 approches latérales des parois par pas de 1/60 s à 49 m/s passent.
- À 150, 500 et 1 000 cc, sur chaque circuit corrigé, un bot termine les trois tours et le kart scripté en parcourt deux sans replacement. Les deux traces du Bot or ont été régénérées puis contrôlées à 1 000 cc avec et sans décalage initial.

## Rejouer depuis goo-goo-kart

```sh
nice -n 10 godot --headless --fixed-fps 60 -s tests/audit_sols.gd
nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_blocus_2.gd -- --audit
nice -n 10 godot --headless --fixed-fps 60 -s tests/roulage_blocus.gd
for cc in 300 500 1000; do
    nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_blocus_2.gd -- --mode course --piste res://modes/course/blocus_2/blocus_2.tscn --bots 2 --balade 0 --cylindree "$cc"
done
nice -n 10 godot --headless --fixed-fps 60 -s tests/audit_sols.gd -- blocus_2 voie_lardon googoo hmigo
nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_sortie_pont.gd
nice -n 10 godot --headless --fixed-fps 60 -s tests/essai_receptions.gd
for piste in googoo hmigo; do
    for cc in 300 500 1000; do
        nice -n 10 godot --headless --fixed-fps 60 -s "tests/essai_$piste.gd" -- --mode course --piste "res://modes/course/$piste/$piste.tscn" --bots 1 --balade 0 --cylindree "$cc"
    done
done
```
