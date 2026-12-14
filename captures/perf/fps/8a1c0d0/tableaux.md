# Temps par image et coûts de rendu

Les FPS, intervalles et dépassements décrivent le régime établi. Le pire intervalle et les coûts par poste incluent le départ. Une case vide de mesure GPU Web est normale.

## Chromium ×2, qualité basse

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 48.6 | 20.59 / 16.80 / 48.60 / 94.90 | 129 / 934 | 77 / 46 | 11.35 | 0.73 | 3.01 / — | 18.0 / 43.8 | 130 / 552 | 76k / 208k |
| docks | après | 59.8 | 16.73 / 16.70 / 19.80 / 24.80 | 38 / 980 | 2 / 0 | 7.78 | 0.66 | 2.63 / — | 14.0 / 19.6 | 124 / 561 | 71k / 212k |
| blocus_2 | avant | 49.7 | 20.11 / 16.80 / 32.20 / 78.20 | 511 / 511 | 47 / 18 | 10.25 | 0.58 | 4.80 / — | 18.0 / 31.8 | 281 / 344 | 598k / 776k |
| blocus_2 | après | 55.1 | 18.15 / 16.70 / 21.20 / 35.80 | 558 / 558 | 16 / 7 | 7.91 | 0.55 | 4.07 / — | 14.9 / 20.3 | 189 / 211 | 175k / 233k |

## Docks, reprise de Chromium ×2 dans l’ordre inverse

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 57.6 | 17.35 / 16.70 / 22.20 / 33.20 | 73 / 1031 | 12 / 3 | 9.84 | 0.63 | 2.50 / — | 15.8 / 23.6 | 124 / 560 | 71k / 212k |
| docks | après | 56.2 | 17.78 / 16.60 / 26.60 / 44.90 | 189 / 1027 | 27 / 8 | 8.43 | 0.72 | 3.10 / — | 15.3 / 24.3 | 132 / 561 | 72k / 212k |

## Docks, seconde reprise de Chromium ×2 dans l’ordre inverse

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 56.2 | 17.79 / 16.80 / 28.10 / 32.90 | 52 / 962 | 11 / 1 | 9.93 | 0.66 | 2.68 / — | 16.0 / 27.0 | 124 / 553 | 71k / 208k |
| docks | après | 59.8 | 16.72 / 16.60 / 19.50 / 23.80 | 44 / 935 | 3 / 0 | 7.24 | 0.62 | 2.77 / — | 13.3 / 17.2 | 126 / 553 | 73k / 208k |

## Chromium, qualité élevée

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 60.0 | 16.67 / 16.70 / 18.70 / 20.80 | 25 / 772 | 0 / 0 | 5.59 | 0.33 | 1.63 / — | 10.4 / 13.1 | 152 / 604 | 128k / 277k |
| docks | après | 60.0 | 16.66 / 16.70 / 19.30 / 21.30 | 26 / 965 | 0 / 0 | 4.43 | 0.33 | 1.87 / — | 9.5 / 12.9 | 156 / 604 | 126k / 277k |
| blocus_2 | avant | 56.3 | 17.75 / 16.60 / 18.60 / 23.20 | 508 / 508 | 6 / 6 | 5.29 | 0.28 | 2.93 / — | 11.3 / 14.0 | 277 / 346 | 589k / 776k |
| blocus_2 | après | 56.6 | 17.65 / 16.70 / 19.10 / 20.90 | 533 / 533 | 7 / 6 | 4.32 | 0.27 | 3.02 / — | 10.7 / 14.5 | 277 / 346 | 588k / 772k |

## Natif, qualité basse

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 60.0 | 16.68 / 16.67 / 18.50 / 20.03 | 52 / 311 | 1 / 1 | 3.35 | 0.55 | 1.82 / 1.20 | — | 123 / 561 | 72k / 212k |
| docks | après | 59.6 | 16.77 / 16.69 / 18.94 / 20.95 | 118 / 118 | 2 / 1 | 3.46 | 0.62 | 1.71 / 1.17 | — | 150 / 561 | 88k / 212k |
| blocus_2 | avant | 59.7 | 16.74 / 16.67 / 18.79 / 19.93 | 82 / 82 | 4 / 2 | 3.42 | 0.48 | 2.01 / 4.36 | — | 289 / 348 | 619k / 778k |
| blocus_2 | après | 58.6 | 17.05 / 16.68 / 18.74 / 20.00 | 261 / 261 | 4 / 3 | 3.82 | 0.54 | 2.20 / 1.85 | — | 196 / 211 | 188k / 232k |

## Natif, qualité élevée

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 32.1 | 31.11 / 16.53 / 114.01 / 131.66 | 147 / 147 | 104 / 99 | 5.03 | 0.94 | 1.86 / 1.50 | — | 174 / 612 | 144k / 280k |
| docks | après | 60.0 | 16.67 / 16.65 / 18.52 / 20.88 | 35 / 45 | 2 / 0 | 3.27 | 0.52 | 1.47 / 1.43 | — | 165 / 610 | 138k / 280k |
| blocus_2 | avant | 60.0 | 16.67 / 16.69 / 18.80 / 19.50 | 33 / 73 | 0 / 0 | 3.35 | 0.47 | 1.94 / 4.44 | — | 289 / 347 | 619k / 774k |
| blocus_2 | après | 53.3 | 18.77 / 16.63 / 19.65 / 79.37 | 89 / 89 | 35 / 33 | 3.63 | 0.58 | 1.97 / 4.41 | — | 290 / 347 | 623k / 773k |

## Natif, qualité élevée, deuxième série en ordre inverse

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| docks | avant | 60.0 | 16.67 / 16.69 / 18.75 / 19.90 | 25 / 38 | 0 / 0 | 3.38 | 0.55 | 1.64 / 1.50 | — | 194 / 612 | 152k / 281k |
| docks | après | 59.9 | 16.69 / 16.63 / 18.72 / 21.38 | 55 / 55 | 1 / 1 | 3.17 | 0.53 | 1.49 / 1.51 | — | 173 / 612 | 141k / 281k |
| blocus_2 | avant | 60.0 | 16.67 / 16.73 / 18.95 / 19.65 | 28 / 31 | 0 / 0 | 3.20 | 0.46 | 1.91 / 4.30 | — | 289 / 348 | 619k / 778k |
| blocus_2 | après | 60.0 | 16.68 / 16.66 / 18.73 / 19.51 | 49 / 50 | 1 / 0 | 3.36 | 0.47 | 2.04 / 4.28 | — | 289 / 347 | 619k / 773k |

## Circuit GooGoo, natif, qualité basse

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| googoo | avant | 59.8 | 16.72 / 16.66 / 18.40 / 19.58 | 76 / 125 | 1 / 1 | 3.52 | 0.60 | 2.43 / 6.33 | — | 406 / 475 | 2099k / 2160k |
| googoo | après | 59.9 | 16.71 / 16.66 / 18.61 / 20.57 | 52 / 52 | 3 / 2 | 3.42 | 0.57 | 1.84 / 2.28 | — | 204 / 232 | 471k / 490k |

## Exploration Web

| Arène | Version | FPS moy | Image moy / p50 / p95 / p99 (ms) | Max établi / pire (ms) | >33 / >50 ms | Scripts (ms) | Physique Jolt (ms) | Rendu CPU / GPU (ms) | Navigateur actif moy / p95 (ms) | Dessins moy / max | Primitives moy / max |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| blocus_2 | initial | 54.4 | 18.37 / 16.70 / 18.60 / 23.50 | 490 / 490 | 6 / 6 | 4.91 | 0.28 | 3.38 / — | 11.3 / 13.8 | 295 / 347 | 636k / 776k |
| voie_lardon | initial | 58.3 | 17.16 / 16.60 / 18.40 / 20.80 | 405 / 405 | 1 / 1 | 5.33 | 0.28 | 1.64 / — | 10.0 / 12.4 | 151 / 167 | 168k / 182k |
| googoo | initial | 60.0 | 16.67 / 16.60 / 17.80 / 19.30 | 25 / 160 | 0 / 0 | 4.84 | 0.29 | 2.32 / — | 10.6 / 13.1 | 401 / 474 | 2091k / 2160k |
| blocus_2 | sans appoint | 54.2 | 18.46 / 16.70 / 18.30 / 22.50 | 494 / 494 | 6 / 6 | 4.91 | 0.29 | 3.29 / — | 11.2 / 12.8 | 296 / 347 | 638k / 772k |
| blocus_2 | auto ×2 après | 55.6 | 17.98 / 16.70 / 19.30 / 32.40 | 472 / 472 | 10 / 7 | 7.14 | 0.51 | 4.74 / — | 14.7 / 18.8 | 279 / 347 | 593k / 777k |
| blocus_2 | auto ×4 après | 14.6 | 68.44 / 48.30 / 105.90 / 892.90 | 1336 / 1336 | 256 / 124 | 41.93 | 3.15 | 19.67 / — | 67.4 / 115.4 | 235 / 344 | 364k / 769k |
