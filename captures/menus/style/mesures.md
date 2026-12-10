# Grille de départ • validation du 10 décembre 2026

Le client public du commit `a15b265` a rejoint le serveur du Pi par WSS avec le pilote de la version de l’époque. Sur Chromium, ANGLE/OpenGL et Radeon Renoir à 1152 × 648, la sélection du pilote prend **16,67 ms/image** sur 120 images, pour 40 appels WebGL médians. La même sélection prend 16,39 ms/image sous Xvfb/llvmpipe à 60 images/s.

| Conduite en ligne | Mesure |
|---|---:|
| Durée | 122,45 s |
| Intervalles rAF | 7347 |
| Intervalle médian | 16,70 ms |
| Intervalle maximal | 16,80 ms |
| Intervalles > 50 ms | 0 |
| Sauts / dérapages / turbos | 20 / 20 / 5 |

L’indicateur de chargement a été présent pendant 3,90 s avant l’arrivée en jeu. Le plus long intervalle rAF avant la conduite, démarrage du moteur inclus, atteint 2399,90 ms. Le trait animé utilise le compositeur du navigateur pendant les appels WebGL synchrones.

| Mesure Godot dans Chromium | Choix du pilote | En partie |
|---|---:|---:|
| Mémoire des textures (octets) | 28823580 | 14532841 |
| Ressources chargées | 54 | 66 |
| Portrait de Menthe, bitume, thème en cache | 3 / 3 | 0 / 3 |
| Vignette de l’arène d’essai en cache | Non | Non |

La vignette d’arène est libérée dès la fermeture de sa grille. Le compteur de ressources inclut les modèles, matériaux et effets du jeu. Un aller-retour par Échap suivi d’une seconde connexion a reproduit la libération des quatre ressources.

Le PCK Web public passe de 4 517 720 à 5 766 032 octets, soit **+1 248 312 octets** pour le restylage et le chargement. Les deux tests Godot et les quatre essais Python passent. Deux clients WSS ont chacun reçu les deux pilotes de la version de l’époque, avec 25,54 m de déplacement répliqué et un écart moyen de 0,83 m. Les essais locaux couvrent également le choix par défaut (-1), la correction d’un indice invalide et deux joueurs avec le même pilote.

[Captures avant](avant/) · [Captures après](apres/) · [Pilotes, concept et jeu](pilotes-concept-jeu.webp) · [Arènes, concept et jeu](arenes-concept-jeu.webp) · [Données et journaux](releves.tar.gz)
