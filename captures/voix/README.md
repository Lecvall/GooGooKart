# Voix de Tom en jeu

Les 32 prises récupérées sur le Pi occupent 911 664 octets en OGG Vorbis mono 48 kHz. Les WAV restent au studio. Les fichiers livrés sont sous [sons/voix](../../goo-goo-kart/sons/voix).

[Élan du marteau](palais.jpg) · [Jetons en vol](casino.jpg) · [Ordre de Rémy](remy.jpg) · [Journal horodaté](journal.txt) · [Deux clients locaux](reseau.txt)

## Calage et mixage

Le délai est relatif au geste indiqué. Le marteau est référencé à l’impact. Les gains sont ceux du lecteur 3D avant atténuation et réglages du bus **Sons**. La seconde valeur vaut pour le pilote du kart qui porte la voix, y compris la victime lorsque Rémy s’y accroche. La fenêtre indique les bornes retenues dans le WAV source, en ms, avant ajustement du tempo. Le pic correspond au maximum RMS par fenêtres de 10 ms après décodage de l’OGG.

| Prise | Déclencheur | Délai (ms) | Gain proche / pilote (dB) | Fenêtre (ms) | Durée OGG (ms) | Pic (ms) | LUFS |
|---|---|---:|---:|---:|---:|---:|---:|
| asmr-dj-alpinus | Départ de l’onde de DJ Alpinus | 0 | −8 / −5 | 40–2540 | 2500 | 1655 | -17.4 |
| asmr-dj-alpinus-2 | Départ de l’onde de DJ Alpinus | 0 | −8 / −5 | 60–2500 | 2440 | 1085 | -17.3 |
| asmr-dj-alpinus-3 | Départ de l’onde de DJ Alpinus | 0 | −8 / −5 | 50–1600 | 1550 | 885 | -17.5 |
| cri-dl-alpinus | Départ de l’onde de DJ Alpinus | 0 | −8 / −5 | 50–4760 | 4710 | 1045 | -17.1 |
| son-random | Départ de l’onde de DJ Alpinus | 0 | −8 / −5 | 50–4490 | 4440 | 4325 | -17.3 |
| carboman-lanceur | Début du ventre-glisse | 0 | −8 / −5 | 280–1610 | 1330 | 1135 | -17.2 |
| slide-carboman | Glisse, fondu inclus sur 2 ou 4 s | 0 | −14 / −11 | 320–4440 | 4120 | 3335 | -17.0 |
| fahhh | GooGoo Time, tirage réussi | 0 | −13 / −10 | 80–1340 | 1260 | 465 | -17.0 |
| premier-fahhh | GooGoo Time, tirage réussi | 0 | −13 / −10 | 40–1090 | 1050 | 485 | -17.0 |
| remi-avance | Ordre tout droit | 0 | −6 / −3 | 60–1520 | 1422 | 1185 | -17.2 |
| remi-droite | Ordre à droite | 0 | −6 / −3 | 180–1760 | 1412 | 535 | -17.3 |
| remi-gauche | Ordre à gauche | 0 | −6 / −3 | 400–1910 | 1424 | 935 | -17.4 |
| remi-item-ou-ulti | Ordre d’utiliser l’objet ou l’ulti | 0 | −6 / −3 | 450–1800 | 1350 | 465 | -17.3 |
| remi-recule | Ordre de freinage ou « Lève le pied ! » | 0 | −6 / −3 | 470–2950 | 1403 | 1255 | -17.3 |
| remi-ulti | Départ du projectile | 0 | −8 / −5 | 450–1940 | 1425 | 765 | -17.4 |
| remi-veux-son-gouter | Accroche en Bataille | 0 | −13 / −10 | 10–1190 | 1180 | 385 | -17.5 |
| venerabre-jeton | Début du levage de la pile | 0 | −8 | 860–3220 | 2360 | 705 | -17.3 |
| venerabre-jeton-2 | Début du levage de la pile | 0 | −8 | 610–2620 | 2010 | 305 | -17.3 |
| venerabre-jeton-3 | Début du levage de la pile | 0 | −8 | 570–3740 | 3170 | 2435 | -17.3 |
| venerabre-marteaux | Élan avant impact | −350 | −7 | 490–2100 | 1610 | 335 | -17.4 |
| venerabre-recup-item | Collecte de la charge à l’arbre | 0 | −9 | 580–10490 | 9908 | 9615 | -17.3 |
| vinaigre-1 | Contact tortue–rival admissible | 0 | −10 / −7 | 350–1570 | 1220 | 265 | -17.3 |
| vinaigre-2 | Contact tortue–rival admissible | 0 | −10 / −7 | 420–1510 | 1090 | 545 | -17.1 |
| vinaigre-3 | Contact tortue–rival admissible | 0 | −10 / −7 | 710–2110 | 1400 | 925 | -17.2 |
| vinaigre-4 | Contact tortue–rival admissible | 0 | −10 / −7 | 520–1130 | 610 | 65 | -17.1 |
| vinaigre-5 | Contact tortue–rival admissible | 0 | −10 / −7 | 430–1240 | 810 | 285 | -17.1 |
| vinaigre-6 | Contact tortue–rival admissible | 0 | −10 / −7 | 330–4950 | 4620 | 2095 | -17.0 |
| vinaigre-lanceur | Première tortue de la salve | 0 | −8 / −5 | 440–1250 | 810 | 575 | -17.1 |
| vinaigre-lanceur-2 | Première tortue de la salve | 0 | −8 / −5 | 490–1360 | 870 | 605 | -17.1 |
| vomi-val | Premier dépôt du jet de GooGoo | 0 | −8 / −5 | 50–910 | 860 | 355 | -17.4 |
| vomi-val-2 | Premier dépôt du jet de GooGoo | 0 | −8 / −5 | 50–1140 | 1090 | 645 | -17.4 |
| vomi-val-3 | Premier dépôt du jet de GooGoo | 0 | −8 / −5 | 0–1180 | 1176 | 625 | -17.3 |

Les prises ont reçu un filtre passe-haut à 70 Hz, des fondus de 3 et 40 ms aux bords et une limitation douce des crêtes. Après encodage, les 32 premières attaques franchissent le seuil de −30 dB par rapport au maximum RMS en 0 à 10 ms. Les crêtes échantillonnées restent sous 0 dBFS. Les 20 premières secondes des musiques Partie, Course et Palais mesurent respectivement −17,7, −17,3 et −18,1 LUFS avant leur gain de −9 dB. Les bruitages existants flaque, onde et Carbo mesurent −16,5, −16,7 et −18,1 LUFS. Leur niveau a été abaissé de 5 dB aux lancements doublés avec les voix, comme celui du missile et des sbires. Les indicateurs d’ordre et d’activation ont aussi été réduits.

## Choix de jeu

- **Rémy** donnait son premier ordre dès l’accroche. La réplique d’accroche est 7 dB sous l’ordre pour laisser la consigne au premier plan. Les prises longues de Rémy sont accélérées à hauteur conservée pour tenir dans les 1 500 ms entre deux ordres. « À droite » manquait au jeu. Cette commande rejoint le tirage, la conduite et le HUD en conservant les anciens indices. En Course, « Lève le pied ! » ralentit le kart, donc la consigne de freinage convient mieux que la réplique d’accroche.
- **Vinaigre** réagit à un contact avec un rival, y compris protégé. Les rebonds contre le décor gardent leur bruitage seul. Le serveur impose 5 s entre les répliques, toutes tortues confondues, pour couvrir la plus longue (4,62 s).
- **Carbo** démarre les deux voix ensemble. Le fondu de la glisse suit les 180 dernières ms de l’effet, avec un fondu de secours de 80 ms en cas d’interruption.
- **Fahhh** a 18 % de chances par lancement admissible en Bataille et en Course. Le serveur impose 8 s de repos entre deux succès. Les clients choisissent leur variante à réception des RPC fiables d’origine.
- **Cartes**. La pile est suivie dès le levage, pendant 720 ms de montée, 1 750 ms de trajet et 650 ms de survol avant la descente. La voix du juge suit la tête du marteau pendant l’élan. Son pic nominal précède l’impact de 15 ms, soit moins d’un pas à 60 Hz. Le coup existant reste sur l’impact. Pour les répliques parlées et musicales, le repère est l’attaque de la phrase, sans couper les syllabes qui précèdent son maximum.
- **Lecture**. Huit lecteurs 3D réutilisés par client, dont deux places réservées au kart local. Une voix excédentaire est ignorée sans interrompre une prise en cours. Portée de 55 m, masque de zones nul, préchargement via le cache Sons et préparation des samples Web avant jeu.

## Contrôles

Dans `goo-goo-kart`, exécuter en série avec Godot 4.7.2.

```sh
nice -n 10 godot --headless --import
for essai in voix palais croupier ultis_course carbo venerarbre
do
    nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 -s "tests/essai_${essai}.gd"
done
```

L’import de contrôle et les six essais sont passés. L’essai des voix vérifie les 32 prises, leur source 3D, leur gain, la conduite à droite, la saturation, les doubles contacts, les synchronisations et les deux fins de glisse simulées. Les horodatages encadrent l’événement et le constat du lecteur actif dans le même appel, au plus 1,61 ms dans le journal joint. Le pilote Dummy ne mesure ni le délai de sortie physique ni celui d’un navigateur.

Un contrôle ENet sur la boucle locale a fait tourner un serveur et deux clients dans un seul processus. Le journal relève les fichiers actifs six images après chaque envoi. Les deux clients ont réagi aux dix événements testés, avec des variantes locales. Cet essai ne mesure pas la latence d’une connexion internet. Les trois captures ont été réalisées dans Godot avec des caméras de contrôle.
