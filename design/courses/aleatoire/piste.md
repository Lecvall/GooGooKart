# Le Grand Tirage · piste

[Ouvrir la scène](../../../goo-goo-kart/modes/course/aleatoire/aleatoire.tscn) dans Godot 4.7.2. Le premier point de `Piste` marque le damier, vers −Z. Modifier les 14 points et les poignées de sa `Curve3D` fermée. Conserver les tangentes du départ alignées et le replat de grille. Le bouton **Régénérer les repères** reconstruit aussi le viaduc. Les traits de contrôle s’affichent dans l’éditeur.

| Portion du tour | Repères de conduite |
| --- | --- |
| 0 à 0,32 | Le portique cadre le premier saut. Le grand virage à droite monte jusqu’au mur nord puis débouche sur la ligne de crête. |
| 0,32 à 0,65 | La déviation descend de 10 m vers la lagune. À la sortie, le gauche en montée prépare le changement d’appui du S. |
| 0,65 à 1 | Les coulisses encadrent la dernière rampe. Un virage à droite resserré ramène à la grille et au turbo final. |

La racine porte la largeur de 14 m, les 45 portes par tour et les cinq rangées de trois cubes. Sur `Viaduc`, **Ilots** donne la fraction de tour signée, négative à gauche. **Plaques** donne la fraction puis le décalage latéral en mètres. Les deux premières plaques offrent une alternative aux sauts. Garder au moins 40 m dégagés après chaque lèvre. Les rampes sont choisies par le jeu, actuellement à 36, 244, 484 et 836 m. Après une retouche, vérifier les réceptions avec le test ci-dessous.

Le [viaduc](../../../goo-goo-kart/modes/course/aleatoire/viaduc.gd) et sa collision statique sont construits une fois au chargement. Deux maillages regroupent 884 triangles de chaussée et 14 740 triangles de bordures, piles, îlots, grille et panneaux. La forme Jolt de couche 1 compte 4 484 triangles. Les ombres des karts proches utilisent un seul MultiMesh. Les faisceaux de scène sont peints sur le bitume. Si la régie quitte le lobe sud, ajuster la transition du ciel (`ouverture` sur le matériau de `Cyclorama`, coordonnée Z de la caméra). Le décor reste indépendant sur `Piste/Decor`.

## Contrôles de conduite

Sur une copie isolée importée, Godot 4.7.2, physique à 60 Hz. Le test appuie sur les actions du joueur et laisse le bot ordinaire piloter. Chaque concurrent a validé 135 passages en trois tours sans replacement. Les durées ci-dessous correspondent aux pas simulés d’une exécution. Les objets et le temps réel peuvent faire varier les résultats.

| Cylindrée | Joueur | Bot | Sauts joueur / bot | Pointe joueur |
| --- | ---: | ---: | ---: | ---: |
| 300 cc | 77,65 s | 102,83 s | 12 / 12 | 56,99 m/s |
| 500 cc | 62,65 s | 80,92 s | 11 / 12 | 72,15 m/s |
| 1 000 cc | 46,50 s | 58,02 s | 10 / 11 | 102,66 m/s |

- Boucle de 1 058,35 m, inclinaison maximale mesurée de 6,5°, rayon minimal estimé de 26,1 m sur 4 m. Sur 3 177 rayons aux décalages 0 et ±4,5 m, écart vertical maximal de 1,6 cm.
- Aux trois cylindrées, test de la capsule contre les quatre îlots, des trois plaques, de la relance puis d’une chute provoquée au-delà du rail. Retour à la deuxième porte, perte de 10 points et passage de la troisième porte.
- 105 vérifications réussies sur les quatre rampes, dont les réceptions à pleine aura avec turbo. À 1 000 cc, essais complémentaires seul et avec sept bots. Les huit karts ont terminé.

[Départ](../../../captures/aleatoire-piste/0000.jpg) · [Mur nord](../../../captures/aleatoire-piste/0164.jpg) · [Déviation](../../../captures/aleatoire-piste/0442.jpg) · [Figure sur la lagune](../../../captures/aleatoire-piste/0496.jpg) · [Régie](../../../captures/aleatoire-piste/0821.jpg)

Ces captures proviennent de la caméra du kart à 1 000 cc en OpenGL Compatibility avec llvmpipe, en 1 152 × 648. Le rendu est intermittent pendant la prise de vues. Le chrono du HUD avance en temps réel pendant la simulation accélérée. Pour la fluidité PC et Web, voir le [banc d’intégration](integration.md).

## Reproduire

Depuis la racine du dépôt, ces commandes créent une copie et des profils temporaires. Pour les captures, reprendre le dernier essai avec un affichage, remplacer `--headless` par `--resolution 1152x648` et passer `--bots 0 --photos "$temp/photos"` à la place de `--bots 1`.

```sh
temp=$(mktemp -d)
export XDG_DATA_HOME="$temp/data" XDG_CONFIG_HOME="$temp/config" XDG_CACHE_HOME="$temp/cache"
rsync -a --exclude=.godot goo-goo-kart/ "$temp/jeu/"
godot --audio-driver Dummy --headless --path "$temp/jeu" --import
godot --audio-driver Dummy --headless --path "$temp/jeu" --fixed-fps 60 \
  -s res://tests/essai_rampes_aleatoire.gd
for cc in 300 500 1000
do
  godot --audio-driver Dummy --headless --path "$temp/jeu" --fixed-fps 60 \
    -s res://tests/essai_piste_aleatoire.gd -- --solo --mode course \
    --piste res://modes/course/aleatoire/aleatoire.tscn --balade 0 --cylindree "$cc" --bots 1
done
```
