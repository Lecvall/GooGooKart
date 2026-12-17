# Le Grand Tirage · décor jouable

Les panneaux et accessoires en papier sont montés sous `Piste/Decor`. La mise en scène reprend les [concepts du mur nord, de la déviation et de la régie](previews/v2/le-grand-tirage-v2.html).

[Six vues du Grand Tirage en course à 500 cc](../../../captures/aleatoire-piste/animations/grand-tirage.webp)

| Secteur | Mise en scène |
|---|---|
| Ville, de 0 à 32 % | Des jetons dorés et des guirlandes encadrent les tribunes. Un kiosque à droite, visible depuis le damier sous le HUD, reprend les trois rouleaux du portique et affiche « TIRAGE », « PERDU » ou « GAGNÉ » dans son propre cadre. Le portique garde son titre et les confettis descendent à l’approche du kart. Hmigo allonge ses bras devant le Vénérarbre et se fait repérer. Rémy retourne son rébus « Lève le pied ». Les tribunes s’agitent au passage des karts. |
| Lagune, de 32 à 65 % | L’encre remonte sur le bitume en coulures et en gouttes aux reflets verts. GooGoo gonfle ses joues, arrose d’un jet courbe le Vénérarbre sur son chariot, puis s’éponge le front pendant que l’arbre dégouline. Carbo-man glisse sur le ventre, disparaît dans la vague et ressort la tête en bas. DJ Alpinus sursaute au rythme de son pupitre. Des gerbes montent le long de la rive. |
| Régie, de 65 à 100 % | Les bandes de pellicule perforées, les rails rouges et les croix de placement marquent la chaussée. Les projecteurs balayent les plateaux et le bitume. À gauche, un halo détache le grand Vénérarbre et Margeniol trottine sous son gland. Sur le tréteau de droite, la corde de Vinaigre rompt et les trois tortues retombent sur le dos. Les grandes caméras à bobines, claps et néons rouges prolongent le décor jusqu’au retour en grille. |

## Fabrication et rendu

Les [portraits de la vitrine](../../../goo-goo-kart/ui/vitrine/pilotes/) et les silhouettes de l’atlas d’origine servent de références. Les [sources des clins d’œil](previews/v2/sources.md) décrivent les références du jeu. Les rouleaux réutilisent la [pellicule d’Aléatoire](../../../goo-goo-kart/assets/pilotes/aleatoire/pilote.png).

Cinq images au total ont été générées avec le script d’API `~/.config/googookart/image.sh`, modèle `gpt-image-2.6-sunburst`, qualité `medium`. La première planche réunit façades, tribune, caméra, échafaudage et boules de loto. La deuxième passe ajoute quatre planches et demande les dessins suivants dans le même style d’encre et d’ivoire, en se référant aux personnages du jeu.

- GooGoo au repos, joues gonflées, penché avec la bouche ouverte, puis soulagé et s’épongeant le front.
- Carbo-man confiant, surpris par la vague, pris sous le rouleau puis rejeté la tête en bas.
- Vinaigre et ses deux sbires qui prennent appui, tirent à fond, volent lorsque la corde rompt puis restent sur le dos.
- Un jeton debout sur un socle Art déco, une gerbe à reflets verts, une grande caméra avec un ruban de film en S et un clap avec un voyant rouge.

Les gags principaux répartissent leurs quatre poses redessinées sur huit cels. Les appuis sont recalés et les étapes du jet suivent une courbe de Bézier, avec un filet secondaire, des gouttes et des coulures. Les autres gags reprennent leurs découpes de la première passe avec des cels décalés. Les boucles tournent de 4 à 8 images/s. Le public réagit aux karts qui passent devant ses tribunes.

L’atlas du décor et de ses animations fait **1 536 × 1 152**, soit **980 982 octets** en WebP sans perte. Les maillages de 64 m partagent la matière de découpe alpha. `papier.gdshader` sélectionne les cels par les UV et le temps et anime les gerbes et les confettis selon la distance de la caméra. La qualité basse maintient les peintures des trois secteurs et coupe les confettis, les gerbes mobiles, le balayage, le grain animé et la réaction du public. Les personnages éloignés et le ciel se figent. Le réglage des particules peut diviser la population de confettis et de gouttes par deux ou la couper.

La frise d’horizon reste visible sur tout le tour. La trame révèle les façades progressivement entre 266 et 159 m, avant le seuil de culling des lots à 385 m. Les peintures du bitume utilisent les UV en mètres et un filtrage à la taille du pixel. Les motifs complexes se concentrent sur les bas-côtés pour laisser la ligne centrale et les objets lisibles.

## Conduite et collisions

Les empreintes SHA-256 de la courbe cuite, des formes de collision en coordonnées globales et des placements sont identiques à celles de `main` (`4ddbf9d`). La boucle mesure 1 058,35 m sur 14 m de large. Le viaduc compte 4 484 triangles de collision. Les 45 portes, les 8 places de grille, les 15 points de cubes, les quatre îlots, les trois plaques et les quatre rampes ont été contrôlés. Le décor crée zéro enfant en headless.

Les essais du décor animé ont validé 105 contrôles de rampes et une course à chacune des cylindrées 500 et 1 000 cc. Après intégration, l’essai à 500 cc confirme les 135 portes pour le pilote et pour le bot, la chute, le replacement, la reprise et les plaques turbo. La planche reprend six vues du roulage à 500 cc.

## Mesures Web

Avant l’intégration à `main`, les trois versions ont été mesurées avec `outils/mesurer_grand_tirage.py` dans Chromium, sur Radeon RX 6750 XT avec WebGL 2, à 1 280 × 720, qualité haute. Chaque série comporte 1 155 images à chaud et zéro intervalle à 33 ms ou plus.

| Mesure | Original | Première passe | Après la deuxième passe |
|---|---:|---:|---:|
| Temps d’image médian | 16,70 ms | 16,70 ms | 16,70 ms |
| Temps d’image p95 | 16,80 ms | 16,90 ms | 17,20 ms |
| Appels de dessin, médiane / maximum | 46 / 82 | 47 / 86 | 48 / 87 |
| Mémoire des textures | 47,32 Mio | 49,53 Mio | 50,99 Mio |
| Pack Web de production | 45,53 Mio | 46,36 Mio | 46,95 Mio |

Le pack augmente de **1 483 648 octets**, soit **1,41 Mio** par rapport à l’original. Les captures restent hors du projet exporté. Les contrôles graphiques couvrent le profil bas et les deux niveaux de réduction des particules sur Godot natif. Le débit sur téléphone reste à mesurer.

Après intégration, une comparaison locale avec `4ddbf9d` sur la même carte graphique, avec le HUD et les effets de vitesse normaux, donne une médiane de 16,7 ms dans les deux versions. Le p95 passe de 16,9 à 16,8 ms. Le plus long intervalle du premier tour passe de 59,7 à 44,9 ms. Chaque deuxième tour comporte 1 155 images, toutes sous 33 ms.

## Essayer en local

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --path goo-goo-kart \
  -- --solo --mode course --piste res://modes/course/aleatoire/aleatoire.tscn \
  --bots 3 --balade 0 --cylindree 500
```
