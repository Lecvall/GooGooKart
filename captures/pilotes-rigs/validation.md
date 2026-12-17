# Les huit pilotes en atelier et en jeu

[Ouvrir la galerie et les sources Blender](../../design/persos/README.md) · [Galerie](01-galerie.png) · [Atelier de DJ Alpinus](02-atelier.png)

Les tests communs ont été exécutés après stabilisation des huit modèles et import du projet, avec Godot 4.7.2 stable. Les rendus proviennent de GL Compatibility sous Xvfb et Mesa llvmpipe. Les sept captures ont été examinées.

## Contrôles communs

| Parcours | Résultat |
| --- | --- |
| Galerie | Ouverture des huit ateliers par Entrée, T-pose, affichage des os, marche, conduite, deux braquages, masquage du kart et retour par Échap ou le signal du bouton. Le focus revient au portrait choisi. |
| Changement de pilote | Les huit modèles chargés successivement sur un même KartRig ont une peau liée au squelette, quatre animations, une marche en boucle et un os de tête aligné sur le regard avec le casque à 104 %. |
| Menu | 199 contrôles de navigation réussis. L’[accueil](03-accueil.png) présente GooGoo. La sélection des [huit portraits](04-portraits.png) a été parcourue avec vérification de l’indice consulté. |
| Vitrine | En complément de l’accueil normal, huit copies temporaires des réglages ont permis de tester chaque scène de kart dans la vitrine. Le repère `Head` bouge et l’os `Tete` suit sa transformation dans chaque cas. |
| Livrées | 549 vérifications réussies sur les huit pilotes et le modèle par défaut, en version normale, or, argent, bronze et diamant. |
| Kart | L’essai de conduite avance de 18,67 m en deux secondes et reste au sol. |
| Vénérarbre | Les huit pilotes à pied mesurent 1,750 m au repos. Les vérifications de visage, d’appui, de respiration, de course, de saut, de visée, de recul, de choc et de mort passent. |

Sur le circuit GooGoo, les [quatre premiers pilotes](05-circuit.png) puis les [quatre suivants](06-circuit.png) utilisent les vrais karts, le même accélérateur et la physique du jeu. Après 66 pas, chaque kart a avancé de 6,24 m et touche le sol. Les poses sont photographiées à cet instant avec la physique du kart figée. La [vue à pied](07-a-pied.png) aligne les huit visuels de Vénérarbre sur le circuit pour contrôler les visages et les accessoires. La simulation de la compétence fait l’objet de l’essai séparé.

## Modèles et effets

Les chiffres de géométrie proviennent des rapports individuels sur les GLB réimportés dans Blender 5.3.1. Chaque lien détaille les comparaisons de déformation entre source et export. La vérification Blender de DJ a été relancée après correction de la couleur, les autres mesures sont reprises des contrôles de chaque groupe.

| Rapport | Os | Sommets du GLB | Triangles | États comparés |
| --- | ---: | ---: | ---: | ---: |
| [GooGoo](../googoo-rig/validation.md) | 22 | 11 356 | 21 008 | 17 |
| [Aléatoire](../aleatoire-rig/validation.md) | 22 | 19 500 | 10 016 | 41 |
| [Hmigo](../hmigo-rig/validation.md) | 22 | 9 088 | 17 196 | 41 |
| [Rémy Gerbe-bille](../remy-rig/validation.md) | 24 | 7 865 | 14 870 | 17 |
| [Margeniol-Gardenwarfer II](../margeniol-rig/validation.md) | 21 | 14 112 | 18 568 | 77 |
| [Vinaigre Balzamik](../vinaigre-rig/validation.md) | 21 | 12 832 | 18 808 | 77 |
| [Carbo-man](../carbo-rig/validation.md) | 22 | 14 146 | 17 952 | 41 |
| [DJ Alpinus](../dj_alpinus-rig/validation.md) | 21 | 13 513 | 18 854 | 17 |

Les quatre scripts Godot associés aux modèles ont été rejoués sans échec. Ils couvrent notamment le suivi du jet de GooGoo, les bras extensibles de Hmigo, les éléments de glissade de Carbo, la planche directionnelle d’Aléatoire, les bouteilles de Margeniol, les chenilles de Vinaigre, le médaillon de Rémy et le tic de DJ. Le contrôle de DJ vérifie également les quatre matériaux et la texture triplanaire du pelage brun. Les [nouvelles captures de DJ](../dj_alpinus-rig/validation.md) montrent la correction sous Blender et Godot.

Le mode à pied reprend la tête procédurale de GooGoo et les sept scènes rigides d’origine. Le test vérifie la présence d’un visuel réel derrière chaque tête, les huit sprites d’Aléatoire, les bouteilles de Margeniol, la queue de Rémy et les lunettes, le skateboard et le bijou de DJ. Le pendentif est rattaché à `Torse/Bijou`.

## Reproduire les essais

Depuis la racine du dépôt, avec Godot disponible dans le PATH. Les dossiers temporaires isolent les réglages du profil local.

```sh
flock /tmp/googookart-rigs-godot-import.lock godot --headless --path goo-goo-kart --import
for test in essai_atelier_pilotes essai_animation_venerarbre essai_navigation_menu essai_livrees_medailles essai_kart
do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless --path goo-goo-kart -s "res://tests/$test.gd" || exit 1
done
for test in googoo/verifier hmigo/verifier_rig margeniol/verifier_rig remy_dj/verifier_rig
do
  XDG_DATA_HOME="$(mktemp -d)" godot --headless --path goo-goo-kart -s "../outils/blender/$test.gd" || exit 1
done
XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a -s '-screen 0 1600x1000x24' godot --path goo-goo-kart --display-driver x11 --audio-driver Dummy --resolution 1280x800 --fixed-fps 30 -s res://tests/capturer_pilotes_rigs.gd -- "$PWD/captures/pilotes-rigs"
```

## Limites

Les doigts et les expressions sculptées restent fixes. La tête d’Aléatoire garde son animation pixelisée. Les prises utilisent le volant fixe du kart avec des recouvrements locaux. Les amplitudes extrêmes de danse peuvent déplacer les appuis. La marche des ateliers sert à vérifier les déformations. Vénérarbre utilise toujours les corps rigides et l’animation indépendante de son fusil. Ces essais ne couvrent ni le transfert d’animations vers une autre armature ni une partie multijoueur complète.
