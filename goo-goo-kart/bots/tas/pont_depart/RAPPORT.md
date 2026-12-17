# Pont GooGoo et départs Or, Argent, Bronze

Référence locale : **842b67d**, Godot **4.7.2.stable.official.ed1daf0bf**, Jolt,
60 pas physiques/s. Le Pi 19e549f n'a pas été modifié ni sollicité pour ces mesures.

## Correction

La grille du sanctuaire ferme la route principale aux phases 1 et 2 : le
passage légal emprunte alors le pont. Les anciennes traces Or choisissaient
la route principale avec `reglage.w > 1` et franchissaient **deux fois la grille
fermée en l'air**. Vérifier seulement les portes et les replacements ne détectait
pas cette faute. En phase 3, la route principale ouvre et l'accès au pont ferme.

`or.gd` impose désormais le choix légal de la variante indépendamment du réglage
de rampe, refuse l'accès fermé même si la projection du kart ressemble à une
entrée sur le pont, et termine les dérives avant la fourche. Les quatre traces
GooGoo ont été réenregistrées avec les vraies commandes et la physique normale :
deux cases, départ froid et départ posé. La première case dispose maintenant
aussi de sa trace posée, sélectionnée au replacement selon le contact réel.

Une phase 2 anticipée conserve le même passage que la phase 1 ; elle ne doit pas
à elle seule invalider le rejeu. Si une phase impose l'autre passage, Or conserve
ses réglages par secteur en conduite autonome, avec la cible légale du pont.
Le profil de secours constant précédent perdait inutilement beaucoup de temps.

Les relances en mouvement ont aussi révélé un défaut ancien sur Blocus 2 : un
écart vertical au premier saut fait perdre le rejeu, puis le pilote de secours
coupe trop une courbe et chute. Après perte du rejeu sur ce circuit, Or reprend
une ligne centrale avec dosage des gaz et freinage selon la courbure. Il réalise
les figures des tremplins et évite les sauts répétés sur le plat. Cette conduite
est partagée avec `medaille.gd` ; les réglages Argent/Bronze et Or 300/500 sont
conservés. Le premier départ Or continue de rejouer sa trace initiale.

Seuls les inputs sont écrits : direction, gaz, frein, dérive et appui.
Aucune écriture de position, vitesse, statistiques, aura, état du pont ou temps
de course n'est ajoutée au pilote. Aucune intervention sur les humains.
`trace.gd` et les ressources Or hors GooGoo sont identiques à HEAD.

## Mesures avant/après

Premier départ, case 1, 1000 cc, trois tours sauf Alpinus ; secondes simulées
(`pas / 60`). Les chronos du serveur en exécution accélérée ne sont pas utilisés
comme temps de course.

| Circuit | Or avant | Or après | Écart |
|---|---:|---:|---:|
| GooGoo | 20,917 avec deux franchissements interdits | 23,583, passage légal | +2,667 |
| Hmigo | 39,333 | 39,333 | 0 |
| Blocus 2 | 38,350 | 38,350 | 0 |
| Alpinus | 41,417 | 41,417 | 0 |
| Voie Lardon | 32,950 | 32,950 | 0 |

GooGoo posé case 1 : **23,717 s** ; case 2 : **22,783 s froid / 22,733 s posé**.
Argent prend environ 300 ms supplémentaires parce que le rythme légal d'Or
change l'instant du dernier changement de passage ; Bronze reste à 32,850 s
au premier départ. Aucun temps n'est consulté pour piloter.

Avec un pont fermé dès le début, case 1, Or termine en **23,917 s froid /
24,417 s posé**, devant Argent à 25,450 / 25,400 s. Les trois pilotes contournent
l'accès fermé. Les tests de cibles couvrent aussi le cas où le tablier est encore
intact, avant sa fonte.

Sur la relance accélérée Blocus à 120 pas : avant, **2 623 pas et un replacement** ;
après, **2 615 pas, zéro replacement**, devant Argent à 2 668 pas. Parmi les huit
coupures testées, le cas Or le plus lent est **44,917 s**, devant Argent à
45,917 s. Les départs ordinaires restent à 38,350 s.

Chronométrage réel avec quatre fantômes natifs et un humain immobile,
Speedrun 1000 cc :

| Circuit | Or initial réel (ms) | Or relancé après 30 pas (ms) |
|---|---:|---:|
| GooGoo | 23 579 | 23 716 |
| Hmigo | 39 326 | 39 336 |
| Blocus 2 | 38 340 | 38 345 |
| Alpinus | 41 413 | 44 935 |
| Voie Lardon | 32 940 | 36 040 |

GooGoo Speedrun initial réel complet : **Or 23 579, Argent 25 982,
Bronze 32 847 ms**. Ces nouvelles valeurs rendent les anciennes références
GooGoo obsolètes. La table de classement n'a pas été modifiée dans ce lot ;
son propriétaire doit répercuter les mesures retenues.

## Vérifications

Les résultats compacts et les empreintes des ressources sont conservés dans
[`mesures.json`](mesures.json). Les répertoires des journaux bruts figurent
dans son champ `sources` ; ils sont sous `/tmp/ggk-pilotage-*`.

- **120 scénarios / 360 courses mesurées** : cinq circuits, 300/500/1000 cc,
  Course et Speedrun, départ initial puis trois relances humaines après
  1, 30 et 120 pas de conduite. Quatre bots natifs et un humain immobile.
- **48 scénarios / 144 courses** : GooGoo, les trois cylindrées et les deux
  modes, quatre départs avec phase 2 anticipée ou pont fermé dès le début.
- **36 scénarios / 108 courses** : GooGoo et Blocus 1000 cc, les deux modes,
  huit relances après 1/5/30/60/90/120/240/600 pas.
- **8 scénarios / 24 courses** : GooGoo 1000 cc, case 2, les deux modes et
  trois relances. Ce banc spécifique a trois fantômes et un humain.
- **24 scénarios réels / 72 courses** : les cinq circuits dans les deux modes,
  initial puis relance à 30 pas, et contrôle supplémentaire Blocus à 120 pas.
- **30 cas de cibles** : trois pilotes, réglages de rampes 0/1/2, phases 1/2/3,
  barrage fermé avec tablier intact et évacuation légitime d'un kart engagé.
  Le même test échoue sur 842b67d.

Les scénarios finaux terminent avec toutes les portes dans l'ordre, les
commandes bornées, aucun abandon, aucun replacement, aucun franchissement
des trois barrières fermées et **Or < Argent < Bronze à l'arrivée**. Le contrôle
des barrières balaie le segment parcouru dans leur plan, avec la largeur du
kart et sans limite de hauteur : sauter au-dessus ne passe pas le test.
Les chronos réels sont comparés aux pas physiques à 100 ms près.

## Limites et périmètre

L'ordre vérifié est celui de l'arrivée. Une avance transitoire d'Argent reste
possible pendant une trajectoire différente : à deux secondes sur Hmigo, par
exemple, Or est à environ 67,42 m et Argent à 78,44 m après relance. Ce lot
ne promet pas Or devant Argent à chaque pas et ne force aucun départage de
classement. Hors GooGoo, les traces historiques peuvent garder trois pas sans
gaz sur un départ posé pour préserver leur suivi ; les supprimer dégrade Or.

Les marges après perturbation peuvent être faibles et ne sont pas garanties
à 8 %. Les huit coupures testées ne couvrent pas tous les états possibles d'un
salon réseau. Le trio ancien exige encore exactement trois fantômes ; il n'a
pas été modifié. La vérification à quatre bots utilise le nouveau banc.

Imports et profils proviennent de copies temporaires, `XDG_DATA_HOME` isolé,
annuaire limité à `127.0.0.1:9`, sauvegardes désactivées et humain sans commandes.
Tous les essais de conduite et sous-processus sont lancés avec
`--audio-driver Dummy` avant `--`. Aucun volume système ni préférence du joueur
n'a été changé. Aucun commit, push, déploiement ou envoi de score en production.
Les cinq `.import` locaux et les modifications des autres intervenants sont
préservés.

## Rejouer un contrôle

Dans une copie temporaire du projet avec ses imports, créer un profil isolé :

```sh
profil_pont=$(mktemp -d /tmp/ggk-profil-pont.XXXXXX)
env XDG_DATA_HOME="$profil_pont" GOOGOO_PORT_ANNUAIRE=9 godot \
  --headless --audio-driver Dummy --fixed-fps 10 \
  --path /tmp/ggk-pilotage-integration/goo-goo-kart \
  -s tests/essai_pont_depart.gd -- \
  --solo --mode course --piste res://modes/course/googoo/googoo.tscn \
  --cylindree 1000 --fantomes --speedrun --bots 0 --balade 0 --joueurs-min 1 \
  --essai-relances 3 --essai-coupures 1,30,120
```

Retirer `--speedrun` pour Course ; ajouter `--pont-phase2`, `--pont-ferme`
ou `--essai-case2` pour les variantes. Pour le chrono réel, remplacer
`--fixed-fps 10` par `--max-fps 120` et ajouter `--essai-reel` après `--`.
Le script `tests/essai_cibles_pont.gd` vérifie séparément les cibles.
