# Arènes de bataille de GooGooKart

Cinq concepts pour des parties à huit karts. Les dimensions proposées couvrent l’emprise jouable, à comparer aux quelque 80 × 60 m de l’arène d’essai. Les hauteurs et les largeurs de passage sont des cibles de prototype.

[Ouvrir la galerie](galerie.html)

Concept validé, à construire : [Palais d’injustice](palais-d-injustice/README.md), un tribunal où le Vénérarbre est le juge.

## Lire les plans

| Repère | Signification |
|---|---|
| Disque orange numéroté | Point d’apparition de kart, 8 par arène |
| Cube cyan | Emplacement de cube bonus, 6 par arène |
| Arbre vert | Emplacement possible du Vénérarbre, un seul actif à la fois |
| Doubles chevrons blancs | Rampe, flèches vers le haut ou vers le bord de décollage |
| Bloc avec ombre portée | Couvert ou obstacle à contourner |
| Aplat hachuré | Surface dangereuse, précisée dans chaque fiche |

## Docks salés

**88 × 64 m.** Un quai au soleil rasant, entre béton salé, acier bleu marine, conteneurs rouge tomate et grue jaune. Deux piles décalées permettent de rompre la ligne de tir et ouvrent une diagonale centrale où se disputent les cubes. La rampe ouest monte sur un plateau de chargement à +2 m. Les flaques hachurées réduisent l’adhérence côté mer et le cercle pointillé matérialise le balayage de la charge suspendue.

**Point difficile dans Godot.** Donner une collision crédible à la charge mobile et signaler sa trajectoire aux huit joueurs. Les couverts, le quai et la rampe se prêtent aux primitives.

## Mine de braise

**84 × 64 m.** Une cuvette de basalte violet, éclairée par une ceinture de lave orange. Les rochers masquent les lignes de tir de part et d’autre des rails. La galerie nord à +4 m, desservie par deux rampes, offre un trajet haut pour éviter les wagonnets qui coupent l’arène d’est en ouest. La lave hachurée sanctionne les sorties latérales.

**Point difficile dans Godot.** Synchroniser les wagonnets et rendre leur arrivée prévisible des deux côtés des rails. Les rails, les terrasses et les rampes peuvent être bloqués en formes simples.

## Toits du néon

**90 × 68 m.** Trois toits de nuit, aux bords cyan et rose sur fond indigo. Les enseignes et les blocs de ventilation couvrent les flancs du grand toit bas, principal lieu de combat. Deux passerelles d’environ 8 m de large relient les toits arrière à +4 m. Des rampes opposées permettent de sauter le vide entre eux, avec un retour par les passerelles pour les karts qui évitent le saut.

**Point difficile dans Godot.** Régler les vitesses de décollage et la réception des karts pour rendre le saut fiable. Les silhouettes lumineuses doivent rendre lisibles le vide et les limites des passerelles.

## Lac gelé

**80 × 60 m.** Un lac alpin blanc et bleu ciel, avec une ouverture sombre hachurée au milieu. Les quatre blocs de glace destructibles protègent temporairement les deux trajectoires autour du trou. Le bord enneigé offre plus d’adhérence au prix d’un détour. Deux rampes de neige montent sur des bourrelets bas d’environ 1 m.

**Point difficile dans Godot.** Distinguer visuellement la glace roulable, la neige et l’eau ouverte, puis régler les transitions d’adhérence. Les blocs destructibles nécessitent un état de collision cohérent pour tous les joueurs.

## Place de l’Oculus

**130 × 110 m.** Une place au printemps, entre béton blanc, lettres bleues et dalles roses, qui se parcourt comme un circuit de 466 m. On monte à l’ouest sur le toit courbe d’un grand bâtiment, à +6 m, on redescend à l’est dans la cour arrière, puis on revient par le passage de 16 m sous le bâtiment. Un trou de 8 m au milieu du toit sert de raccourci. Le tram tourne sur la boucle ovale et renverse les karts.

**Point difficile dans Godot.** Guider les bots vers le cube du toit. Le tram peut reprendre le code des wagonnets de la Mine, sur une ellipse. L’image de trois quarts est une maquette, dont les karts sont agrandis.

[Fiche complète : plan, circuit, cotes, coordonnées et étapes](place-de-l-oculus/README.md)

## Première arène à construire

**Docks salés.** Un quai plat, des piles de boîtes et une rampe suffisent à tester les trajectoires, la visibilité entre karts et l’équilibre des points d’apparition. Les flaques et la grue peuvent être introduites après ces premiers essais.
