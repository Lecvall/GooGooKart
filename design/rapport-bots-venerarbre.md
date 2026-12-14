# Difficulté des bots au Vénérarbre

Cause : la conduite recherchait toujours l’arbre ; le contrôleur à pied remplaçait les angles par ceux de la cible à chaque pas et tirait sans interruption, sans lire `commandes.niveau`.

La difficulté existante `--bots-niveau facile|normal|difficile` pilote maintenant les deux comportements. Le normal correspond au moyen demandé.

| Paramètre | Facile | Normal | Difficile |
| --- | ---: | ---: | ---: |
| Recherche volontaire de l’arbre | Jamais | Moins de 18 m | Toujours |
| Attente avant activation après contact | 4 s | 1,2 s | 0,25 s |
| Réaction à une nouvelle cible | 1,1 s | 0,45 s | 0,22 s |
| Rotation maximale | 65 °/s | 130 °/s | 220 °/s |
| Dispersion uniforme par axe | ±9 ° | ±3,9 ° | ±2,7 ° |
| Rafale / pause | 0,2 / 1,2 s | 0,4 / 0,65 s | 0,6 / 0,35 s |
| Intervalle de suivi | 0,3 s | 0,16 s | 0,08 s |
| Vitesse angulaire faisant perdre la cible | 55 °/s | 100 °/s | 180 °/s |

Un mur ou une cible à plus de 80° du regard coupe le tir et impose une nouvelle acquisition. Les décisions restent dans la physique serveur. Les dégâts restent de 8 par balle et la cadence maximale reste de 10 balles/s ; les pauses diminuent naturellement le débit moyen des bots. Le tir humain conserve sa dispersion précédente.

Depuis la prise en compte du châssis et du pilote, les anciennes dispersions donnaient
59,65 % en normal et 85,70 % en difficile sur ce banc. Les nouvelles dispersions
rétablissent les plages prévues. Les bots ne reçoivent aucune aide à la visée.

## Mesure reproductible

Commande : `godot --headless --path goo-goo-kart --script tests/essai_difficulte_venerarbre.gd`.

Godot 4.7.2, graine 20261212, 36 000 pas à 60 Hz par niveau (600 secondes simulées). Cible kart à distance horizontale constante de 20 m, mouvement latéral sinusoïdal sur un arc de ±0,4 rad, vitesse maximale 6 m/s. Tireur immobile, scène sans occultation à hauteur de 40 m ; contrôleur réel, dispersion réelle, balayage et dégâts réels du serveur. PV remis à 100 à chaque pas pour mesurer sans réapparition. La latence réseau et le déplacement du tireur ne sont pas simulés ; ces taux caractérisent ce scénario précis et ne prédisent pas tous les combats.

| Difficulté | Touches / balles tirées | Taux |
| --- | ---: | ---: |
| Facile | 65 / 1283 | 5,07 % |
| Normal | 674 / 2285 | 29,50 % |
| Difficile | 2177 / 3790 | 57,44 % |

L’essai impose les plages <15 %, 25–35 % et 55–65 %. Il vérifie la décision réelle de conduite (facile conserve son but ordinaire, difficile vise l’arbre), le seuil de proximité normal, le ramassage fortuit facile et son attente d’activation, la réaction, la rotation limitée et la perte de cible sur mouvement rapide ou occultation.

Commande complémentaire : `godot --headless --path goo-goo-kart --script tests/essai_bot_venerarbre.gd -- --arene docks`.
Résultat : actif=true, parcours=13,50 m, 3 tirs, cible à 92 PV. Le parcours autonome existant reste fonctionnel au niveau normal.

Les deux essais passent ; les deux imports initiaux nécessaires au worktree ont été effectués et les fichiers `.import` parasites restaurés individuellement.
