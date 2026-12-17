# Validation indépendante des fantômes hybrides

Godot **4.7.2.stable.official.ed1daf0bf**, physique à **60 Hz**, projets et profils XDG temporaires. Godot a utilisé le pilote audio Dummy et Chromium l’option `--mute-audio`. Les cinq fichiers `.import` préexistants ont conservé leurs empreintes SHA-256.

## Extension au Grand Tirage — catalogue de 60 références

Le manifeste testé a pour SHA-256 `94328b5c426b41226787a55d9956a28c7315f8391493d072d95d478d31ffa2bf`. Les 60 fichiers concordent avec ce manifeste, dont les 48 références historiques identiques octet pour octet au lot validé ci-dessous. Le pilote reste en version `8ca8c002` et le lecteur `0849508f` ajoute Le Grand Tirage à la liste des circuits compatibles. Les douze fichiers de cette piste ajoutent **3 520 257 octets** de poses compressées au catalogue.

La matrice native complète donne **120 arrivées hybrides, 13 944 passages de porte et 476 800 poses avec 0 m d’écart** sur les départs et relances. Le Grand Tirage représente **24 arrivées, 3 240 passages de porte et 99 524 poses**. Les trois cylindrées gardent les 135 portes par course et le défi Or reste réservé aux cinq circuits historiques à 1000 cc. GooGoo donne **24 arrivées physiques**.

| Grand Tirage 1000 cc | Pas d’arrivée | Temps serveur du premier départ |
|---|---:|---:|
| Diamant | 2 328 | 38 798 ms |
| Or | 2 557 | 42 615 ms |
| Argent | 2 742 | 45 698 ms |
| Bronze | 4 147 | 69 114 ms |

Les quatre temps de l’interface correspondent au journal du premier départ réel et aux références lues dans le PCK serveur. Les vingt valeurs historiques sont identiques. Dans Chromium muet, le WebAssembly retrouve **540 passages de porte** et les quatre arrivées aux pas des traces. Les quatre temps lus par l’interface Web correspondent aux mesures en millisecondes. Le défi Or est inactif au Grand Tirage et GooGoo conserve ses pilotes physiques.

Les cinq cas de repli, les deux scénarios WebSocket et la revue ×1 puis ×4 passent sur le Grand Tirage. L’écart entre chaque pose serveur échantillonnée et la cible reçue au même pas est de **0 m**. La couche d’immunité des fantômes, le remplacement du bot ordinaire par un client tardif et la vraie relance réseau sont conservés.

En conduite physique forcée, les trois guides TAS Diamant et le guide Or 1000 cc ont été vérifiés sur les pilotes au départ et après relance. Les 24 courses physiques ont validé chacune trois tours et 135 portes. La première copie du test de guides a rencontré deux erreurs d’inférence de type GDScript. Le test partagé corrigé a été recopié seul, puis les trois cylindrées ont passé. Des avertissements de fermeture subsistent dans ce banc.

| PCK avec 60 traces | Taille | Écart avec la même copie privée du catalogue |
|---|---:|---:|
| Serveur Linux ARM64 | 57 072 104 o | +17 891 972 o |
| Web | 47 692 796 o | +17 891 972 o |
| Client Linux x86-64 | 59 324 252 o | +17 891 972 o |

Le menu de l’export Web de série charge en WebGL 2. La mesure complète du circuit utilise une entrée de contrôle instrumentée dans la copie Web. Le PCK serveur charge les quatre lecteurs du Grand Tirage via Godot hôte. La sonde du PCK signale des ressources encore en usage à la fermeture et la sonde Web signale l’absence de la musique de course exclue de l’export. [Journaux et bilans](/tmp/ggk-validation-60.XtUBNk).

## Lot historique final — pilote Diamant 8ca8c002

L’instantané contient les 48 références, le pilote `8ca8c0023073e43eee5f14b80f319dad10a12a8fa659ffc2fc9e780baed81fb1` et le manifeste `c114538a95d0cfe6fb15c5c5ab74d815f936c192daf6d82da1f3a6530bb60a1a`. Les 48 fichiers concordent avec ce manifeste. Les 20 temps en jeu correspondent aux mesures monotones des premiers départs réels relevés par le responsable des enregistrements.

| Diamant 1000 cc | Pas d’arrivée | Portes |
|---|---:|---:|
| Hmigo | 2 135 | 117 |
| Blocus 2 | 2 279 | 135 |
| Alpinus | 2 138 | 116 |
| Voie Lardon | 1 950 | 78 |

| Contrôle indépendant | Résultat sur le lot final |
|---|---|
| Départs et relances | **48 références actives, 96 arrivées, 377 276 poses et 0 m d’écart**. Les portes et tours passent aux mêmes pas que dans les sources. GooGoo donne **24 arrivées physiques**, dont douze après relance. |
| Replis et réseau | Cinq scénarios de repli conformes. Dix scénarios WebSocket passent, avec **0 m** d’écart entre la cible reçue et la pose serveur au même pas. |
| Revue et progression Or | Cinq revues natives passent à ×1 puis ×4. Le record humain passe ses 21 contrôles de course/rejeu et ses 24 contrôles de menu. **39 tests HTTP** passent et le jeu limite le défi Or aux cinq circuits historiques à 1000 cc. |
| Chromium muet | Le PCK Web de série charge le menu. La sonde locale instrumentée, en vrai WebAssembly, retrouve **1 784 portes et les 16 arrivées 1000 cc** aux pas des sources. À GooGoo les quatre pilotes restent physiques. |
| Exports | Serveur Linux ARM64 **53 374 404 o**, Web **43 995 096 o**, client Linux x86-64 **55 626 552 o**. Chaque PCK contient les 48 références et augmente de **14 352 840 o** par rapport au témoin sans catalogue. Les fichiers de trajectoire compressés totalisent **14 299 400 o**. Le PCK serveur a chargé les quatre références d’Alpinus dans Godot hôte. |

Le replay humain et les sondes natives du paquet et du Grand Tirage signalent des ressources encore en usage à la fermeture après le verdict. La console Web signale l’absence de la musique de course exclue de l’export. Le binaire ARM64 lui-même n’a pas été exécuté. Les journaux détaillés sont dans [ggk-validation-finale.SfS7mQ](/tmp/ggk-validation-finale.SfS7mQ).

### Grand Tirage

Dans le témoin natif physique 1000 cc, les quatre fantômes ont terminé chacun trois tours et 135 portes après une relance réelle. Le défi Or est resté inactif. Les guides physiques et les douze trajectoires pour cette piste étaient absents de l’instantané. Les contrôles négatifs ont refusé les deux guides TAS requis à 1000 cc et les quatre lecteurs de cette cylindrée. Le lot `guides` réutilise le banc de la piste et exige les ressources TAS attendues effectivement chargées sur les pilotes. Le lot hybride exige les douze lecteurs actifs, vérifie les replis et attend 60 références dans les exports avec l’extension installée.

```sh
python3 outils/essai_fantomes_hybrides.py --lot guides --pistes aleatoire --sortie /tmp/ggk-guides-grand-tirage
python3 outils/essai_fantomes_hybrides.py --pistes aleatoire --sortie /tmp/ggk-hybride-grand-tirage
```

## Catalogue avant actualisation Diamant

Mesures du catalogue de 48 références avant actualisation des quatre Diamant 1000 cc.

| Lot | Contrôles et résultats |
|---|---|
| Lectures 60 Hz | **48 références actives**, **96 arrivées** et **378 404 poses** contrôlées sur les courses complètes, avec **0 m** d’écart. Le banc exige le lecteur actif et la physique du kart désactivée à chaque pas. Il vérifie la pose 0, les bornes, la provenance physique, les états avant arrivée, l’ordre strict des médailles et tous les passages de portes et de tours aux pas de la source. Il compare le chrono à l’horloge monotone de la manche en cours. |
| Relances et GooGoo | Le point d’entrée de relance conserve les quatre identités et remet les compteurs à zéro. Le banc interrompt chaque configuration après un décollage détecté, puis mesure la nouvelle course complète. Sur GooGoo, **12 arrivées initiales et 12 après relance**, toutes physiques. Aucun franchissement de barrière fermée par Or, Argent ou Bronze. |
| Replis | Hmigo 1000, cinq scénarios. Catalogue absent, fichier Or absent, fichier Argent présenté comme Or, nombre de tours incompatible et drapeau local `--fantomes-physiques`. Les deux replis ciblés laissent les trois autres lecteurs actifs. |
| WebSocket | Dix scénarios à 1000 cc sur loopback, en Course et Speedrun. Écart de **0 m** entre pose serveur et cible reçue pour le même pas physique. Contrôles sur l’arrivée tardive, la place libérée par un bot ordinaire, les immunités, la génération de synchronisation et la relance Speedrun demandée par le client. Le flux d’autorité reste la source de l’interpolation. |
| Revue et record | Quatre arrivées et quatre cibles de caméra, à vitesse ×1 puis ×4 dans la revue native. Parcours du vrai menu Hmigo vérifié en invité et connecté. Le replay humain GooGoo a conservé le temps officiel, avec les tours aux pas 550, 1032, 1415 en course et 550, 1032, 1416 en revue. Les deux bancs du record ont passé 21 et 24 contrôles. |
| Déblocage Or | **34 tests HTTP** de référence. Sur la copie intégrée, le compte obtient le kart au cinquième défi historique et deux clients confirment les droits et chronos. La boucle du banc historique a été adaptée **dans la copie** pour parcourir `DEFIS_OR` après l’ajout de la piste Aléatoire au catalogue. |

## Exports locaux

Les trois PCK incluent les **48 ressources**. Elles occupent **14 315 464 octets** sur disque et ajoutent **14 338 620 octets** à chaque PCK par rapport à la même copie privée du catalogue.

| PCK | Avec catalogue | Sans catalogue |
|---|---:|---:|
| Serveur Linux ARM64 | 52 983 576 o | 38 644 956 o |
| Web | 43 604 284 o | 29 265 664 o |
| Client Linux x86-64 | 55 235 740 o | 40 897 120 o |

Le navigateur a chargé le menu de l’export réel en WebGL 2. Un export Web de contrôle, avec un point d’entrée de mesure dans la copie, ouvre les cinq revues à 1000 cc et observe les lecteurs actifs ainsi que le déplacement des quatre karts au pas 80. Un contrôle du PCK serveur a aussi chargé les quatre lectures de Voie Lardon via Godot hôte. L’exécution native du binaire ARM64 et les performances sur Pi sont hors de portée de ce banc local.

## Défaut détecté et limites

La première validation renforcée refusait 10 références Diamant car la charge de dérapage était limitée à 1. La valeur capturée atteint **1,861209**, cohérente avec une durée cumulée de dérapage. Le repli a été reproduit dans Godot natif et Chromium WebAssembly. Le responsable du lecteur a corrigé cette borne en conservant les données physiques.

L’envoi du classement peut arrêter le kart au dernier pas ou à l’envoi suivant. Deux diagnostics ont confirmé la remise à zéro attendue de la vitesse à l’arrivée sur Blocus 2 500 et Hmigo 1000, avec la pose et les passages source. Le banc tient compte de cet arrêt au pas terminal. Des journaux historiques et certaines exécutions headless de revue signalent des ressources encore en usage à la fermeture après le verdict fonctionnel. Les valeurs d’horloge des mesures accélérées restent internes au banc.

Le recontrôle final du lot disponible passe sur les quatre circuits à 1000 cc pour la matrice, les huit scénarios réseau et les quatre revues, ainsi que sur Blocus 2 à 500 cc pour l’arrivée. [Bilan 1000 cc](/tmp/ggk-validation-hybride.vP8j3b/lot-1000-recontrole/bilans.json).

## Reproduction

```sh
python3 outils/essai_fantomes_hybrides.py --sortie /tmp/ggk-validation-hybride-reprise
```

Le banc crée ses copies, importe avec un profil isolé et écrit les journaux et mesures dans le dossier de sortie. Journaux de cette passe dans [ggk-validation-hybride.vP8j3b](/tmp/ggk-validation-hybride.vP8j3b).

Le banc consigne les SHA-256 des fichiers et des flux de poses et dérive les pas cibles des ressources installées.
