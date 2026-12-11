# Objets et pouvoirs de GooGooKart

La [planche de rotation](rotation.png) montre les modèles de trois quarts avant, de profil et de trois quarts arrière. Les comparaisons ci-dessous utilisent la même caméra orthographique, la même lumière et le même cadrage pour les deux versions de chaque effet. Le [dossier de captures en jeu](jeu/) montre le HUD et les karts de la fusion avec `mvp` à `5043232`. La [planche des distances](distances.webp) reprend les vues en jeu à 3 et 20 mètres.

| Visuel | Changement | Triangles du modèle |
|---|---|---:|
| [Knacki froide](knacki_projectile.png) | Saucisse rose fumé, boyau courbé et ligaturé, manchette à damier, trois petits ailerons et fumée | 1 156 |
| [Mine glitch](mine_glitch.png) | Disque blindé, balises ambrées, couronne cyan, pixels en relief et écran à décalage RVB | 444 + 12 pour l’écran |
| [Drone de Margeniol](margeniol_drone.png) | Quatre rotors animés, coque kaki étoilée, télémètre rouge et tourelle double | 1 416 avec les quatre hélices |
| [Sbire de Vinaigre](vinaigre_sbire.png) | Tortue en survêtement à bandes, feutre, lunettes et carapace | 1 356 |
| [Bras de Hmigo](hmigo_bras.png) | Bras verts et manches à rayures jaune pâle selon la direction artistique de l’équipe, poings blancs indépendants de l’étirement | 1 496 pour les deux bras |
| [Bouclier](bouclier.png) et [éclatement](bouclier_eclatement.png) | Fresnel irisé, mailles hexagonales, reflet et éclats triangulaires | Sphère et fragments procéduraux |
| [Eau gazeuse](eau_gazeuse.png) | Bouteille à écusson sans marque, bulles, jet vert volumineux | 896 |
| [Carbo-man](carbo_glissade.png) | Personnage couché recouvert de sauce, bras en avant, yeux et traînée au sol | 1 836 |
| [Flaque de GooGoo](googoo_flaque.png) | Contour irrégulier lobé, nappes concentriques et bulles | 940 |
| [Onde de DJ](dj_onde.png) | Repères lumineux animés sur les anneaux, notes au front de l’onde | Anneaux procéduraux |
| [Cube bonus](cube_bonus.png) | Faces translucides, arêtes lumineuses, reflet mobile et point d’interrogation au centre | 12 hors lettrage |

Les triangles des dix GLB ont été comptés sur les indices exportés, hors particules, lettrages et traînées. Chaque GLB a une surface et utilise la peinture commune par couleurs de sommets. Les effets n’ajoutent aucune texture. Les hélices et les deux bras réutilisent leurs ressources. Les scènes sont instanciées et dessinées dans la vue de préchauffage existante, qui déclenche aussi une salve du drone. Le menu préchauffe le cube.

Le nuage de gaz et la fumée restent des particules sphériques. Les tirs du drone restent trois traits lumineux, les notes de DJ sont des glyphes et le cube garde ses angles droits. À 20 mètres, les grandes formes et les contrastes portent l’identification. L’écusson de la bouteille et les coutures des sbires se lisent sur les vues rapprochées.

Rémy conserve les deux scènes et le personnage de la base commune. Son nouveau modèle relève du chantier dédié. Le scénario graphique de Rémy a revérifié son tir, son accrochage et ses ordres après le rétablissement des scènes communes.

La régénération Blender et le contrat des scènes sont documentés dans le [guide des effets](../../../goo-goo-kart/effets/LISEZMOI.md).

## Vérification après fusion

Les exports Web Release utilisent GL Compatibility et les threads désactivés. Le PCK de `mvp` à `5043232` pèse 14 862 468 octets. Celui des nouveaux effets pèse 15 090 628 octets, soit **228 160 octets supplémentaires** pour un budget de 3 Mo.

Les six scripts Godot et les sept suites Python réseau, combat, cubes, partie, bonus, course et bots ont terminé avec un code 0. Le scénario des bots a enregistré 61 cubes, 11 roquettes et 32 pouvoirs. À la fermeture du test manette, Godot signale 16 objets et 8 ressources encore actifs. Le même test sur le témoin `5043232` donne les mêmes diagnostics.

Après la dernière retouche de la Knacki, trois essais graphiques ont validé sa création et son explosion ainsi que ses vues à 3 et 20 mètres. [Voir la capture rapprochée](jeu/knacki_3m.png).

Le banc de captures en jeu a terminé les scénarios avec le HUD de la fusion. La planche compare huit effets à 3 et 20 m en réglant la distance de la caméra photo. La révélation de la mine dépend de la distance **entre le kart et la mine**. Le scénario réseau contrôle séparément son masquage au loin et son apparition de près.

## Passe Chromium

La passe Chromium précède la dernière retouche de silhouette de la Knacki et le rétablissement du personnage de Rémy de la base commune. Cette retouche utilise la même scène, une surface et le même shader.

Le préchauffage a été confirmé pour chacun des 15 scénarios. Le pic des trois effets simultanés (Hmigo, Bouclier et Eau gazeuse) atteint **237 appels de dessin**, dans la plage demandée de 200 à 265. Aucun des quatorze scénarios d’effets et de conduite ne dépasse 50 ms.

**La cible globale de 50 ms échoue en Course.** Chromium a enregistré un intervalle de 399,9 ms à 467 ms du premier affichage mesuré. Le banc de Course mesure dès l’ouverture du WebSocket, alors que les autres scénarios commencent à la réception de la manche en cours. Le banc ne trace pas la cause de cet intervalle. Son code de sortie est 1. Une seule passe Chromium a été exécutée.

```text
Scénario images maximum_ms intervalles_supérieurs_à_50_ms
knacki 173 33.5 0
boost 162 16.8 0
popups 126 16.8 0
mine 313 16.8 0
bouclier 265 16.8 0
flaque 144 16.8 0
aleatoire 143 16.8 0
bras 168 16.8 0
missile 157 16.8 0
drone 264 16.8 0
carbo 160 33.3 0
vinaigre 152 16.8 0
dj_alpinus 156 16.8 0
conduite 137 16.8 0
Appels de dessin au pic avec trois effets : 237
course 909 399.9 1
  intervalle 399.9 ms à 467 ms du premier affichage mesuré

```

## Démarrage de Course après fusion avec `90a2ff3`

Le morceau de partie dure 96 secondes. Le kart local le chargeait et le jouait pour la première fois au moment où il ajoutait aussi le HUD. Le banc de Course mesure déjà à ce moment-là. Dans la passe Chromium de diagnostic, préparer sa première lecture derrière l’écran de connexion a pris **294,1 ms**. Relancer ensuite le même flux sur un nouveau lecteur a encore pris **46,2 ms**. Le maximum mesuré en Course est passé de 399,9 à **116,7 ms** (une image sur 931, à 183 ms du début de mesure). Le chronométrage confirme le coût audio, sans attribuer tout le reste de l’image à un shader ou à un modèle.

La correction finale prépare et met en pause **le lecteur de la partie** avant l’ouverture du WebSocket, puis reprend la même voix à l’apparition du kart. Si le serveur choisit une autre arène que celle annoncée par le salon, sa musique prime. Les pilotes sculptés partagent aussi leurs maillages de buste et de tête entre le préchauffage et la course. Avant cette correction, chaque instance parcourait les indices des primitives et recréait toutes les surfaces. Chaque pilote conserve ses propres nœuds animés et surcharges de matériaux.

La passe unique sous verrou a mesuré 16,8 à 33,4 ms au maximum dans les treize scénarios d’effets individuels. Le scénario de trois effets simultanés a attendu en vain le boost. Le serveur du banc omettait `conduite` dans la liste des scénarios qui équipent le pilote A. La liste a été corrigée. Le code Chromium de cette passe est 1. Les 116,7 ms correspondent au premier préchauffage audio. Le maximum Web de la version finale avec reprise de la voix et partage des surfaces reste à mesurer.

Sur la version finale intégrant aussi les menus et commandes de `main` à `4dd0876`, le contrôle natif vérifie l’identité de la voix avant et après reprise, la lecture de la bonne musique si l’arène change, et le partage des maillages avec des nœuds animés distincts. L’instanciation de GooGoo prend 7,029 ms à froid puis 0,061 ms en cache, celle de Hmigo 5,470 ms puis 0,049 ms. Le scénario de conduite corrigé mesure **233 appels de dessin** au pic en rendu natif avec les trois effets visibles.

Les sept tests Godot (arènes, dégâts, Docks, kart, manette, mine et piste), puis les suites réseau, partie et bonus ont terminé avec un code 0. Le test manette valide ses commandes et signale 20 objets et 10 ressources encore actifs à la fermeture.
