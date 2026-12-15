# Pentes du Club Alpinus — 15 décembre 2026

La correction utilise la normale de l'appui de la capsule pour la conduite, amortit les changements d'inclinaison du modèle et fait suivre à la caméra la même origine visuelle que la caisse. Les modifications portent sur `Kart._sonder_sol()`, le filtrage et la suspension de `KartRig`, et l'ancrage de `KartCamera`. Le relief, les collisions du circuit, les rampes et les impulsions de saut sont conservés.

## Diagnostic séparé

- **Contact :** les tours de référence et les tours corrigés n'ont aucun pas sans contact après stabilisation, dans les trois cylindrées. `au_sol` et `is_on_floor()` sont relevés séparément. L'audit du vrai maillage compte 223 608 points de route et 12 915 points de pont sans défaut de rayon, d'épaisseur ou de balayage de capsule. Les à-coups mesurés ne proviennent donc pas de trous dans la chaussée sur ces parcours.
- **Relief et conduite :** les quads en courbe et en dévers sont triangulés. Le rayon central lit parfois le triangle raide alors que l'arrière ou le nez de la capsule porte encore sur son voisin. À l'abscisse 2 124,10 m, en 1000 cc avant correction, la normale centrale a une composante Y de 0,84651 et celle du contact Godot vaut 0,96640 : environ 32° contre 15° d'inclinaison. Construire la vitesse sur la première provoque une plongée, puis une correction de collision. La nouvelle sonde balaye le volume sur 5 cm vers le bas et n'accepte qu'un appui roulable. Elle n'acquiert pas un nouveau contact pendant un saut et laisse le traitement des pistes magnétiques existant.
- **Orientation visuelle :** un seul filtre exponentiel transmet un changement abrupt de vitesse angulaire à chaque jointure. Deux filtres à 18/s atténuent ces changements avec un retard du même ordre que le précédent filtre à 10/s. Une suspension cosmétique limitée à ±12 cm absorbe les corrections perpendiculaires au sol ; le déplacement tangent suit le relief. Le replacement réinitialise ces filtres.
- **Caméra :** sa trajectoire absolue était déjà assez régulière. Son ancrage suivait pourtant le corps physique sur les pistes classiques, alors que le modèle possède maintenant une suspension. Elle lit désormais l'origine interpolée du rig. Son repère reste horizontal sur Alpinus. La mesure ne montre pas de rapprochement brutal contre le décor sur les trajectoires retenues ; l'hypothèse initiale d'une collision de caméra en descente n'est pas confirmée.

## Protocole

Godot **4.7.2.stable.official.ed1daf0bf**, Jolt, physique **60 Hz**, interpolation active, sorties de rendu simulées à **120 Hz**. Le test instancie `alpinus.tscn` et `kart.tscn`, avec `Cylindree.reglages(300/500/1000)`. Un contrôleur reproductible suit le vrai tracé, accélère et freine dans les courbes. Il ne téléporte pas le kart pendant le tour. Les trois tabliers et leurs animations restent actifs. Les obstacles n'injectent pas de paralysie : aucune instance de Course ne pilote ce banc de conduite.

La référence est une copie isolée du projet partagé où seuls les trois patchs ci-dessus sont retirés. Les autres modifications du dépôt sont conservées. Les [résultats JSON](pentes-mesures.json) contiennent les empreintes SHA-256, les bilans complets avant/après, les secteurs montée/descente, les sauts et les phases du pont. Les CSV par pas physique, la copie de référence et le diff limité à cette intervention (`correction.patch`) sont conservés localement dans `/home/tomda/.cache/googookart-alpinus/`.

Les mesures de saccade utilisent la seconde différence de position d'une image à l'autre, et la différence des petits vecteurs de rotation pour le rig. L'écran mesure un point du modèle projeté par la vraie `Camera3D`, normalisé à une image de **360 px de haut**. Ce sont des mesures de mouvement, pas des mesures de débit GPU ou de temps de trame. Les 30 premiers pas et les secteurs où le sinus de pente est inférieur à 0,02 sont exclus des statistiques de rendu. Le kart finit les trois tours avant et après correction.

## Résultats avant → après

| Cylindrée | Tour, secondes | Contact perdu | À-coup maximal du châssis interpolé | Variation angulaire RMS du rig | À-coup écran RMS | À-coup écran maximal |
|---|---:|---:|---:|---:|---:|---:|
| 300 cc | 121,883 → 121,850 | 0 → 0 | 11,22 → 5,21 cm | 0,1535 → 0,0681° | 0,3405 → 0,1754 px | 4,097 → 1,359 px |
| 500 cc | 103,683 → 103,683 | 0 → 0 | 13,52 → 6,66 cm | 0,1648 → 0,0700° | 0,4183 → 0,2248 px | 5,593 → 1,612 px |
| 1000 cc | 80,633 → 80,583 | 0 → 0 | 14,11 → 6,67 cm | 0,1828 → 0,0739° | 0,5750 → 0,3216 px | 5,909 → 2,122 px |

La saccade à l'écran baisse de **44 à 49 % en RMS** et de **64 à 71 % au maximum**. L'écart maximal entre l'origine physique et le sol central passe respectivement de 34,08/36,19/36,95 cm à 26,93/27,60/28,19 cm. Cet écart n'est pas une hauteur de saut : la capsule horizontale porte par son extrémité sur les pentes et les dévers.

| Cylindrée | Montée : écran RMS avant → après | Descente : écran RMS avant → après | Caméra : seconde différence RMS absolue avant → après |
|---|---:|---:|---:|
| 300 cc | 0,2196 → 0,1007 px | 0,4533 → 0,2407 px | 8,44 → 8,55 mm |
| 500 cc | 0,2659 → 0,1212 px | 0,5597 → 0,3129 px | 10,73 → 10,78 mm |
| 1000 cc | 0,3661 → 0,1625 px | 0,7674 → 0,4521 px | 14,86 → 14,65 mm |

La trajectoire absolue de caméra change peu. L'amélioration principale vient du support physique et du filtrage de la caisse ; la caméra et le modèle partagent désormais leur ancrage.

Un second relevé utilise le rendu **OpenGL réel dans Xvfb**, Mesa llvmpipe, 640 × 360, à 60 images/s simulées, sur les 140 m de descente entre les abscisses 2 050 et 2 190 en 1000 cc. Il produit les captures [avant](../../../captures/course/alpinus/pentes-avant.png) et [après](../../../captures/course/alpinus/pentes-apres.png). Le bilan complet donne 2,758 → 0,851 px RMS et 10,992 → 2,559 px au maximum, sans perte de contact. Le wrapper Xvfb de la référence a terminé avec le statut 143 après l'écriture du bilan complet et de la capture ; cette vérification visuelle est distincte des tests headless terminés normalement.

## Sauts, pont et régressions

Le nouveau test passe à 60 et à 120 images/s simulées. À 120, les seuils sont 8 cm pour l'à-coup maximal du châssis interpolé, 0,8° pour le changement maximal de rotation du rig et 2,5 px pour l'à-coup maximal à l'écran. **La référence échoue sur les neuf seuils** ; la correction passe les neuf.

- **9 sauts volontaires**, sur plat à 250 m, en montée à 1 408 m et en descente à 1 040 m : tous décollent, gagnent 24,4 à 27,2 cm au-dessus de leur appui initial et émettent une réception. Durée en l'air : 7–8 pas en 300 cc, 6–7 en 500 cc, 5 en 1000 cc.
- **3 propulsions explicites** par `propulser()` : 26–35 pas en l'air, sommet de 2,53–2,58 m, réception dans chaque classe.
- **Pont immobile :** 10 secondes dans chaque classe, aucune perte de contact après stabilisation, erreur verticale maximale de 5,12 cm.
- **9 traversées du pont :** trois classes aux phases initiales 0 et ±π/2 ; toutes terminent sans perte de contact. Écart vertical maximal observé : 16,74 cm.
- `essai_alpinus.gd` : trois tours de portes, deux voies, aucun replacement ; maintien sur le pont à 5,12 cm près.
- `audit_sols.gd -- alpinus` : 236 523 points contrôlés, aucune anomalie.
- `essai_receptions.gd` : 27/27 configurations de tremplin, chacune testée au centre et avec deux décalages latéraux, puis deux tours de GooGoo et de Hmigo dans les trois classes, sans échec.
- `essai_sortie_pont.gd` : 164 247 rayons sans manque d'appui, 60/60 traversées sur les quatre états du pont GooGoo, dont les sauts.
- `essai_pentes.gd` : zéro erreur, rampes jusqu'à 54°, démarrage arrêté/lancé et reprise en pente ; parcours kart et bot des arènes réussis. Le balayage complémentaire de 0 à 65° confirme la limite de franchissement entre 54 et 55°.
- `essai_gravite_kart.gd`, `essai_roulis_visuel.gd` à 83 images/s et `essai_vue_arriere.gd` : réussis, y compris boucle, vrille, saut, replacement et vue arrière inversée.

Les tests existants ont parfois émis des avertissements Jolt de file de travaux saturée lors des exécutions concurrentes. Le test de vue arrière conserve ses avertissements de ressources encore référencées à la sortie. Ils ont terminé avec le code 0 ; le nouveau banc headless termine sans erreur. Les validations des fichiers aura et HUD appartiennent au travail parallèle ; leurs blocs ont été préservés.

## Reproduire

Depuis la racine du dépôt, exécuter les commandes séparément :

```sh
godot --headless --fixed-fps 120 --path goo-goo-kart -s res://tests/essai_pentes_alpinus.gd -- /tmp/alpinus
godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_pentes_alpinus.gd -- /tmp/alpinus-60
godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/audit_sols.gd -- alpinus
godot --headless --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_alpinus.gd
xvfb-run -a godot --rendering-method gl_compatibility --resolution 640x360 --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_pentes_alpinus.gd -- /tmp/alpinus-visuel --visuel --mesure
```

Le premier argument utilisateur est le préfixe des sorties `.csv` et `.json`. `--mesure` désactive seulement les seuils de fluidité pour relever une référence ; les contrôles de contact, de saut et de pont restent actifs. `--visuel` limite le parcours à la descente de 140 m en 1000 cc et écrit une capture `.png` si un moteur d'affichage est disponible. Les résultats décrivent ces trajectoires déterministes, sans trafic, sans conditions réseau et sans mesure de fréquence réelle du rendu.
