# Menus Grille de départ

Les mesures historiques ci-dessous portent sur le commit `ee74311`. Les fichiers 01 à 04 montrent le jeu sous Godot et Xvfb en 1152 × 648, avec le salon de démonstration activé. Les fichiers 05 et 06 viennent de Chromium sur le site public.

- [Ouvrir le jeu dans le navigateur](https://googookart.davidtom.ovh)
- [Télécharger le pack PC pour Godot 4.7.2](https://googookart.davidtom.ovh/GooGooKart-PC.pck)
- [Lire le statut public du Pi](https://googookart.davidtom.ovh/statut.json)

## Reproduire les essais

Depuis la racine du dépôt, ces commandes lancent le jeu, puis le parcours de capture avec des pressions et relâchements de boutons de manette simulés.

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --path goo-goo-kart -- --demo-menus
# Dans deux autres terminaux, lancer d’abord ces deux processus :
# godot --headless --audio-driver Dummy --path goo-goo-kart -- --serveur --face-a-face
# godot --headless --audio-driver Dummy --path goo-goo-kart -- --rejoindre 127.0.0.1 --pseudo Menthe --pilote 0
XDG_DATA_HOME="$(mktemp -d)" xvfb-run -a godot --audio-driver Dummy --path goo-goo-kart --max-fps 60 \
  --script "$PWD/outils/capturer_menus.gd" -- --demo-menus
```

Le parcours passe par Multijoueur (A), Créer un serveur (X), Retour (B), le salon protégé de démonstration (croix et A) et Annuler (B). Il vérifie le focus de la liste, du premier champ de création et du champ secret. Le pack PC téléchargé se lance avec `godot --main-pack GooGooKart-PC.pck`.

## Contrôles fonctionnels

- Import et lancement headless de 300 images, essais Godot de dégâts et de conduite, puis essais Python de combat, cubes, partie et réplication réseau.
- Lecture du pseudo après fermeture et deuxième lancement. En fenêtre 650 × 750, refus de connexion à une adresse manuelle fermée, retour sur la ligne officielle avec le message et le focus, affichage « Hors ligne » sur échec HTTP.
- Le serveur du Pi remplace `~/googookart/web/statut.json` toutes les deux secondes. Le menu le relit toutes les cinq secondes, avec un paramètre anti-cache. Cloudflare a répondu `CF-Cache-Status: DYNAMIC`. Le service utilise `--statut %h/googookart/web/statut.json`.
- La vitrine utilise un modèle visuel, une lumière et une grille sans physique. Sa vue à demi-résolution est redessinée au changement de cadrage si la rotation est désactivée. Le modèle, la peinture, le décor, la caméra et la rotation sont réglables dans [vitrine_menu.tres](../../goo-goo-kart/ui/vitrine/vitrine_menu.tres).

## Intégration du choix des pilotes et des arènes

Depuis la liste, A ouvre les huit portraits. La croix et le survol actualisent la vitrine. B annule, A mémorise le pilote et connecte le client. Les indices de `--pilote` vont de 0 (Menthe) à 7 (Réglisse), et -1 utilise l’apparence par défaut. Depuis Créer, le champ Arène ouvre six cartes. A sur l’arène d’essai ou B restitue le formulaire et le focus.

Les captures 07 à 10 montrent la sélection d’arène, deux pilotes survolés et les karts répliqués sur le client Aléatoire avec une caméra de preuve. Le parcours natif a mesuré 16,39 ms/image sur les 120 images du choix de pilote sous Xvfb/llvmpipe, limité à 60 images/s.

## Mesures du 10 décembre 2026

| Essai | Images | Temps d’image | Appels de dessin |
|---|---:|---:|---:|
| Accueil natif, Godot 4.7.2, Xvfb et llvmpipe, limite à 60 images/s | 120 | 16,39 ms en moyenne | 19 (moniteur Godot) |
| Accueil Chromium, ANGLE/OpenGL sur Radeon Renoir, 1152 × 648 | 120 | 16,67 ms en moyenne | 18 (médiane des appels WebGL) |
| Conduite Chromium sur le site public, 122,5 s | 7 348 | 16,7 ms médian, 16,8 ms maximal | 51 à 113 (échantillons Godot) |

Le banc de [diagnostic web](../diagnostic-web/mesures.md) a réalisé 20 sauts, 20 dérapages et 12 turbos. **Aucun intervalle rAF supérieur à 50 ms en conduite** sur cet essai. Le chargement initial et la préparation avant conduite restent visibles, avec un intervalle maximal de 2,30 s. Cacher le parent des particules pendant le premier essai avait provoqué un blocage de 389 ms au dérapage. La version livrée masque uniquement les maillages du kart dans la vue de préparation et continue à dessiner les émetteurs.

La capture 06 montre un client PC connecté et **1 / 8** dans la liste publique. Entrée a connecté Chromium comme deuxième pilote, puis Échap a restauré la liste et son focus. Les [relevés bruts](releves.tar.gz) comprennent les temps rAF, les journaux PC et navigateur, le parcours et les sorties des tests. La création effective de salons et l’authentification de salons privés restent à implémenter.

## Habillage et chargement

Les six captures d’avant et les planches concept/jeu sont dans [style](style/) ; celles d’après sont les captures 01 à 04, 07 et 08 de ce dossier. Le thème commun `ui/theme/grille_depart.tres` utilise des bordures SVG découpées en neuf zones, le bitume WebP répétable et la police Nunito Italic à graisse 950 sous OFL. Les animations de focus et de titre s’arrêtent après 160 et 220 ms. La vitrine immobile conserve sa dernière image.

Le client détruit le menu avant de préparer les effets, l’arbre et l’arène. Une barre progresse par étapes sur plusieurs images. Sur le Web sans threads, un trait animé par le compositeur accompagne les compilations WebGL synchrones. Échap en partie recharge la liste. Avec `?diag_images=1`, les lignes `MEMOIRE` de la console donnent les octets de textures, les ressources et le cache avant et après le chargement.
