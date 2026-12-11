# Passation — audit FPS en partie (branche kitoutou999/perf-fps)

Le [rapport final](../fps.md) regroupe les mesures et la validation de la branche.
Les étapes ci-dessous conservent le contexte de la passation initiale.

Tâche d'origine : mesurer, profiler et optimiser la fluidité en partie (natif et Chromium mono-thread),
rapport final attendu dans `captures/perf/fps.md`. La branche contient `mvp` d8f0643 fusionné.

## Références

- Référence « avant » : commit `85c5588` (ancien mvp) + uniquement la sonde du banc
  (`goo-goo-kart/core/banc_jeu.gd` de cette branche). Pour la reproduire : `git worktree add /tmp/ref 85c5588`,
  copier la sonde actuelle dans `/tmp/ref/goo-goo-kart/core/`, importer, exporter.
- La copie figée du projet n'est pas conservée (scratchpad perdu).
- Un export intermédiaire `mvp` d8f0643 pur (sans les optimisations de cette branche) est à refaire
  pour séparer les gains du chargement (préchauffage des pilotes) de ceux de cette branche.

## Résultats « avant » (dossier `avant/`, tableau dans `avant/tableau.md`)

Machine : AMD Renoir, Godot 4.7.2 GL Compatibility, 900 × 540, 1 humain + 7 bots (8 pilotes différents),
60 s par arène, salves mine + bouclier toutes les 4 s (« sans » = sans salves).
Le PC était partagé avec d'autres workers pendant les mesures : bruit possible.

- **Natif** : 60 FPS sur les 5 arènes, ~5 ms CPU par image (scripts 1,9–2,9 ms dont la physique,
  Jolt 0,5 ms, rendu CPU 1,3 ms), GPU 0,9–1,6 ms, 145–240 appels de dessin en moyenne (max 460),
  64k–193k primitives en moyenne. Seules pointes : 40–90 ms isolées (compilations au premier usage).
- **Chromium (WebGL2/ANGLE)** : 57–59 FPS en moyenne. Temps actif navigateur 12–13,6 ms en moyenne,
  14–16,8 ms au p95 (budget 16,7). **Scripts 7,2–8,6 ms par image** (physique surtout : ~3,3× le natif),
  rendu CPU 1,2–2,6 ms. Première image de partie : 5,5–7,5 s (compilations WebGL), puis **4 à 16 images
  > 50 ms par minute en cours de partie** (jusqu'à 800 ms), souvent sans nouvel effet de pouvoir : premier
  affichage d'un pilote, d'un décor ou de particules (relevés `accrocs` dans les JSON).
  Le préchauffage des pilotes arrivé avec mvp d8f0643 devrait en supprimer une partie : à remesurer.
- **Machine modeste** (`avant/tableau-machine-modeste.md`) : Chromium CPU bridé ×4 → **13 FPS** sur les
  5 arènes (image moy. 74–77 ms, scripts ~60 ms par image, rendu CPU 5–15 ms) : le goulot est le CPU,
  scripts et physique d'abord. En 1920 × 1080 : 55–59 FPS, quasi identique à 900 × 540 (GPU non limitant ici).
  Conséquence : la qualité adaptative (ombres, échelle 3D) aidera peu une machine lente en CPU ; le gain
  doit venir des scripts physiques (étape 4) et des accrocs de compilation.
- `avant-web/` : sorties brutes de la série Chromium « avant » (export avec la sonde finale).
- Ablations natives headless (essai, par tick physique) : physique des callbacks 1,8 ms dont rigs 0,15 ms,
  sons 3D 0,2 ms (+0,23 ms en process) ; le reste est la conduite des karts (move_and_slide, rayons) et les bots.
- Le banc d'origine ne faisait **jamais déraper** (les bots ne dérapent pas) : l'avis demandé par
  l'utilisateur sur le coût du dérapage n'est pas encore mesuré (options prêtes, voir plus bas).

## Outils créés

- `outils/banc_jeu.cjs` : 5 arènes par défaut ; options `--arenes`, `--sans-effets`, `--derapage`,
  `--variante NOM`, `--qualite haute|auto|0..3`, `--resolution WxH`, `--max-fps N`, `--cpu-lent N`
  (Chromium bridé), `--moteur "args"`, `--projet DIR` (natif), `--profil BASE` (profil CPU Chromium de 15 s).
  Chromium : `NODE_PATH=/tmp/docks_pw/node_modules`
  `DOCKS_CHROMIUM=~/.cache/ms-playwright/chromium_headless_shell-1255/chrome-headless-shell-linux64/chrome-headless-shell`.
- `goo-goo-kart/core/banc_jeu.gd` (sonde) : par image scripts `_process`, scripts `_physics_process`,
  étape Jolt, rendu CPU/GPU, appels, primitives, objets ; régime établi (après 5 s) ; `accrocs` (> 40 ms
  avec effets apparus) ; variantes `sans_ombres`, `sans_pilotes`, `sans_decor`, `sans_hud`,
  `sans_etiquettes`, `sans_particules`, `sans_sons`, `sans_rig`, `sans_combat_visuel`, `derapage_tous`,
  `chronos` (temps par famille de nœuds : karts, rigs, sons, combat, pouvoirs, cubes, arène, hud,
  bruitages, étiquettes, effets, caméra, popups — réordonne les rappels, diagnostic seulement).
- `outils/tableau_fps.py` (tableau Markdown), `outils/profil_web.py` (résumé .cpuprofile ; le wasm n'a
  pas de noms de fonctions, seule la part JS/WebGL est lisible), `outils/profil_scripts.py`
  (agrège `godot -d --profiling` ; une seule image par seconde, peu fiable), `outils/audit_rendu.gd`
  (inventaire statique pilotes/arènes), `outils/capturer_pilotes.gd` (photos + appels/primitives par
  pilote, et `--comparer A B`), `outils/generer_lods.gd` (LOD pour des ArrayMesh .res).

## Optimisations codées (état)

1. **Pilotes sculptés GooGoo et Hmigo fondus en une surface** (palette de texels sans filtrage pour
   couleur et rugosité) + LOD générés au premier instanciement — `karts/visual/modele_sculpte.gd`,
   `modele_googoo.gd`, `modele_hmigo.gd`. **Vérifié visuellement** : identique de près (écart ≤ 1/255),
   appels de dessin 45 → 23 (GooGoo) et 43 → 23 (Hmigo) dans une scène à 4 cascades. Coût : +15 ms
   (natif) à la première création de chaque modèle. Le décor du menu (route.gd) garde ses surfaces.
2. **LOD du châssis et des roues** (`assets/skart/modeles/.../GoKartBody.003.res`, `kartWheel02_grooves.res`,
   générés par `outils/generer_lods.gd`). **Vérifié** : primitives à 30 m divisées par ~2 (Rémy 13,7k → 6,9k),
   PSNR 50–61 dB à 12 et 30 m (quelques pixels de contour).
3. **Qualité adaptative** `core/qualite_adaptative.gd`, ajoutée par `partie/partie.gd` (nœud « Qualite »,
   hors headless). Niveaux : 1 = 2 cascades et 60 m d'ombre, 2 = sans ombres, 3 = rendu 3D à 75 %.
   Baisse après deux fenêtres de 2 s à moyenne > 1,2 × cible ; remontée retentée après 20 s.
   **Non vérifiée** (ni en jeu ni au banc).
4. **Sons 3D sans recherche d'Area3D** (`area_mask = 0`, aucune Area3D de bus dans le jeu) —
   `core/sons.gd`, `partie/bruitages.gd`. **Non mesuré.**

## Étapes restantes (dans l'ordre)

1. Exporter la branche et `mvp` d8f0643 pur (sonde copiée), puis passer optimiser_web sur chaque export :
   `godot --headless --path goo-goo-kart --export-release Web /tmp/e/index.html && node outils/optimiser_web.cjs /tmp/e`.
2. Mesurer (un seul Chromium à la fois, `nice -n 10`) :
   `node outils/banc_jeu.cjs web 60 /tmp/e` ; idem `--sans-effets` ; `web 40 /tmp/e --cpu-lent 4` ;
   `web 40 /tmp/e --resolution 1920x1080` ; `--derapage` et `--variante derapage_tous` (question de
   l'utilisateur sur le dérapage) ; `--variante chronos --arenes essai,docks` (postes de scripts web) ;
   variantes `sans_ombres`, `sans_pilotes`, `sans_hud`, `sans_particules`, `sans_sons` pour le classement.
   Natif : `node outils/banc_jeu.cjs natif 60` (et `--sans-effets`).
3. Vérifier la qualité adaptative : `--cpu-lent 4 --qualite auto` (le champ `qualite` du JSON donne le niveau
   final) et qu'elle reste au niveau 0 en natif et en Chromium normal.
4. Selon `chronos` : alléger les scripts web les plus coûteux sans changer le comportement (ex. caches
   dans `combat.gd` / `pouvoirs.gd` / `bruitages.gd`) ; ne pas toucher physique, collisions, réseau.
5. Accrocs en cours de partie : identifier les premiers affichages restants après le préchauffage de mvp
   (particules de dérapage et de turbo non préchauffées : piste prioritaire), en lien avec le worker chargement.
6. Rédiger `captures/perf/fps.md` (tableau avant/après par arène natif et web, classement des postes,
   optimisations, pistes restantes et coûts) avec `outils/tableau_fps.py`.
7. Tests : `goo-goo-kart/tests/*.gd`, `outils/essai_reseau.py`, `outils/essai_partie.py`, un à la fois.
8. `git merge mvp` si mvp a bougé, commits en français, worker_done (pas de push ni de déploiement).

## Validation de la reprise

- L'export intermédiaire de `mvp` avec la même sonde existe encore dans
  `/tmp/claude-1000/s/532019581829/scratchpad/web-mvp`. L'export initial de la branche,
  avant la suite des optimisations de scripts, a été refait dans
  `~/.cache/googookart/audit-fps/web-branche`.
- `diagnostic/auto-lent.json` relève le niveau 3 et l'échelle 0,75 sur Essai et Docks
  après 24 s à CPU ralenti ×4 (15,0 et 19,4 FPS en régime établi). Ce relevé confirme
  l'activation des paliers sur Chromium. Une comparaison à qualité haute sur le même
  export et la même durée est nécessaire pour chiffrer le gain.
- Un essai Godot headless avec des temps d'image simulés couvre les trois baisses, la
  remontée, la remise à zéro de la fenêtre entre deux manches et le rétablissement de
  l'échelle 3D d'origine au retour au menu.
- Le banc de dérapage forcé sélectionne les nœuds `KartEffets` par leur nom dans les karts
  et compte les karts concernés. Le scénario de dérapage normal compte les ticks où
  le pilote local dérape au sol. La variante sans particules masque les émetteurs CPU
  et GPU, y compris ceux créés après le début du banc.
- Le profil Chromium de l'export initial de la branche, sur 15 s établies, attribue au
  pont WebGL 17,4 % du temps d'échantillonnage sur Essai et 19,2 % sur Docks. L'appel natif
  `getParameter` sous `blitOffscreenFramebuffer` en représente à lui seul 13–14 % du total.
  Le pont audio représente 12,4 à 13,4 %, surtout `setVolume` et `_syncPlaybackRate`.
  Ces parts incluent le temps d'attente et recoupent les chronos moteur. Elles se relèvent
  avec `outils/profil_web.py` sur les profils `~/.cache/googookart/audit-fps/avant-profil-*.cpuprofile`.
- `ui/menu.gd::_preparer_rendu` déclenche déjà les étincelles, un éclat de palier, la
  poussière et le turbo dans un SubViewport. Un accroc au premier dérapage peut encore
  dépendre de la variante de rendu en arène. L'attribution demande une trace du premier
  affichage en partie.
