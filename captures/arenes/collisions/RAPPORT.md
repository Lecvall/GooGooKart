# Collisions et dimensions des arènes

| Arène | Emprise avant | Emprise après | Traversée libre à 14 m/s |
|---|---:|---:|---:|
| Essai | 64 × 64 m | 96 × 78 m | 84 m, 6,00 s |
| Docks salés | 88 × 64 m | 96 × 78 m | 84 m, 6,00 s |
| Mine de braise | 82 × 61 m | 96 × 76,7 m | 84 m, 6,00 s |

L’audit échantillonne une bande libre de 8 m et un disque libre de 20 m de diamètre dans chaque arène. Sur une dalle sèche, le vrai kart standard à la butée tourne avec un rayon de **3,64 m à 7 m/s** (110,22°/s) et **8,51 m à 14 m/s** (94,30°/s). La fenêtre de mesure dure 4 s après 2 s de stabilisation. La cible de 8 m laisse une marge au-delà des deux rayons à mi-vitesse. Les règles et le contrat d’audit pour Toits du néon et Lac gelé sont dans [le guide des arènes](../../../goo-goo-kart/arenes/LISEZMOI.md).

### Ce qui a changé

- **Essai.** La dalle, les murs et les quatre couverts avaient déjà des collisions. Le tremplin avait une collision générée par le CSG. Il utilise un volume convexe explicite sur une pente de 16 m et de 2,6 m de haut. Les couverts sont écartés, les quatre murs ferment le périmètre et trois emplacements pour le Vénérarbre complètent les huit départs et six cubes.
- **Docks salés.** Les huit barils, six plots et bornes d’amarrage étaient traversables. Les cinq Jersey reposaient sur des boîtes plus petites que le décor. Le socle dépassait du volume de la grue et les trois gardes faisaient 0,38 m d’épaisseur. Les accessoires ont désormais des volumes présents sur serveur et clients. Les Jersey suivent leurs convexes et le socle est couvert par un cylindre. Les gardes font 0,55 m d’épaisseur. Le sud possède une passe visible de 20 m qui mène à la mer et au replacement. La rampe ouest passe de 10 à 12,5 m pour le même gain de 2 m. Le gabarit des conteneurs est conservé.
- **Mine de braise.** Les wagonnets infligeaient des dégâts par proximité sans corps physique. Ils arrêtent désormais le kart et repoussent la caméra. Les bordures maçonnées et balises stoppent le kart au lieu de le laisser poursuivre vers les anciennes parois invisibles. Trois passes laissent fonctionner les chutes dans la lave. Le plancher artificiel du bassin est retiré pour laisser le replacement fonctionner même si un dégât de lave ne s’applique pas. Les rampes passent de 14 à 16,7 m pour 4 m de montée. Les îlots de colonnes, l’auvent nord et les traversées de rails restent en place à l’échelle du plan agrandi.

Le kart et la caméra reprennent les réglages de `mvp` après la fusion de `9562e36`. Le passage de 28 à 14 m/s explique la réduction de la cible d’emprise. La caméra teste le décor sur la même couche que le kart. Sur les Docks, les flaques gardent leur effet local sur l’adhérence.

### Captures

Les vues de dessus utilisent la même échelle avant et après. Le jaune indique le contour du sol jouable et le cyan les volumes de collision du décor. La vue de poursuite prend le même repère de départ dans chaque version.

| Arène | Dessus | Poursuite |
|---|---|---|
| Essai | [Avant](essai-avant-dessus.jpg) · [Après](essai-apres-dessus.jpg) | [Avant](essai-avant-jeu.jpg) · [Après](essai-apres-jeu.jpg) |
| Docks salés | [Avant](docks-avant-dessus.jpg) · [Après](docks-apres-dessus.jpg) | [Avant](docks-avant-jeu.jpg) · [Après](docks-apres-jeu.jpg) |
| Mine de braise | [Avant](mine-avant-dessus.jpg) · [Après](mine-apres-dessus.jpg) | [Avant](mine-avant-jeu.jpg) · [Après](mine-apres-jeu.jpg) |

Pour refaire les prises sur la branche courante, importer le projet puis lancer le script de capture.

```sh
CAPTURE_PHASE=apres nice -n 10 godot --path goo-goo-kart --audio-driver Dummy \
  --resolution 1280x720 -s ../outils/capturer_collisions.gd
```

### Vérifications Godot et régressions

| Arène | Rayons verticaux | Volumes accessibles percutés à 28 m/s | Résultat |
|---|---:|---:|---|
| Essai | 7 488 | 9 | Aucun trou ou passage à travers détecté |
| Docks salés | 7 488 | 56 | Aucun trou ou passage à travers détecté |
| Mine de braise | 7 212 | 55 | Aucun trou ou passage à travers détecté |

Les quatre trajets de chute déclenchent un replacement. Les quatre trajets de rampe atteignent leur hauteur attendue. Les six tests Godot passent, ainsi que réseau, combat, cubes, partie, course, bots et les seize scénarios de bonus. Les scénarios de cubes et de bonus utilisent les positions ou un équipement de test explicite, car l’agrandissement a déplacé les objets et changé les trajectoires de rebond. Le test à sept bots observe 58 cubes ramassés, 10 roquettes et le remplacement d’un bot par un second client.

### Manches réseau

Chaque manche dure 60 s à partir de la présence des deux clients et quatre bots. Une première manche aux Docks a relevé un arrêt de 6,3 s. Les bots essaient maintenant de reculer plus tôt, puis se replacent après trois échecs. Les mesures finales écartent le temps d’attente après une élimination et les distances parcourues par téléportation.

| Arène | Trajet cumulé par bot | Plus long arrêt observé dans un rayon de 2 m | Cubes | Roquettes des bots | Replacements de dégagement |
|---|---:|---:|---:|---:|---:|
| Essai | 360 à 479 m | 5,1 s | 25 | 5 | 3 |
| Docks salés | 344 à 466 m | 4,3 s | 20 | 2 | 5 |
| Mine de braise | 417 à 521 m | 4,7 s | 20 | 5 | 2 |

Les trois manches se terminent sans erreur dans les journaux du serveur et des deux clients.

### Toits du néon à 14 m/s

Une emprise de 139 × 116 m correspond à 9,9 s et 8,3 s sur les deux dimensions brutes. Elle dépasse la cible de 5 à 6 s si ces axes forment de longues traversées vides. Les huit groupes de couverts peuvent justifier cette emprise si les plateformes et passerelles donnent un choix de trajectoire ou un point d’intérêt tous les 70 à 84 m au plus. Le résultat dépend de la distance par les passages réellement roulables. Appliquer le même audit avec les altitudes des planchers et mesurer ces trajets avant de compacter la carte.

### Budget de décor Web

| Décor | Triangles du décor avant | Triangles du décor après | Ressources propres dans le PCK avant | Après |
|---|---:|---:|---:|---:|
| Docks salés | 47 381 | 43 221 | 1 489 484 octets | 1 415 692 octets |
| Mine de braise | 57 503 | 54 303 | 1 717 852 octets | 1 628 588 octets |

Les triangles comptent les maillages du décor et leurs instances avant culling, hors ombres, karts, objets et interface. Le PCK inclut l’alignement et les entrées de l’arène. Les vignettes de menu, la musique et les ressources communes sont hors de ce périmètre.

### Passe Chromium finale

Un seul navigateur Chromium a lancé successivement les Docks et la Mine à 1 280 × 720, avec quatre bots, sur AMD Radeon Renoir via ANGLE OpenGL ES 3.2. La mesure en jeu commence après le retrait du chargement Godot. Le parcours comprend un virage en accélération et le jeu continue jusqu’à la fin de la fenêtre.

| Arène | Intervalles en jeu | p95 | Maximum | Intervalles > 50 ms | Pic de triangles / appels toutes passes |
|---|---:|---:|---:|---:|---:|
| Docks salés | 554 | 16,7 ms | 66,7 ms | 1 | 221 223 / 420 |
| Mine de braise | 551 | 16,8 ms | 66,6 ms | 1 | 281 920 / 545 |

Le seuil de 50 ms en jeu reste à atteindre sur les deux cartes. Le volume de décor baisse et les maxima de triangles soumis restent sous ceux des mesures historiques, tandis que les appels augmentent dans le jeu complet après fusion de `mvp`. Ce parcours ne permet pas d’attribuer les deux pointes au décor, au chargement différé, aux effets ou à l’ordonnancement de la machine. Au chargement, les maxima distincts sont de 1 916,5 ms et de 1 383,2 ms.

Le banc prend un export Web release et un environnement Node où Playwright est disponible.

```sh
nice -n 10 node outils/essai_docks_web.cjs /chemin/export - docks mine
```

### Suivi des pointes Web

La passe instrumentée a été réalisée après avoir déplacé la fin du fondu musical, la suppression du viewport de préchauffage et trois images de la caméra locale derrière l’écran de connexion. Sur 556 intervalles en jeu, les Docks plafonnent à 33,4 ms, avec un p95 de 16,7 ms. La reprise de l’audio après la première touche a été observée sur les deux cartes, environ une seconde après la fin du chargement.

Dans la Mine, l’intervalle de 83,3 ms initialement classé en jeu se termine 7,1 ms avant le marqueur de fin de chargement. Deux pointes de 66,7 ms surviennent ensuite vers 1,38 s et 4,41 s. Chacune coïncide avec la liaison d’un programme WebGL et une tâche longue de 81 ms et 68 ms respectivement. Les derniers relevés Godot voisins placent la physique à environ 3 ms, et le kart roule déjà sur la galerie lors de la première pointe. Ce profil oriente le diagnostic vers le rendu, sans identifier le matériau exact. Les corps de la Mine sont présents au chargement.

La version finale prépare de nouveau les matériaux des effets après la réception de la Mine, avec son environnement et son brouillard. Le banc classe aussi les intervalles par horodatage réel de l’image au passage du chargement. L’audit Godot et l’export Web passent avec ces derniers changements. Leur effet sur les deux pointes de la Mine reste à confirmer dans Chromium, puisque l’unique passe autorisée a déjà été utilisée.

### Validation du préchauffage de la Mine

L’unique passe Chromium de confirmation, sur le commit `b9fb350` avec le préchauffage des effets dans le brouillard, a mesuré **557 intervalles en jeu, un maximum de 16,8 ms, un p95 de 16,7 ms et aucun intervalle supérieur à 50 ms**. Les deux pointes précédemment observées ne se sont pas reproduites sur ce parcours. Le pic en jeu toutes passes atteint 256 618 triangles et 379 appels. Au chargement, le maximum est de 1 983,2 ms, avec 10 intervalles supérieurs à 50 ms sur 34.

Le test Chromium précède la fusion de `mvp` à `5043232`. La fusion conserve le préchauffage et intègre notamment le modèle du kart, Hmigo, les bruitages, les musiques, le correctif manette et les effets.

Après la fusion, les sept scripts Godot se terminent avec un code 0. Le test manette valide les quatre boutons sur les appareils 0, 1 et 2, puis le moteur signale 28 instances et 14 ressources encore présentes à la fermeture. Le test réseau mesure 19,27 m de déplacement répliqué et un écart moyen de 0,32 m. Le test de partie valide la victoire, le tableau final et la réinitialisation de la manche suivante.
Sur les deux minutes du test bots, les sept bots ramassent 60 cubes, tirent 15 roquettes et activent 32 pouvoirs. Le renfort remplace un bot, puis le bot reprend sa place quand le renfort se déconnecte.
