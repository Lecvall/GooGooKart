# Farming d'aura — Course et Speedrun

Livraison dans le dépôt partagé, Godot 4.7.2, 15 décembre 2026. Aucun commit,
push, import global, réglage de cylindrée, menu, son ou mécanisme de relance modifié
par cette tâche. Les modifications parallèles de ces systèmes et des pentes/caméras
ont été conservées.

## Jouer et barème

Prendre la rampe dans le sens du circuit, appuyer sur **Dérapage** au décollage,
traverser l'anneau et retomber sur la chaussée. Commandes par défaut : **Espace**,
**Maj**, **RB** ; le HUD affiche les raccourcis réellement configurés.

- Aura au départ et à chaque nouvelle course : **0/100**.
- Figure réussie et réception : **+20**, plafonné à **100**.
- Sans figure, anneau manqué, choc significatif, chute ou replacement pendant
  le saut : **−15**, plancher **0** ; une seule pénalité par saut.
- Appui accepté **300 ms avant** à **250 ms après** le décollage. Un bouton
  maintenu depuis longtemps ne déclenche pas automatiquement de figure.
- **Vol d'aura** : un adversaire qui te touche (objet, GooGoo Time) te prend
  **10** points, ou ce qu'il te reste, et les gagne exactement. La victime est
  ensuite à l'abri d'un nouveau vol pendant **2 s**. Le décor ne vole rien.
- **Chute** hors du ruban ou dans une zone de chute : **−10**, plancher 0. Une
  chute pendant un saut garde la seule pénalité du saut. Le replacement manuel
  (R / ✚ bas) et l'évacuation du pont de Circuit GooGoo ne coûtent rien.
- **Dérapage max** : relâcher un dérapage au dernier palier (violet), donc
  avec son turbo, rapporte **+3**. Un palier inférieur ou un dérapage annulé
  par un choc ou un ralentissement ne rapporte rien. Les bots ordinaires y ont
  droit, pas les bots de référence or, argent et bronze : leurs temps fixent les
  médailles et le Bot or rejoue une trace enregistrée sans ce bonus.
- **Klaxon** (**T**, **✚ haut**) : **+5** une fois, s'il sonne dans les **2 s**
  qui suivent une figure réussie ou un vol d'aura (à moins de **20 m** de la
  victime pour un vol). Un klaxon par seconde au plus. En Bataille et hors de la
  course en cours, il sonne pour rire, sans aura. Chaque pilote a sa hauteur de
  « pouet » et un « POUET ! » jaune s'affiche au-dessus du kart. Le joueur
  demande, le serveur décide (`partie/klaxon.gd`). Le son est `klaxon` dans
  `outils/generer_bruitages.py`.
- Bonus permanent de vitesse : **+0,5 % par point**, donc +10 % après une
  figure et **+50 % à 100**. Aucune décroissance passive.
- Turbo temporaire à la réception : `1 / sqrt(gravite_chute / 30)` seconde,
  soit environ **0,71 / 0,63 / 0,53 s** en 300 / 500 / 1000 cc avec les réglages
  actuels. Il utilise le turbo existant et se cumule avec le bonus d'aura.

La figure est un tour complet du modèle avec un léger roulis. Le châssis, le cap,
les collisions et la caméra ne tournent pas avec cette animation ; le contrôle
aérien existant reste disponible. La rampe prend 3,6 m de largeur et laisse un
passage de chaque côté. L'anneau est ouvert et ne possède aucune collision invisible.

## Placement vérifié

Les abscisses sont mesurées en mètres le long du tracé depuis l'arrivée.
Le générateur choisit des portions plates presque droites, vérifie le sol et le
plafond sur l'approche et sur 32 m de tangente après la lèvre, puis espace les
rampes d'au moins 100 m. Au maximum quatre tremplins sont ajoutés par circuit.
Les mêmes modules servent en Course et Speedrun.

| Circuit | Rampes | Abscisses |
| --- | ---: | --- |
| Voie Lardon | 2 | 24, 408 |
| Blocus 2 | 4 | 12, 528, 684, 388 |
| Circuit GooGoo | 3 | 472, 100, 244 |
| Maison de Hmigo | 4 | 140, 764, 932, 644 |
| Club Alpinus | 4 | 8, 216, 1092, 1868 |

La petite scène technique `piste_test` n'a pas de portion assez droite ; les cinq
circuits proposés au joueur sont couverts. Les téléportations ne sont pas traitées
comme des franchissements de rampe.

## Intégration et autorité

- `karts/aura_kart.gd` : figure, fenêtre d'appui, anneau, réception, récompense,
  pénalité, multiplicateur et instantané.
- `modes/course/aura/circuits.gd` et `rampe.gd` : placement, collision de rampe,
  détection balayée de la lèvre, couronne solaire à doubles arcs et flammes animées.
- `ui/hud/aura.gd` : barre 0–100, bonus de vitesse et messages de figure/réception.
- `kart.gd` : petits points d'intégration explicites ; aucun changement des
  méthodes de pente ou de caméra par cette tâche. `kart_rig.gd` applique la figure
  uniquement au visuel.
- `course.gd` installe les rampes et réinitialise l'aura au début de la manche.
- `modes/course/synchronisation.gd` ajoute l'état d'aura à l'instantané atomique
  du serveur. `kart_reseau.tscn` couvre aussi les bots et karts sans prédiction.

Le serveur simule la rampe et les commandes ; lui seul attribue les points. Le
joueur prédit l'envol, la figure et le turbo ; les points et le résultat reçus
restent autoritaires. Aucune nouvelle commande RPC permettant de réclamer un gain.
Les autres modes reçoivent toujours un multiplicateur de 1.

Le placement utilise deux pas physiques avant construction, sans coroutine
susceptible de reprendre après destruction d'une Course.

## Tests et commandes

Depuis la racine du dépôt :

```sh
godot --headless --audio-driver Dummy --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_aura.gd
godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_aura_reseau.gd
godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_aura_reset.gd
godot --headless --audio-driver Dummy --path goo-goo-kart -s res://tests/essai_aura_vol.gd
godot --headless --audio-driver Dummy --fixed-fps 60 --path goo-goo-kart -s res://tests/essai_aura_derapage.gd
```

Le test réseau ouvre le port loopback 21984 ; `GOOGOO_PORT` permet de le remplacer.

| Vérification | Résultat |
| --- | --- |
| `essai_aura.gd` | **415 contrôles, zéro erreur** : 134 sauts avec le vrai kart et Jolt sur les 17 rampes, chaque classe 300/500/1000, aura basse et 100 avec turbo actif, succès, absence de drift, appuis avant/après et appui trop tardif, plafond, replacement et remise à zéro |
| `essai_aura_reseau.gd` | **Zéro erreur** : un serveur et deux clients WebSocket indépendants, placement identique, commandes réelles, figure locale/distante, +20 et turbo serveur, klaxon demandé par le client et +5 répliqué, klaxon d'un autre joueur sans effet, correction de points forgés localement, reset répliqué |
| `essai_aura_derapage.gd` | **33 contrôles, zéro erreur** : vrai kart et Jolt sur la piste de test en 300/500/1000 cc, violet relâché +3, orange sans aura, violet annulé par un choc sans aura, plafond 100, bot de référence et hors Course sans aura |
| `essai_aura_vol.gd` | **24 contrôles, zéro erreur** : vol par `Combat.blesser` et par un GooGoo Time de Course, abri de 2 s, vol limité aux points restants, plafond 100, décor sans vol, zone de chute, sortie du ruban, chute pendant un saut, replacement manuel gratuit ; klaxon après vol et après figure, attente d'1 s, une récompense par fenêtre, portée de 20 m, fenêtre répliquée, rien hors course |
| `essai_aura_reset.gd` | Relance par le vrai point d'entrée Speedrun depuis balade, départ, course et scores : zéro d'aura, figure annulée, rampes conservées |
| `essai_positions.gd` | Positions et projectiles : zéro erreur, aucun diagnostic de coroutine |
| `essai_ultis_course.gd` | Course et Bataille : zéro erreur, aucun diagnostic de coroutine |
| `essai_kart.gd` | Avance 18,67 m en deux secondes, contact au sol préservé |
| `essai_gravite_kart.gd` | Boucle verticale, vrille, saut, pilotage, sortie, replacement et caméra : réussi |
| `git diff --check` | Réussi |

Les tests gameplay, réseau, reset et régressions ci-dessus ne produisent ni
`ERROR`, ni `SCRIPT ERROR`, ni `WARNING`. Après redémarrage d'Orca, les trois
tests d'aura ont été réexécutés et leurs journaux sont conservés dans
`aura/gameplay.log`, `aura/reseau.log` et `aura/reset.log`.

Captures :

```sh
godot --audio-driver Dummy --path goo-goo-kart --resolution 1280x720 -s res://tests/capturer_aura.gd -- /tmp/ggk-aura-captures
# Un seul circuit, si souhaité : ajouter par exemple blocus_2 après le dossier.
# Sans écran disponible : préfixer la commande par xvfb-run -a.
```

Quinze images produites, trois par circuit : approche, figure et réception.
Les images de chaque circuit ont été contrôlées visuellement ; la jauge et les
messages correspondent à l'état de jeu. Les captures sont dans [aura/](aura/).
Le dernier lot utilise Xvfb après fermeture de la connexion à l'écran principal.
La capture peut être lancée sous un écran virtuel avec `xvfb-run -a` devant
la commande Godot ; le journal livré est `aura/visuel.log`.
Les flammes sont animées dans le pas physique pour respecter l'interpolation
du MultiMesh. Xvfb peut signaler des avertissements XIM et VSync selon le pilote.
Le rendu OpenGL signale à sa fermeture une fuite de textures de 349 524 octets
par texture ; les assertions de capture et de gameplay passent. Aucun essai
manuel prolongé, export Web ou latence Internet n'a été réalisé.
