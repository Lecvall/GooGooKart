# Le Grand Tirage · décor jouable

`res://modes/course/aleatoire/decor/decor.tscn` s’instancie au transform identité sous le `Path3D Piste`. Les distances ci-dessous suivent la longueur cuite de la courbe. Le décor se compose de panneaux et de surfaces plates sans collision. La piste fournit le viaduc, les obstacles, les chevrons, le ciel et l’éclairage. Les éléments du jeu conservent leurs couleurs.

| Secteur | Mise en scène | Capture avec la caméra de poursuite |
|---|---|---|
| Ville, 0–0,32 | Le clapperboard ouvre sur trois fenêtres qui font tourner les huit visages du vrai pilote. Plus loin, Hmigo tente de masquer le Vénérarbre et Rémy présente le rébus « Lève le pied ! ». | [Portique à −2 m](captures-decor/portique.png) · [Mur nord à 158 m](captures-decor/mur-nord.png) · [640 × 360](captures-decor/mur-nord-640.png) |
| Lagune, 0,32–0,65 | GooGoo arrose le chariot, Carbo-man surfe sur le ventre et DJ Alpinus pose en Chill Guy. Les écumes sont des sprites et la nappe d’encre est mate. | [Lagune à 437 m](captures-decor/lagune.png) |
| Régie, 0,65–1 | Les tréteaux donnent sur un écran où surgit le Vénérarbre. Vinaigre et ses sbires tirent une corde, Margeniol porte un gland et la caisse de régie cache la manette et la perruque du juge. | [Régie à 813 m](captures-decor/regie.png) |

## Fabrication

ImageGen de Codex a produit les planches transparentes des trois scènes, les silhouettes de ville, l’écume, les nuages et le clapperboard. Les prompts demandaient quatre cutouts par planche, des silhouettes et poses reconnaissables depuis la piste, sans paysage intégré. Les références sont les [concepts](previews/v2/le-grand-tirage-v2.html), les [portraits de la vitrine](../../../goo-goo-kart/ui/vitrine/pilotes/) et le [visage original du Vénérarbre](../../../goo-goo-kart/effets/venerarbre_konami.webp). Le buste d’Hmigo a été capturé depuis son [modèle GDScript](../../../goo-goo-kart/karts/visual/pilote_hmigo.tscn) et raccordé à des bras télescopiques dessinés pour le gag. Les fenêtres du portique utilisent directement la [pellicule d’Aléatoire](../../../goo-goo-kart/assets/pilotes/aleatoire/pilote.png). Les [sources des clins d’œil](previews/v2/sources.md) distinguent les mécaniques et mèmes attestés des inventions.

L’atlas transparent monochrome fait 1 024 × 1 024, soit **100 746 octets** en WebP sans perte et **255 850 octets** importés par Godot 4.7.2. Son plafond brut RGBA8 avec tous les niveaux de mipmap est d’environ **5,33 Mio**. Les lots statiques utilisent une seule matière à découpe alpha, sans tri transparent ni ombre par sprite. La frise à l’horizon partage le lot du sol. Les autres lots couvrent 64 m de piste et se masquent à distance. Trois fenêtres, une vague et le grand Vénérarbre sont les seuls sprites animés. Leur minuterie s’exécute à 8 Hz et ne déplace que les sprites proches de la caméra.

## Vérification

Captures réalisées dans une copie isolée de Godot 4.7.2 avec `--audio-driver Dummy`, GL Compatibility et llvmpipe, en plaçant un vrai kart Aléatoire sur le circuit et en le suivant avec `KartCamera`. Les deux résolutions ont chargé les trois scènes sans erreur. Le couloir de conduite a été contrôlé sur les panneaux verticaux tout autour de la boucle, dont le virage à 690 m qui était masqué dans la première passe. En mode headless, `Decor` crée **0 enfant**.

| Mesure locale | Portique | Mur nord | Lagune | Régie |
|---|---:|---:|---:|---:|
| Appels de dessin de la scène | 23 | 18 | 22 | 22 |
| Avec le décor masqué | 12 | 12 | 13 | 12 |

Le décor fixe totalise 18 maillages et 776 triangles pour la boucle. Les appels ci-dessus comparent des images ponctuelles de la scène de capture. Le banc de performance natif et Chromium de l’intégration mesure la partie complète.
