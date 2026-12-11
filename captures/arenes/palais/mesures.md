# Palais d'injustice

## Circulation

L'audit Godot 4.7.2 passe sur la maquette grise puis sur la scène habillée. Il balaie 7 404 points sur 96 × 78 m, percute 21 volumes et franchit les sept accès en pente. La traversée sud mesure 84 m, le couloir audité entre les rangées 8 m et l'aire de rotation centrale 24 m de diamètre. Lancé à 14 m/s depuis l'estrade, le kart atterrit à z = −20 m, soit 7 m après la lèvre du saut et 14 m avant le centre du marteau.

Les quatre bancs du plan sont en deux rangées, avec 8,8 m libres entre leurs collisions chanfreinées. Les cubes ouest et est se trouvent au milieu de cette allée. Le pupitre des témoins, en acajou avec un registre ouvert, occupe l'axe du tapis. Sa façade arrondie guide les karts vers les passages latéraux. La table de la défense reste à l'ouest, la grille et les piles de livres derrière les murs. Les versants avant de l'estrade et l'accès latéral au jury complètent les rampes. Le saut central mesure 14 m de large.

## Essais ciblés

| Contrôle | Résultat |
|---|---|
| Audit des arènes, filtre `palais` | 0 erreur. Huit départs, six cubes, trois emplacements du Vénérarbre. |
| Passages au kart | À 14 m/s, le kart traverse l’allée entre les rangées sur 64 m et parcourt 36 m de chaque côté du pupitre. |
| Marteau | Huit impacts en 180 s. Le centre retire 100 PV, 4,75 m retire 50 PV, 6 m retire 0 PV. Le bouclier et l'invulnérabilité de réapparition protègent le kart. Une correction de l'horloge ne répète pas la frappe. |
| Synchronisation locale | Les deux clients ont enregistré le même impact à 13 ms d'intervalle. Leurs écarts au serveur sont respectivement de 7 et 6 ms. |
| Manche réseau de 60 s | Deux clients et quatre bots. Après ajustement de la marge de braquage autour des bancs, Aléatoire a parcouru 395 m, GooGoo 404 m, Margeniol 490 m et Hmigo 534 m. Arrêt maximal de 3,8 s, 21 cubes récupérés, six tirs et aucun replacement de dégagement. |
| Maillage fixe | Le contrôle des chevauchements relève 140 intersections de triangles parallèles de même orientation, chacune sous 0,0082 m². La plus grande est sur une jonction de moulures du mur. Les collisions sont indépendantes de ces faces. |
| Rendu de l'arène seule | 58 768 triangles avec les douze jurés, les vitraux et le voyant actif. La vue d'ensemble native donne 13 appels de dessin. Les maillages, la texture et les deux bruitages propres au palais pèsent 1 384 134 octets, en plus de l'arbre partagé du jeu. |
| Musique | Marche au clavecin, basson et timbales de 33,1 s. Boucle Ogg vérifiée et fichier servi séparément dans l'export Web. |

## Cadence Web

Mesures antérieures au rétablissement des quatre bancs et du pupitre. Export de production, Chromium avec accélération matérielle ANGLE/Vulkan sur Radeon RX 6750 XT, fenêtre de 1 280 × 720, quatre bots et un joueur connecté. La fenêtre de mesure couvre une alerte et une frappe.

| Entrée en jeu | Images mesurées | 95e centile | Intervalles > 50 ms | Maximum |
|---|---:|---:|---:|---:|
| Salon avec l'arène préchargée | 790 | 16,7 ms | 1 | 100 ms |
| Connexion directe par adresse | 779 | 16,7 ms | 2 | 250 ms |

La cible de 50 ms sur chaque intervalle reste dépassée ponctuellement. Les mesures de la partie incluent les pilotes, effets, ombres et interface. Le comptage de 13 appels ci-dessus concerne l'arène seule.

## Captures

Les rendus ont été enregistrés hors dépôt dans `/tmp/claude-1000/s/649980178419/scratchpad/rendus/palais/`.

| Fichiers | Vue |
|---|---|
| `ensemble.png`, `vitrine.png` | Salle entière et cadrage de la vignette du catalogue |
| `poursuite.png`, `trois-quarts.png`, `profil.png` | DJ Alpinus et Rémy à l'échelle du jeu, avec la caméra de poursuite et deux angles de comparaison |
| `alerte.png`, `impact.png` | Signal du disque et position du marteau à l'impact |
| `partie-web.jpg`, `virage-web.jpg` | Partie Web avec quatre bots et interface de jeu, avant le rétablissement des bancs |

## Fichiers de réalisation

La scène, les volumes, la navigation et le matériau sont dans `goo-goo-kart/arenes/palais/`. Les quatre GLB, deux sons et le vitrail sont dans `goo-goo-kart/assets/arenes/palais/`. Le vitrail a été créé avec ImageGen à partir d'une demande de panneau Art déco frontal, avec une balance dorée, un soleil ivoire et du verre émeraude, grenat et bleu pétrole. La vignette `ui/vitrine/arenes/palais.webp` vient du rendu Godot.

`outils/blender/palais/` contient la modélisation, le plan des solides et le script de capture. `outils/generer_musique_palais.py` produit la boucle `ui/musique/palais.ogg` et les bruitages. `tests/essai_palais.gd` couvre le marteau et le saut. Les points d'intégration sont le catalogue des arènes, la préparation Web du menu, le filtre d'export et le guide des arènes.
