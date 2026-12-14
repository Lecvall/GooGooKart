# Voix de Tom en jeu

Les 32 prises récupérées sur le Pi occupent 1 274 455 octets en OGG Vorbis mono 48 kHz. Les WAV restent au studio. Les fichiers livrés sont sous [sons/voix](../../goo-goo-kart/sons/voix).

[Élan du marteau](palais.jpg) · [Jetons en vol](casino.jpg) · [Ordre de Rémy](remy.jpg) · [Journal horodaté](journal.txt) · [Deux clients locaux](reseau.txt)

## Calage et mixage

Le délai est relatif au geste indiqué. Le marteau est référencé à l’impact. Les gains sont ceux du lecteur 3D avant atténuation et réglages du bus **Voix**. La seconde valeur vaut pour le pilote du kart qui porte la voix, y compris la victime lorsque Rémy s’y accroche. La fenêtre indique les bornes retenues dans le WAV source, en ms, avant ajustement du tempo. Le pic correspond au maximum RMS par fenêtres de 10 ms après décodage de l’OGG.

| Prise | Déclencheur | Délai (ms) | Gain proche / pilote (dB) | Fenêtre (ms) | Durée OGG (ms) | Pic (ms) | LUFS | dBTP |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| asmr-dj-alpinus | Départ de l’onde de DJ Alpinus | 0 | 0 / +3 | 40–2540 | 2500 | 1655 | -14.22 | -1.42 |
| asmr-dj-alpinus-2 | Départ de l’onde de DJ Alpinus | 0 | 0 / +3 | 60–2500 | 2440 | 1205 | -14.16 | -1.63 |
| asmr-dj-alpinus-3 | Départ de l’onde de DJ Alpinus | 0 | 0 / +3 | 50–1600 | 1550 | 885 | -14.14 | -1.9 |
| cri-dl-alpinus | Départ de l’onde de DJ Alpinus | 0 | 0 / +3 | 50–4760 | 4710 | 2055 | -14.18 | -2.04 |
| son-random | Départ de l’onde de DJ Alpinus | 0 | 0 / +3 | 50–4490 | 4440 | 2745 | -14.16 | -2.05 |
| carboman-lanceur | Début du ventre-glisse | 0 | 0 / +3 | 280–1610 | 1330 | 1115 | -14.15 | -1.8 |
| slide-carboman | Glisse, fondu inclus sur 2 ou 4 s | 0 | −4 / −1 | 320–4440 | 4120 | 3335 | -14.11 | -2.16 |
| fahhh | GooGoo Time, tirage réussi | 0 | −3 / 0 | 80–1340 | 1260 | 465 | -14.04 | -3.45 |
| premier-fahhh | GooGoo Time, tirage réussi | 0 | −3 / 0 | 40–1090 | 1050 | 485 | -13.98 | -3.39 |
| remi-avance | Ordre tout droit | 0 | 0 / +3 | 60–1520 | 1422 | 1195 | -14.09 | -2.08 |
| remi-droite | Ordre à droite | 0 | 0 / +3 | 180–1760 | 1412 | 765 | -14.17 | -1.79 |
| remi-gauche | Ordre à gauche | 0 | 0 / +3 | 400–1910 | 1424 | 955 | -14.13 | -1.95 |
| remi-item-ou-ulti | Ordre d’utiliser l’objet ou l’ulti | 0 | 0 / +3 | 450–1800 | 1350 | 1075 | -14.2 | -1.81 |
| remi-recule | Ordre de freinage ou « Lève le pied ! » | 0 | 0 / +3 | 470–2950 | 1403 | 1025 | -14.23 | -1.87 |
| remi-ulti | Départ du projectile | 0 | 0 / +3 | 450–1940 | 1425 | 745 | -14.2 | -1.93 |
| remi-veux-son-gouter | Accroche en Bataille | 0 | −6 / −3 | 10–1190 | 1180 | 385 | -14.23 | -1.87 |
| venerabre-jeton | Début du levage de la pile | 0 | 0 | 860–3220 | 2360 | 685 | -14.15 | -1.83 |
| venerabre-jeton-2 | Début du levage de la pile | 0 | 0 | 610–2620 | 2010 | 655 | -14.2 | -1.68 |
| venerabre-jeton-3 | Début du levage de la pile | 0 | 0 | 570–3740 | 3170 | 2435 | -14.18 | -1.6 |
| venerabre-marteaux | Élan avant impact | −350 | 0 | 490–2100 | 1610 | 335 | -14.17 | -1.44 |
| venerabre-recup-item | Collecte de la charge à l’arbre | 0 | 0 | 580–10490 | 9908 | 9615 | -14.24 | -1.63 |
| vinaigre-1 | Contact tortue–rival admissible | 0 | 0 / +3 | 350–1570 | 1220 | 615 | -14.18 | -2.25 |
| vinaigre-2 | Contact tortue–rival admissible | 0 | 0 / +3 | 420–1510 | 1090 | 545 | -14.18 | -2.16 |
| vinaigre-3 | Contact tortue–rival admissible | 0 | 0 / +3 | 710–2110 | 1400 | 555 | -14.24 | -2.17 |
| vinaigre-4 | Contact tortue–rival admissible | 0 | 0 / +3 | 520–1130 | 609 | 65 | -14.15 | -2.16 |
| vinaigre-5 | Contact tortue–rival admissible | 0 | 0 / +3 | 430–1240 | 811 | 285 | -14.16 | -1.98 |
| vinaigre-6 | Contact tortue–rival admissible | 0 | 0 / +3 | 330–4950 | 4620 | 2085 | -13.95 | -2.69 |
| vinaigre-lanceur | Première tortue de la salve | 0 | 0 / +3 | 440–1250 | 809 | 575 | -14.14 | -2.2 |
| vinaigre-lanceur-2 | Première tortue de la salve | 0 | 0 / +3 | 490–1360 | 869 | 585 | -14.07 | -2.23 |
| vomi-val | Premier dépôt du jet de GooGoo | 0 | 0 / +3 | 50–910 | 857 | 355 | -14.04 | -2.26 |
| vomi-val-2 | Premier dépôt du jet de GooGoo | 0 | 0 / +3 | 50–1140 | 1090 | 805 | -14.19 | -1.51 |
| vomi-val-3 | Premier dépôt du jet de GooGoo | 0 | 0 / +3 | 0–1180 | 1176 | 575 | -14.15 | -1.83 |

Les prises déjà calées et filtrées ont été renormalisées depuis les OGG livrés, avec limitation à 192 kHz (attaque 4 ms, relâchement 50 ms sauf pour le marteau dont l’accent à 335 ms a été préservé), puis réencodées en Vorbis qualité 7. Après décodage, FFmpeg loudnorm mesure les 32 fichiers entre −14,24 et −13,95 LUFS et une crête maximale de −1,42 dBTP.

## Choix de jeu

- **Rémy** donnait son premier ordre dès l’accroche. La réplique d’accroche est 6 dB sous l’ordre pour laisser la consigne au premier plan. Les prises longues de Rémy sont accélérées à hauteur conservée pour tenir dans les 1 500 ms entre deux ordres. « À droite » manquait au jeu. Cette commande rejoint le tirage, la conduite et le HUD en conservant les anciens indices. En Course, « Lève le pied ! » ralentit le kart, donc la consigne de freinage convient mieux que la réplique d’accroche.
- **Vinaigre** réagit à un contact avec un rival, y compris protégé. Les rebonds contre le décor gardent leur bruitage seul. Le serveur impose 5 s entre les répliques, toutes tortues confondues, pour couvrir la plus longue (4,62 s).
- **Carbo** démarre les deux voix ensemble. Le fondu de la glisse suit les 180 dernières ms de l’effet, avec un fondu de secours de 80 ms en cas d’interruption.
- **Fahhh** a 18 % de chances par lancement admissible en Bataille et en Course. Le serveur impose 8 s de repos entre deux succès. Les clients choisissent leur variante à réception des RPC fiables d’origine.
- **Cartes**. La pile est suivie dès le levage, pendant 720 ms de montée, 1 750 ms de trajet et 650 ms de survol avant la descente. La voix du juge suit la tête du marteau pendant l’élan. Son pic nominal précède l’impact de 15 ms, soit moins d’un pas à 60 Hz. Le coup existant reste sur l’impact. Pour les répliques parlées et musicales, le repère est l’attaque de la phrase, sans couper les syllabes qui précèdent son maximum.
- **Lecture**. Huit lecteurs 3D réutilisés par client, dont deux places réservées au kart local. Une voix excédentaire est ignorée sans interrompre une prise en cours. Portée linéaire de 90 m pour les karts. La position reste spatialisée sans atténuation de distance pour le marteau, les jetons et la charge de l’arbre. Le bus Voix est indépendant de Sons et réglé à 100 % par défaut dans les deux menus. Le Web utilise le mixeur Godot (Stream) pour que le limiteur du Master à −3,5 dB traite aussi la somme des lecteurs dans le navigateur.

## Mesures du Master avant et après

Godot 4.7.2, pilote Dummy, capture stéréo 44,1 kHz après les effets du Master, volumes à 100 %. Dans les scènes de Bataille (Palais) et de Course (GooGoo), la caméra vise un kart immobile à la distance indiquée. On rejoue chaque composante seule puis les trois ensemble pendant environ 1,55 s. La voix est celle du lanceur Carbo adverse, sans la seconde voix de glisse. Le bruitage Carbo passe par le traitement des effets distants. La musique démarre à 8 s. Les valeurs sont des LUFS intégrés (FFmpeg loudnorm), avant (7656219) → après. De légères variations proviennent du découpage en blocs audio.

| Mode | Distance | Voix | Musique | Bruitage | Mix des trois |
|---|---:|---:|---:|---:|---:|
| Bataille | 0 m | −14,1 → −14,2 | −26,6 → −26,7 | −15,2 → −15,1 | −11,9 → −12,7 |
| Bataille | 10 m | −27,1 → −15,6 | −26,6 → −26,7 | −33,6 → −33,6 | −23,7 → −15,3 |
| Bataille | 20 m | −35,4 → −16,8 | −26,6 → −26,7 | −39,9 → −39,7 | −26,1 → −16,5 |
| Bataille | 30 m | −41,7 → −18,1 | −26,6 → −26,7 | −43,2 → −43,2 | −26,4 → −17,6 |
| Course | 0 m | −14,1 → −14,2 | −26,0 → −25,9 | −14,9 → −15,1 | −12,1 → −12,8 |
| Course | 10 m | −27,2 → −15,6 | −26,0 → −25,9 | −33,9 → −33,9 | −23,0 → −15,2 |
| Course | 20 m | −35,3 → −16,8 | −26,0 → −25,9 | −39,6 → −39,7 | −25,2 → −16,3 |
| Course | 30 m | −41,7 → −18,1 | −26,0 → −25,9 | −43,2 → −43,2 | −25,7 → −18,0 |

À distance nulle, l’ancienne courbe inverse amplifiait déjà la voix jusqu’au plafond du lecteur. À 30 m, la nouvelle courbe gagne 23,6 LU et place la voix environ 8 LU au-dessus de la musique, sans baisser celle-ci.

Avec huit lectures synchronisées de la même prise au gain pilote à 0 m, musique et bruitage inclus, le Master flottant passe de +15,24 à −1,87 dBTP en Bataille et de +15,19 à −1,61 dBTP en Course. Cette mesure précède la sortie matérielle. Elle ne mesure ni la latence ni la charge audio d’un navigateur.

## Reproduire les contrôles

Depuis `goo-goo-kart`, avec Godot 4.7.2 et FFmpeg. Les essais de navigation modifient les réglages, d’où le profil temporaire. Laisser le pilote audio tourner en temps réel pour les captures.

```sh
d=$(mktemp -d /var/tmp/voix.XXXXXX)
export XDG_DATA_HOME="$d"
nice -n 10 godot --headless --import
for essai in voix navigation_menu
do
    nice -n 10 godot --headless --audio-driver Dummy --fixed-fps 60 -s "tests/essai_${essai}.gd"
done
for mode in palais course
do
    nice -n 10 godot --headless --audio-driver Dummy --max-fps 60 -s ../captures/voix/mesure.gd -- "$d" "$mode"
done
for fichier in "$d"/*.raw
do
    nice -n 10 ffmpeg -hide_banner -f f32le -ar 44100 -ac 2 -i "$fichier" -af loudnorm=print_format=json -f null -
done
for fichier in sons/voix/*/*.ogg
do
    nice -n 10 ffmpeg -hide_banner -i "$fichier" -af loudnorm=print_format=json -f null -
done
rm -rf -- "$d"
```

L’import de contrôle est passé. L’essai des voix vérifie les 32 prises, leur bus, les gains, la portée, les variantes, les réservations de lecteurs et les fondus. Les 175 contrôles de navigation sont passés, dont le réglage de Voix à la manette dans les deux menus et la relecture du volume sauvegardé. À la fermeture de cet essai, Godot signale 12 instances et 6 ressources encore actives. Les captures d’écran et le journal réseau en haut de page documentent les déclenchements de la première intégration.
