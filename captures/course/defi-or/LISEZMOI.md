# Défi du Bot or à 1000cc

Les captures proviennent de quatre victoires simulées avec l’annuaire HTTP local et une base SQLite jetable. Les chronos de la capture de classement illustrent l’affichage avec une horloge de test.

- [Classement du salon avec trois arrivées et un non-classé](classement.png)
- [Deux circuits validés](progression.png)
- [Sélection du kart or après quatre victoires](choix.png)
- [Kart or du joueur](kart-or.png)

## Mesures des trois tours

| Circuit | Ancien Bot or ≈ | TAS | Gain ≈ | Meilleur Speedrun du Pi | Portes |
| --- | ---: | ---: | ---: | ---: | ---: |
| La Voie Lardon | 49,41 s | 43,000 s | 13 % | 52,827 s | 78 |
| Le Blocus 2 | 51,90 s | 47,183 s | 9 % | 56,214 s | 135 |
| Circuit GooGoo | 29,28 s | 27,767 s | 5 % | Aucun | 27 |
| Maison de Hmigo | 50,76 s | 44,500 s | 12 % | 47,679 s | 117 |

Godot 4.7.2, kart seul en première case. Les anciens totaux sont estimés à partir des moyennes au tour arrondies au centième par `tests/essai_cylindrees.gd -- --comparatif` sur f0868a5. Le nouveau temps est le nombre de pas physiques à 60 Hz du départ jusqu’à l’arrivée. Les traces de GooGoo et de Hmigo ont été recalculées après renforcement des collisions. Le Blocus 2 inclut le correctif 0d5db50. Les deux versions y roulent donc sur des révisions différentes de la chaussée. Les références du Pi sont les minima des records Speedrun 1000cc consultés en lecture seule le 14 décembre 2026. L’identité des pilotes est déclarative et la mesure en ligne utilise l’horloge du serveur.

Pour reproduire les essais, voir [le guide Course](../../../goo-goo-kart/modes/course/LISEZMOI.md) et [le guide Speedrun](../../../salons/SPEEDRUN.md). Depuis la racine du dépôt, régénérer les quatre images avec la commande suivante.

```sh
TMPDIR=/var/tmp GGK_CAPTURES="$PWD/captures/course/defi-or" nice -n 10 xvfb-run -a python3 outils/essai_speedrun.py --or
```
