# Lot historique hybride final — 17 décembre 2026

**48 trajectoires physiques homologuées et vingt temps réels installés.**
Quatre circuits fixes, 300/500/1000 cc, Diamant/Or/Argent/Bronze ; GooGoo conserve
ses pilotes physiques. Aucun temps ni trajectoire Aléatoire n'a été inventé.

## Lot 1 — lecteur et ressources

`bots/trajectoire.gd` fournit `charger(circuit,cc,medaille)`, `compatible(piste,tours)`,
`nombre_pas()` et `appliquer(kart,pas)` borné au dernier état. Resource v1 compressée,
**144 octets par pas de 1/60 s** : pose, vitesse, commandes, dérive, figures, aura,
messages et événements saut/atterrissage ; passages et provenance embarqués.
Pas 0 : feu vert avant mouvement ; pas 1 : après le premier mouvement.
Le lecteur n'attribue aucun temps à la course : le serveur mesure les portes.

Capture native sur copies isolées, humain immobile et quatre pilotes physiques,
case commune 0, `--fantomes-physiques`. Toutes les portes successives, aucune remise,
ordre strict. **188 638 états**, **27 163 872 octets bruts / 14 299 400 compressés**.
Restitution vérifiée à chaque pas : **0 d'écart de pose et de vecteur natif**,
écart scalaire maximal **0,0000038146973** (float32), mêmes commandes booléennes.
Les captures acceptées ne comportent aucune erreur ou alerte moteur.

Les quatre candidats Diamant 1000 approuvés ont été appliqués après contrôle des
hashes avant/après sur copie, puis les 48 références régénérées en sortie neuve,
sans `--reprendre`. Le dernier correctif Alpinus a ensuite été vérifié et recapturé
sur une nouvelle sortie : les quatre ressources Alpinus 1000 sont actualisées,
les **44 autres fichiers binaires préservés**. Seuls le pilote Diamant et les quatre
ressources physiques explicitement autorisées ont été intégrés.
Pilote final SHA256 : `8ca8c0023073e43eee5f14b80f319dad10a12a8fa659ffc2fc9e780baed81fb1`.

Arrivées en **indices de pas physiques**, sans les confondre avec des temps réels :

| Circuit | cc | Diamant | Or | Argent | Bronze |
|---|---:|---:|---:|---:|---:|
| hmigo | 300 | 3761 | 4305 | 4853 | 6496 |
| hmigo | 500 | 3411 | 3525 | 3906 | 5185 |
| hmigo | 1000 | 2135 | 2360 | 2810 | 3693 |
| blocus_2 | 300 | 3793 | 4256 | 4715 | 6499 |
| blocus_2 | 500 | 3175 | 3479 | 3785 | 5214 |
| blocus_2 | 1000 | 2279 | 2301 | 2672 | 3743 |
| alpinus | 300 | 4394 | 5242 | 5879 | 6709 |
| alpinus | 500 | 3339 | 4237 | 4771 | 5386 |
| alpinus | 1000 | 2138 | 2485 | 3342 | 3915 |
| voie_lardon | 300 | 3471 | 4343 | 4963 | 6330 |
| voie_lardon | 500 | 2751 | 3463 | 3950 | 5067 |
| voie_lardon | 1000 | 1950 | 1977 | 2521 | 3616 |

Preuves : `bots/trajectoires/provenance.json`, provenance embarquée par ressource,
[catalogue final](trajectoires-hybrides/catalogue-48-final.json),
[captures du lot amélioré](trajectoires-hybrides/captures.json),
[recapture Alpinus finale](trajectoires-hybrides/alpinus-final-capture.json),
[manifeste](trajectoires-hybrides/manifeste-captures.json).
Patches reproductibles : [quatre candidats](trajectoires-hybrides/candidats-diamant-1000/RAPPORT.md),
[Alpinus final](trajectoires-hybrides/candidats-alpinus-final/RAPPORT.md).
Copies conservées sous `/tmp/ggk-trajectoires-lot2/` et `/tmp/ggk-trajectoires-alpinus-final/`.

## Lot 2 — contrôles physiques et hybrides

**112 contrôles passent sur les 48 fichiers finaux** : identité, fréquence et revue
accélérée, SHA, données tronquées, NaN, repère cisaillé, durée/passages, provenance,
bornes et absence de répétition des appuis. Les neuf tests Python passent aussi.
La charge de dérive est bien traitée comme un temps cumulé, pouvant dépasser 1.

Matrice améliorée **30/30**, cinq circuits × trois cylindrées × initial/relance :
**120 arrivées, aucune remise, portes complètes et ordre strict**. Les 96 arrivées
hybrides des circuits fixes retrouvent exactement leurs captures. Après le dernier
correctif, les deux quatuors Alpinus 1000 retrouvent tous deux **2138 pas / 116 portes**.
Les six contrôles physiques Alpinus 300/500/1000 passent également ; son repli
physique 1000 au sol conserve **2339 pas**, distinct du rejeu hybride comme prévu.
Lecture effective contrôlée à chaque pas hors GooGoo, aucune lecture sur GooGoo.
Or/Argent/Bronze ne traversent aucune barrière fermée ; le saut physique Diamant
GooGoo 1000 est consigné séparément selon l'exception autorisée.

Preuves : [matrice](trajectoires-hybrides/matrice-acceleree.json),
[contrôles physiques finaux](trajectoires-hybrides/alpinus-final-physique.json),
[rejeu Alpinus final](trajectoires-hybrides/alpinus-final-hybride.json),
[postflight](trajectoires-hybrides/preflight.log).

## Lot 3 — vingt chronos réels 1000 cc

Cinq premiers départs sur le moteur final, mode hybride normal, sans `--fixed-fps`,
60 Hz/échelle 1, humain immobile, vrai menu solo et décompte complet. Les travaux
lourds ont laissé le créneau libre. Toutes les mesures sont valides : quatre arrivées,
ordre strict, portes, aucune remise et cadence contrôlée à chaque pas et à l'arrivée.
**Maximum de dérive 36 ms**, sous le seuil 100 ms. Les hashes des ressources et scripts
pertinents restent identiques après les mesures. Aucun score n'a été envoyé.

Ces vingt valeurs **mesurées à l'horloge monotone serveur** sont inscrites dans
`bots/temps_medailles.gd`, sans conversion depuis les pas simulés :

| Circuit | Diamant ms | Or ms | Argent ms | Bronze ms | Dérive max ms |
|---|---:|---:|---:|---:|---:|
| googoo | 20349 | 23582 | 25982 | 32857 | 24.00 |
| hmigo | 35582 | 39332 | 46835 | 61546 | 27.00 |
| blocus_2 | 37982 | 38348 | 44532 | 62389 | 23.33 |
| alpinus | 35632 | 41414 | 55698 | 65246 | 36.00 |
| voie_lardon | 32504 | 32954 | 42020 | 60269 | 30.33 |

Preuves : [mesures réelles](trajectoires-hybrides/chronos-reels.json),
[manifeste](trajectoires-hybrides/manifeste-chronos-reels.json),
[provenance du catalogue](trajectoires-hybrides/temps-1000cc-provenance.json).
Copie et journaux : `/tmp/ggk-hybride-historique-final-reel/`.
Seuls les premiers départs réels entrent dans la table ; les relances accélérées
et les mesures partielles abandonnées des lots antérieurs n'y entrent pas.

## Reproduction et limites

```sh
python3 outils/generer_trajectoires.py --sortie /tmp/ggk-regeneration --installer
python3 outils/essai_quatuor_medailles.py --sortie /tmp/ggk-hybride --conserver-copie
python3 outils/essai_quatuor_medailles.py --sortie /tmp/ggk-reel \
  --reel --cc 1000 --departs initial --conserver-copie
```

Godot **4.7.2.stable.official.ed1daf0bf**, Jolt, copies et profils XDG isolés,
annuaire loopback et secrets désactivés, un seul Godot de mesure à la fois.
Toutes les commandes natives portent `--audio-driver Dummy` avant `--`.
Aucun import partagé, Pi, compte joueur, commit, push ou déploiement.
Aucun navigateur utilisé dans ce lot ; les bancs Web doivent muter le navigateur
et ne pas transmettre Dummy comme argument WebAssembly.

Signature géométrique en mémoire compatible PCK/Web : courbe, grille, portes,
collisions statiques et zones. Les repères calculés des pistes à gravité sont
normalisés au millième pour les différences Web/natif de quelques micromètres.
Poses instantanées des tabliers mobiles et rampes procédurales asynchrones exclues
de la signature stricte, sources conservées en provenance. Après modification de
leur logique, de la physique ou des statistiques, régénérer et revalider.
Aucun optimum mathématique de pilotage ni gain de charge Pi n'est revendiqué.
La recette indépendante réseau/Web/revue est reprise par le testeur `ctx_ccd3844d32dd`.

## Suite séparée — Grand Tirage

L'extension est désormais livrée : douze trajectoires supplémentaires, validation
hybride/physique et quatre premiers temps réels, sans modifier les 48 ressources
ou les vingt valeurs historiques. Voir le [rapport Grand Tirage](rapport-grand-tirage-trajectoires.md).
