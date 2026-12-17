# Grand Tirage — douze trajectoires et quatre chronos réels

**Le catalogue actif compte 60 trajectoires.** Les douze du Grand Tirage sont
installées en complément des 48 historiques, conservées au SHA-256. Les quatre
temps réels 1000 cc sont ajoutés sans modifier les vingt valeurs précédentes.
GooGoo reste toujours en pilotage physique.

## Capture physique et activation

Extension séparée activée dans `bots/trajectoire.gd` et le banc : identité
`aleatoire`, scène fixe `res://modes/course/aleatoire/aleatoire.tscn`.
Le générateur accepte `--pistes aleatoire` et conserve les autres ressources lors
de l'installation ciblée. Le format 60 Hz reste inchangé.

Trois courses natives avec humain immobile et quatre fantômes, grille commune 0,
`--fantomes-physiques`, sans lecture de poses. Toutes les valeurs attendues sont
reproduites ; **135 portes, aucune remise, ordre strict** pour chaque fantôme.

| cc | Diamant, pas | Or, pas | Argent, pas | Bronze, pas |
|---|---:|---:|---:|---:|
| 300 | 4036 | 4589 | 5189 | 7272 |
| 500 | 3242 | 3693 | 4142 | 5813 |
| 1000 | 2328 | 2557 | 2742 | 4147 |

**49 762 états**, 7 165 728 octets bruts, **3 520 257 octets compressés** nouveaux.
Poids total des 60 ressources : **17 819 657 octets**. Fidélité de capture : pose
exacte, écart scalaire maximal 0,0000038146973 dû aux float32.
Guides, pilotes et scène vérifiés contre
`design/aleatoire-pilotage/manifeste-final.json`, scène SHA256
`e94120d2c1e6c95b9af3df05149dd8fc212f9cd4147571fb963110a184bfe304`.

Preuves : [captures](grand-tirage-trajectoires/captures.json),
[manifeste](grand-tirage-trajectoires/manifeste-captures.json),
[catalogue complet](grand-tirage-trajectoires/catalogue-60.json).
Copie et journaux : `/tmp/ggk-grand-tirage-captures/`.

## Rejeu, relances et non-régressions

- **36/36 configurations**, six pistes × trois cylindrées × initial/relance :
  144 arrivées, portes complètes, aucun replacement, ordre strict. Les 30 scénarios
  des cinq pistes historiques passent ; leurs 48 fichiers restent identiques.
- Grand Tirage hybride : les 24 arrivées retrouvent exactement les pas de capture,
  au départ comme après la relance native.
- Contrôle par lecteurs témoins à chaque pas : **100 608 observations**, écart
  positionnel nul et aucun état différent. Les 135 portes et les passages de tours
  suivent les mêmes pas ; relance après décollage également contrôlée.
- **Six courses physiques** 300/500/1000 initial/relance passent. Le repli Or 1000
  relancé est naturellement plus lent (2633 pas contre 2557 au premier départ),
  mais reste propre et devant Argent ; le rejeu hybride répète 2557 dans les deux cas.
- Cinq replis sur copie : catalogue absent, ressource Or absente, mauvaise identité,
  tours incompatibles, `--fantomes-physiques` explicite. Tous passent, avec physique
  du joueur conservée. Le Grand Tirage n'élargit pas le défi Or des cinq historiques.
- **136 contrôles** du lecteur sur les 60 ressources et **10 tests Python** passent,
  dont l'extraction ciblée des quatre valeurs tout en conservant le défaut historique.

Preuves : [matrice](grand-tirage-trajectoires/matrice.json),
[lecteurs témoins](grand-tirage-trajectoires/miroirs.json),
[physique](grand-tirage-trajectoires/repli-physique.json),
[replis](grand-tirage-trajectoires/replis.json),
[prévalidation](grand-tirage-trajectoires/preflight.log).

## Premier départ réel 1000 cc

Vrai chemin solo par le menu, humain immobile et quatre fantômes en lecture
hybride effective, décompte complet, 60 Hz et vitesse moteur 1, aucun `--fixed-fps`.
Aucun compte ni envoi de score. Horloge monotone du serveur, sans conversion des
pas simulés. Les quatre arrivées ont toutes leurs portes, sans replacement.
Dérive maximale par rapport aux pas physiques : **16,667 ms**, sous le seuil 100 ms.

| Diamant | Or | Argent | Bronze |
|---:|---:|---:|---:|
| **38 798 ms** | **42 615 ms** | **45 698 ms** | **69 114 ms** |

Ces quatre valeurs figurent dans `bots/temps_medailles.gd` ; les vingt autres
valeurs sont inchangées. Provenance distincte dans
`bots/trajectoires/temps_aleatoire_1000cc.json` et intégration au relevé cumulatif
`temps_1000cc.json`, qui contient désormais 24 références.

Preuves : [mesure réelle](grand-tirage-trajectoires/chrono-reel.json),
[manifeste](grand-tirage-trajectoires/manifeste-chrono.json),
[provenance des temps](grand-tirage-trajectoires/temps-provenance.json).
Copie et journal : `/tmp/ggk-grand-tirage-reel/`.

## Reproduire et limites

```sh
python3 outils/generer_trajectoires.py --pistes aleatoire \
  --sortie /tmp/ggk-capture-grand-tirage --installer
python3 outils/essai_quatuor_medailles.py --pistes aleatoire \
  --sortie /tmp/ggk-controle-grand-tirage --conserver-copie
python3 outils/essai_quatuor_medailles.py --pistes aleatoire --cc 1000 \
  --departs initial --reel --sortie /tmp/ggk-chrono-grand-tirage --conserver-copie
```

Godot 4.7.2, copies et profils XDG isolés, secret de sauvegarde désactivé,
annuaire loopback, verrou partagé pour un seul Godot de mesure. Chaque commande
native porte `--audio-driver Dummy` avant `--`. Aucun navigateur lancé dans ce lot ;
les tests Web indépendants doivent utiliser un navigateur muet sans Dummy WebAssembly.
Aucun import partagé, Pi, commit, push ni déploiement.

Les limites du format et de la signature géométrique sont celles du lecteur
historique : il faut régénérer après modification de la physique, des statistiques
ou de la logique du décor. Aucun gain de charge Pi n'a été mesuré. Les testeurs
indépendants `ctx_059797c0e3c9` et `ctx_c2bb702b1517` ont été prévenus de la disponibilité
et de la libération du créneau CPU/GPU pour leurs contrôles supplémentaires.
