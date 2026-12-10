# Mesure des pauses de GooGooKart sur le web

Le 10 décembre 2026, Chromium 159 (Playwright, fenêtre de 1152 × 648, ANGLE/OpenGL sur AMD Radeon Graphics Renoir) a rejoint seul le serveur public via WebSocket. Chaque mesure utilise un navigateur neuf, le HTML, le JavaScript et le Wasm de production. Pour la comparaison, Playwright substitue uniquement le PCK exporté localement à la réponse HTTP de même nom. Les deux PCK utilisent le même diagnostic Godot. Le client natif headless utilise Godot 4.7.2 à 60 images/s et la même adresse WSS.

## Parcours et compteurs

Vingt cycles alternent gauche et droite. À chaque cycle, le pilote accélère pendant 1 s, braque et maintient Espace pendant 1,25 s, relâche le dérapage et continue tout droit pendant 1 s, puis freine et braque pendant 2,85 s avant de réaccélérer. Les rebonds et les collisions peuvent faire diverger légèrement les trajectoires.

Le seuil de 50 ms porte sur la différence entre deux horodatages consécutifs de requestAnimationFrame. Les deux bornes doivent appartenir à la période de conduite. Les intervalles du chargement et de la connexion sont enregistrés séparément. Le diagnostic Godot mesure l'intervalle réel entre deux appels de traitement avec une horloge monotone. Les moniteurs TIME_PROCESS et TIME_PHYSICS_PROCESS sont des statistiques du moteur et peuvent représenter une période antérieure.

L'option `?diag_images=1` dans le navigateur ou `-- --diag-images` en natif journalise les images lentes, les transitions du kart et un échantillon toutes les cinq secondes. Elle est inactive par défaut. MEMORY_STATIC vaut zéro dans l'export web release. Le banc relève donc également chaque appel JavaScript de croissance de la mémoire WebAssembly, les arrivées WebSocket et les appels WebGL potentiellement bloquants.

## Avertissement de l'étape 7

La console a émis quatre fois le message suivant, avec le suffixe indiqué uniquement sur la quatrième occurrence.

```text
[.WebGL-0x21b403b29000]GL Driver Message (OpenGL, Performance, GL_CLOSE_PATH_NV, High): GPU stall due to ReadPixels
[.WebGL-0x21b403b29000]GL Driver Message (OpenGL, Performance, GL_CLOSE_PATH_NV, High): GPU stall due to ReadPixels (this message will no longer repeat)
```

La session historique utilisait Chromium avec SwiftShader autorisé et réalisait une capture d'écran. Son journal ne permet pas d'attribuer l'avertissement à une instruction du jeu. Aucune capture d'écran n'a été prise pendant les mesures de conduite.

## Résultats en conduite

| Client | Durée | Images rAF | Intervalles > 50 ms | Maximum rAF |
|---|---:|---:|---:|---:|
| Web avant | 122,6 s | 7 310 | 4 | 383,3 ms |
| Web après | 122,5 s | 7 349 | 0 | 16,8 ms |
| Natif headless | 123,3 s | sans affichage | 0 (horloge Godot) | — |

Avant correction, les deux premières pauses se terminent à 20:26:41.584 et 20:26:41.967 UTC, lors du premier dérapage. Sur leurs 250,1 et 383,3 ms, les lectures synchrones de COMPILE_STATUS et LINK_STATUS ont occupé respectivement 216 et 349 ms (appels de plus de 5 ms). Le premier turbo produit un intervalle de 83,4 ms à 20:26:42.484 avec 26 ms de ces mêmes lectures. Aucun appel readPixels ni agrandissement du tas Wasm pendant ces parcours. Un autre client a rejoint à 20:27:19.553 pendant 27 s. La quatrième pause de 83,4 ms accompagne son arrivée et son origine exacte reste indéterminée.

Le correctif fait dessiner le kart, ses particules, le cube et leurs ombres dans une petite vue isolée avant la première connexion et conserve les matériaux jusqu'au premier dessin du kart en partie. Le coût se retrouve au chargement (plus long intervalle de 2,12 s). La conduite conserve le rendu et les commandes habituels. Le parcours corrigé comporte 20 sauts, 20 dérapages et 11 turbos. Les compteurs restent entre 1 731 et 1 737 objets, avec 153 nœuds, 51 à 105 appels de dessin et un tas Wasm final de 112 066 560 octets. Le natif a effectué 20 sauts, 18 dérapages et 7 turbos.

Cette mesure couvre un navigateur, un pilote graphique et deux minutes par version. Les blocages aléatoires après plusieurs minutes de conduite restent à documenter s'ils persistent. Une capture de l'onglet Performance accompagnée de la console, du navigateur et du GPU permettra de comparer leur signature.
