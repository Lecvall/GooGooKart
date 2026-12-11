# Chargements web : mesures et corrections

Mesuré le 11 décembre 2026 avec `outils/banc_chargement_web.cjs` (Chromium headless, WebGL par ANGLE/GL).
Avant = mvp e6abcb6 avec les seuls repères de mesure. Après = branche `kitoutou999/perf-chargement` (c7b6fa1 et suivants).
Les temps sont en millisecondes depuis l'ouverture de la page, ou depuis le clic « rejoindre » pour les connexions.

## Résultats

### Arrivée sur le site, profil neuf (cache vide)

| | Avant, local | Après, local | Avant, 20 Mbit/s | Après, 20 Mbit/s |
|---|---:|---:|---:|---:|
| Octets avant le menu | 26,5 Mo | **16,4 Mo** | 26,5 Mo | **16,4 Mo** |
| wasm reçu | 571 | 501 | 8 242 | **6 133** |
| pck reçu | 497 | 442 | 11 411 | **7 320** |
| Moteur démarré | 1 826 | 1 650 | 12 557 | **8 394** |
| Menu dessiné | 3 094 | 3 054 | 13 866 | **9 656** |
| Menu fluide (interactif) | 5 345 | 5 540 | 16 462 | **12 134** |
| Pauses > 50 ms visibles dans le menu | 3 (max 133) et un gel d'environ 2,3 s | **0** (le gel se passe derrière la page de démarrage animée) | 2 (et un gel) | **0** |

À 20 Mbit/s, le menu est utilisable **4,3 s plus tôt** (−26 %) et le téléchargement baisse de 38 %.
En local, le gain est nul : c'est la compilation WebGL qui domine, et elle reste la même.

### Menu → partie (connexion jusqu'à la première image jouable, 20 Mbit/s, profil neuf)

| Arène | Avant | Après |
|---|---:|---:|
| Essai (premier passage, avec préchauffage) | 5 111 | 4 383 |
| Docks (après l'essai) | 2 898 | 2 551 |
| Mine (après les Docks) | 2 771 | 1 978 |
| Retour au menu | 590 à 630 | 550 à 770 (inchangé) |

Les pauses de la connexion (jusqu'à 1,7 s) restent, mais elles ont lieu derrière l'écran de chargement, qui affiche désormais **une seule barre**, animée par le navigateur et donc fluide pendant ces pauses.
En jeu, les 3 premières secondes ne font aucune pause > 50 ms, avant comme après.

### Solo (`?solo=1`, profil neuf, local)

| | Avant | Après |
|---|---:|---:|
| Jouable | 6 806 | 7 909 |
| Pauses > 50 ms pendant les 3 premières secondes de jeu | **5 (max 283)** | **0 à 1** |

La pause de 3,7 s signalée par perf-jeu au départ de la manche solo est passée derrière l'écran de chargement, avec un préchauffage commun au multijoueur.
Le total est un peu plus long : c'est le prix de ce préchauffage.

### Visites suivantes (cache chaud)

Le pack et le wasm portent un nom à empreinte : ils sont servis en `immutable` et ne sont plus revalidés.
En local, le menu est dessiné vers 2,2 s et fluide vers 2,8 s, comme avant (2,0 et 2,4 s) : le cache de programmes de Chrome fait l'essentiel.

### Côté Pi

- `/api/salons` répond en moins de 1 ms sur le Pi, et en 70 à 90 ms via Cloudflare, ce qui est surtout le trajet. Rien à gagner côté serveur.
- Démarrage d'un salon (mesuré sur le port 9190, puis arrêté) : 650 à 690 ms, contre 350 à 480 ms en local.
  Un simple `godot --quit` prend déjà 718 ms sur le Pi : c'est le binaire **éditeur** de 138 Mo qui coûte.
  Un modèle d'export Linux arm64 démarrerait plus vite, mais ce n'est pas fait (voir « Ce qui reste »).

## Corrections apportées

1. **Fichiers à empreinte et brotli** (`outils/optimiser_web.cjs`, appelé par `outils/deployer_pi.sh`) :
   - le moteur et le pack sont renommés `index-<sha256>.*`, et la page est réécrite pour pointer dessus ;
   - chaque fichier est précompressé en `.br` (brotli 11) : wasm 39,5 → 6,9 Mo, js → 60 Ko ;
   - le rsync se fait en deux temps (fichiers d'abord, `index.html` ensuite), pour qu'aucune page ne référence un fichier pas encore arrivé.
2. **nginx** (`salons/googookart.nginx`, **non déployé**) : `brotli_static on`, cache `immutable` d'un an pour `/index-<16 hex>.*` et `Vary: Accept-Encoding`. Ces réglages ne touchent que le vhost `googookart`.
3. **Pack plus léger** (14,7 → 10,3 Mo, 9,4 Mo en brotli) :
   - les vignettes d'arènes et le ciel des Docks passent en WebP avec perte (qualité 0,95, PSNR de 40 à 43 dB, aucune différence visible) ;
   - les musiques de partie (`partie`, `docks`, `mine`, 4,7 Mo) sortent du pack Web : elles sont servies à côté et téléchargées pendant le menu par l'autoload `core/musiques.gd`, puis décodées à l'entrée en partie. Hors web, rien ne change (`load()`).
4. **Page de démarrage à la DA « Grille de départ »** (`web/coquille.html`) : logo, pourcentage réel du téléchargement, puis « Démarrage du moteur » et « Préparation du menu ». Elle reste devant le menu jusqu'à dix images fluides : le menu n'apparaît plus figé.
5. **Écran de chargement unique** (`ui/chargement.gd`) : une seule barre centrée (il y en avait deux), animée en HTML pour rester fluide pendant les compilations. Il sert maintenant aussi au solo.
6. **Préchauffage de la bonne arène** : la partie démarre directement sur l'arène du salon (`choisir_arene_initiale`), au lieu de l'essai puis d'un changement.
7. Repères de mesure (`core/banc.gd`), actifs seulement avec `-- --banc`.

`project.godot` ne reçoit qu'un autoload (`Musiques`).
`export_presets.cfg` reçoit la page personnalisée et l'exclusion des trois musiques, pour le préréglage Web seulement.
Le PC.pck présent dans `web/` n'est jamais téléchargé par le navigateur (c'est un lien de téléchargement) : il ne coûte rien aux visiteurs.

## Risques

- **À déployer ensemble** : le nouveau `deployer_pi.sh` et la config nginx. Sans `brotli_static`, les fichiers sont servis non compressés depuis le Pi (Cloudflare recompresse le wasm en zstd, mais le pack passe alors de 9,4 à 10,3 Mo). Vérifier `sudo nginx -t` avant de recharger : la config n'a pas pu être testée ici.
- **Cloudflare** : ajouter une règle de cache « Cache Everything » sur `/index-*` permettrait de profiter du `immutable` au bord du réseau (à faire dans le tableau de bord).
- **Un export web sans `optimiser_web.cjs`** n'a pas de musique de partie (avertissement « Musique introuvable »). Le jeu fonctionne, mais sans musique.
- Si le téléchargement d'une musique échoue, la partie se joue sans elle. La musique d'accueil et les bruitages restent dans le pack.
- Le solo met environ 1 s de plus avant d'être jouable, mais il ne saccade plus au départ.

## Ce qui reste à gagner

| Piste | Gain estimé | Coût |
|---|---|---|
| **wasm allégé** (modèle d'export sans physique 2D, godot_physics_3d, navigation, webrtc, enet, svg, openxr, text_server_adv→fb…) | wasm 39,5 → 24 à 27 Mo bruts, **−2,2 à −2,6 Mo** en brotli, compilation du wasm environ −35 % | Compilation emscripten et scons de 30 à 60 min, à refaire à chaque version de Godot. **Non fait, à demander.** |
| Packs séparés Docks / Mine (scènes et textures) | Environ −2,7 Mo avant le menu | Moyen : `load_resource_pack` à la demande, préchauffage à adapter |
| Moins de programmes WebGL (60 compilés à la première connexion, 50 dans la vitrine du menu) : partager les matériaux, unifier les variantes | De 1 à 3 s par premier chargement d'arène | Travail de rendu, à valider visuellement |
| Modèle d'export Linux arm64 pour les salons du Pi | De 718 à environ 200 ms par démarrage de salon (estimé) | Modèle officiel à télécharger, sans compilation |

## Relancer les mesures

```sh
# Export web, puis optimisation (fichiers à empreinte, brotli, musiques)
godot --headless --path goo-goo-kart --export-release Web /tmp/web/index.html
node outils/optimiser_web.cjs /tmp/web
godot --headless --path goo-goo-kart --export-pack "Serveur Linux" /tmp/goo.pck
# Banc : profil neuf, cache chaud, connexions essai/Docks/Mine, solo
nice -n 10 node outils/banc_chargement_web.cjs /tmp/web --pck-serveur /tmp/goo.pck --sortie /tmp/banc.json
nice -n 10 node outils/banc_chargement_web.cjs /tmp/web --pck-serveur /tmp/goo.pck --debit 20 --latence 30 --sortie /tmp/banc-20.json
```

Le banc a besoin de Playwright (`NODE_PATH`) et d'un Chromium (`BANC_CHROMIUM`, sinon celui de Playwright).
