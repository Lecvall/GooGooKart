# Préchauffage WebGL par carte

## Mesure

Une manche solo de 25 s par configuration, huit karts, bots et salves du [banc de jeu](../../../outils/banc_jeu.cjs). Les colonnes « 25 s » incluent le départ. La fenêtre « établi » reprend le [protocole FPS](../fps/8a1c0d0/protocole.md) et écarte les cinq premières secondes et l’image qui les traverse. Les pics et les nombres d’images au-delà de 50 ms sont mesurés par Godot, les liaisons WebGL par Chromium sur les 25 dernières secondes du banc. Les limites de ces deux horloges peuvent différer d’une image. La durée de chargement correspond à la présence de la barre HTML de la carte, hors téléchargement initial et décompte de Course.

| Carte | Qualité | Pic 25 s (ms) | > 50 ms sur 25 s | Pic établi (ms) | > 50 ms établi | Chargement (s) | Appels linkProgram |
|---|---|---:|---:|---:|---:|---:|---:|
| Le Blocus 2 | Basse | 562,3 → 125,6 | 23 → 6 | 562,3 → 30,5 | 13 → 0 | 15,64 → 17,62 | 25 → 0 |
| Le Blocus 2 | Élevée | 479,3 → 48,7 | 14 → 0 | 479,3 → 23,9 | 8 → 0 | 14,52 → 16,60 | 25 → 0 |
| Docks | Basse | 1 087,3 → 741,2 | 10 → 2 | 90,9 → 39,9 | 4 → 0 | 17,07 → 15,07 | 25 → 0 |
| Docks | Élevée | 800,2 → 351,2 | 5 → 1 | 27,8 → 23,9 | 0 → 0 | 15,70 → 13,62 | 19 → 0 |
| La Voie Lardon | Basse | 442,8 → 130,0 | 16 → 7 | 340,9 → 33,8 | 2 → 0 | 16,94 → 16,93 | 25 → 0 |
| La Voie Lardon | Élevée | 342,7 → 54,6 | 10 → 1 | 293,5 → 34,1 | 2 → 0 | 13,38 → 14,54 | 27 → 0 |

Sur les six passages après modification, aucun appel à `linkProgram` ni contrôle de programme ou de shader de plus de 5 ms dans la fenêtre WebGL. Des à-coups restent au départ, en particulier sur Docks. La pointe de 741 ms se termine à 1,14 s et sa cause reste à déterminer. Le résultat ne couvre ni toutes les combinaisons d’effets, ni un changement de qualité en cours de jeu, ni les pilotes graphiques des téléphones.

[Relevés avant](avant.jsonl) · [Après](apres.jsonl) · [Contrôle natif](natif.jsonl)

## Ce qui change

Le [rendu Compatibility](https://docs.godotengine.org/en/latest/tutorials/performance/pipeline_compilations.html) compile lors du dessin. Sur Le Blocus 2, les programmes tardifs comprennent des variantes avec instanciation et avec ou sans éclairage ponctuel. La seule vue de la grille ne suffit pas à dessiner les lots dont la distance d’affichage est limitée.

Le chargement dessine les matériaux sur des supports ordinaires et instanciés, les modèles complets des pilotes avec leurs éclairages, les particules, les effets de Bataille et de Course, les pop-ups et la grille du HUD. Un monde temporaire reprend l’environnement et les soleils de la carte après application du profil graphique. Il ajoute une passe éclairée sur les cartes à lampes. Les objets temporaires disparaissent avant de rendre la main au joueur. Une carte annoncée par le salon est préparée avant connexion, une piste reçue par RPC avant validation de l’inscription.

## Reproduction

Référence Web sur `a2451b5` (ultis Course inclus). Version mesurée après modification sur `3b401cd`, qui inclut aussi un correctif de combat de la balade. La balade est désactivée pour ces mesures. Le rebase suivant ajoute le circuit Hmigo, hors tableau. Même machine AMD Renoir, Chromium headless via ANGLE OpenGL ES, Godot 4.7.2 Compatibility, 900 × 540, un test à la fois en priorité basse. Le profil bas impose la qualité 2 et un ralentissement CPU ×2. Un seul passage exploitable par ligne et par version, machine partagée. Les deux références basses Docks et Voie Lardon ont été reprises après les essais modifiés car les fichiers initiaux étaient tronqués.

Suivre la [préparation des exports](../fps/8a1c0d0/protocole.md) avec le banc de cette révision. Ici le serveur local utilise les fichiers non compressés, donc la préparation a été arrêtée après le traitement du pont audio, des empreintes et de la musique, avant Brotli. Une copie de diagnostic du banc a également conservé les définitions GLSL des programmes liés pour identifier les variantes. Ces sources ont été retirées des relevés.

```bash
for profil in "2 2" "haute 1"; do
  for carte in "--pistes blocus_2" "--arenes docks" "--pistes voie_lardon"; do
    nice -n 10 node outils/banc_jeu.cjs web 25 "$export_web" --balade 0 \
      --qualite "${profil% *}" --cpu-lent "${profil#* }" $carte
  done
done
```

## Contrôles complémentaires

Les six manches Web cumulent 146 → 0 appels à `linkProgram`, 78 → 17 images au-delà de 50 ms départ inclus et 29 → 0 en régime établi. Le banc a déclenché sept salves par manche, sauf sur Docks en basse avant modification (six).

En natif X11 à 60 FPS avec audio Dummy, aucune image au-delà de 50 ms sur les trois essais après modification. Pics de 22,7 ms sur Le Blocus 2 (élevée, 8 s), 28,9 ms sur Docks (basse, 6 s) et 23,6 ms sur Hmigo (élevée, 6 s). Godot signale six ressources encore utilisées à la fermeture de Docks. Le banc tolère ce diagnostic de sortie.

En réseau local, une copie instrumentée de `banc_bonus_web.cjs --course` confirme le préchauffage avant l’arrivée du premier kart et atteint les résultats avec deux joueurs. Le contrôle des intervalles retourne néanmoins 1. Il mesure dès l’ouverture de la socket, avant que le serveur communique la piste. Lors du dernier essai, la barre disparaît à 13,19 s. Cinq intervalles supérieurs à 50 ms se terminent pendant le chargement, dont un de 4,98 s. Un intervalle de 300 ms se termine à 13,83 s, sans nouvelle liaison WebGL après retrait de la barre. Ces mesures réseau distinctes précèdent le rebase sur les cylindrées.

Après rebase sur `d3147e8` (cylindrées), un [nouveau passage Web sur Le Blocus 2 en basse](rebase.json) confirme zéro liaison en jeu, avec un chargement de 18,10 s. La cadence varie entre passages. Sur ce dernier essai le pic atteint 204,8 ms et 20 images dépassent 50 ms départ inclus. En régime établi, une image dépasse 50 ms et le maximum atteint 62,1 ms.
