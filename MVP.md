# GooGooKart : brainstorm et plan du MVP

> Jeu de kart **fun et sans prise de tête**, façon Mario Kart / Smash Karts, en multijoueur.
> Idées en vrac, mises à jour en direct : [Google Doc Googookart](https://docs.google.com/document/d/1HLVwniGmks8oDDMsDRjBuhEIkE0q7mNb9auIW3Kf_9Y/edit?usp=sharing)

Dernière mise à jour : 2026-12-10

---

## 1. Décisions prises

| Sujet | Décision |
|---|---|
| Moteur | Godot 4.7, GDScript, physique Jolt, rendu GL Compatibility (comme `gougoukart-tmp`) |
| Premier mode | **Battle** façon Smash Karts : arène, cubes bonus aléatoires, armes |
| Réseau | **Serveur dédié** qu'une seule machine fait tourner, transport **WebSocket** |
| Hébergement | En local sur PC ou sur le Raspberry Pi 5 (8 Go) |
| Plateformes | PC et navigateur via WebSocket |
| Joueurs | **8 max** par partie, en réseau local et sur Internet |
| Écran partagé | Non |
| Bots | Non pour l'instant |
| Victoire | Partie **chronométrée** : celui qui a **le plus d'éliminations** gagne |
| Santé | Les karts ont des **PV** ; les explosions peuvent tuer d'un coup selon la distance au centre |
| Visuels | **Pas de modèle 3D** pour l'instant : formes simples (boîtes, cylindres) |
| Contrôles | **Clavier + manette** dès le MVP |
| Philosophie | MVP **le plus simple possible**, quitte à couper des armes et des fonctionnalités |

---

## 2. Pourquoi un serveur dédié en WebSocket

- **Un navigateur ne peut pas héberger** une partie, seulement en rejoindre une. Avec une version
  web prévue, il faut donc un hôte hors navigateur : un serveur dédié.
- **WebSocket fonctionne sur PC et dans le navigateur.** ENet (UDP) est plus rapide mais pas
  disponible sur le web ; WebRTC (vrai P2P) demande quand même un serveur de mise en relation.
- **Une page en https ne peut parler qu'à un serveur sécurisé (`wss://`).** Pour la version web,
  le serveur devra avoir un nom de domaine et un certificat (VPS + Caddy en proxy, par exemple).
  Pas nécessaire pour le MVP sur PC (`ws://` direct).
- **Jouer sur Internet avant d'avoir un VPS** : ouvrir le port sur la box de l'hôte, ou passer par
  **Tailscale** / ZeroTier (faux réseau local, rien à configurer sur la box).

### Le multijoueur de Godot en bref

- **Transport** (`MultiplayerPeer`) : ici `WebSocketMultiplayerPeer`. Le reste du code n'en dépend pas.
- **Pairs** : chaque machine a un identifiant ; le serveur a toujours l'id `1`.
- **Autorité** : chaque nœud a un propriétaire qui décide de son état.
- **RPC** (`@rpc`) : appeler une fonction sur une autre machine.
- **MultiplayerSpawner** : ce que le serveur fait apparaître apparaît chez tout le monde.
- **MultiplayerSynchronizer** : recopie automatiquement des propriétés (position, PV…) vers les autres.

---

## 3. Architecture réseau du MVP

```
             Serveur dédié (PC, VPS ou Pi 5), sans fenêtre
        ┌──────────────────────────────────────────────┐
        │ fait foi pour : PV, dégâts, éliminations,      │
        │ cubes bonus, armes tirées, chrono, scores      │
        └──────────────────────────────────────────────┘
           ▲ position du kart,        │ état de la partie,
           │ « je tire »              ▼ explosions, scores
     Joueur PC        Joueur PC        …  (8 max)
```

- **Un seul projet Godot** : au lancement, il démarre en serveur (argument `--serveur` ou build
  sans fenêtre) ou en client (menu).
- **Chaque joueur pilote son propre kart chez lui** (autorité client sur la position) : aucun
  retard ressenti sur la conduite. La position est envoyée aux autres via un
  `MultiplayerSynchronizer`, avec un lissage (interpolation) chez ceux qui regardent.
- **Le serveur décide de tout le reste** : ramassage des cubes, trajectoire des projectiles,
  explosions, PV, éliminations, réapparitions, chrono et fin de partie. Pas de dispute
  « je l'ai touché ! ».
- Facile à durcir plus tard (serveur qui simule aussi les karts) si la triche devient un sujet.
- **Tester sur un seul PC** : lancer un serveur + 2 clients (Godot sait lancer plusieurs instances
  depuis l'éditeur : *Débogage > Personnaliser les instances*).

---

### Lancer un serveur

Depuis la racine du dépôt, `outils/lancer_local.sh [nombre de clients]` démarre un
serveur et ouvre deux clients par défaut. Fermer les fenêtres ou faire Ctrl+C pour
arrêter le serveur. Depuis un autre PC du réseau, saisir l’adresse IPv4 locale du serveur.

Après l’import Godot, exporter et lancer le pack avec Godot 4.7.2.

```sh
godot --headless --audio-driver Dummy --path goo-goo-kart --import
godot --headless --audio-driver Dummy --path goo-goo-kart --export-pack "Serveur Linux" /tmp/goo.pck
godot --headless --audio-driver Dummy --main-pack /tmp/goo.pck -- --serveur
```

Le Pi héberge le service utilisateur `googookart.service`. Les clients saisissent
`192.168.1.22` sur le LAN du Pi ou `100.99.220.75` via Tailscale. Le port WebSocket est
fixé à 9080. Depuis le dépôt, `outils/deployer_pi.sh` exporte le pack, le transfère
et redémarre le service. Sur ce Pi, les logs du service utilisateur sont dans le journal
système. Les lire avec `journalctl --user-unit=googookart.service`.
### Jouer dans le navigateur

Ouvrir [GooGooKart](https://googookart.davidtom.ovh), choisir **Multijoueur**, saisir son pseudo
puis sélectionner **GooGooKart officiel** et valider avec Entrée ou A. Le clavier et la manette utilisent les commandes du §4.7.
Le [pack PC](https://googookart.davidtom.ovh/GooGooKart-PC.pck) se lance avec
`godot --main-pack GooGooKart-PC.pck` (Godot 4.7.2). **Adresse manuelle…** accepte aussi `wss://googookart.davidtom.ovh/ws`. Le tunnel Cloudflare
transmet cette connexion à nginx sur le Pi, qui relaie les échanges au serveur sur le port 9080.
Le script de déploiement exporte également le client avec les modèles Web Godot 4.7.2.

L’essai `python3 outils/essai_reseau.py --pack /tmp/goo.pck` lance lui-même le serveur
et deux clients headless. Libérer le port 9080 avant de le lancer. Pour tester le service
du Pi avec deux places libres, utiliser `python3 outils/essai_reseau.py --adresse 100.99.220.75`.

---

## 4. Contenu du MVP

### 4.1 Menu
- **Accueil** → **Multijoueur** → liste des serveurs, pseudo mémorisé et adresse manuelle (LAN ou Tailscale).
- **GooGooKart officiel** affiche les places et la phase via [statut.json](https://googookart.davidtom.ovh/statut.json).
- **Créer un serveur** présente les réglages des futurs salons. Le bouton de création est verrouillé.
- Les [captures et essais des menus](captures/menus/LISEZMOI.md) documentent la navigation et la vitrine.
- Pas de salon d'attente : on arrive directement dans l'arène. La partie démarre quand il y a au
  moins 2 joueurs (ou au premier joueur pour les tests), et une nouvelle partie se relance
  automatiquement après l'écran des scores.

### 4.2 Arène
- Un sol plat fermé par des murs, 3 ou 4 obstacles (boîtes), éventuellement une rampe.
- Tout en formes simples, sans décor.
- 8 points de réapparition, 6 points d'apparition de cubes.

### 4.3 Kart
- **Repris de `gougoukart-tmp`** (voir section 5) : conduite arcade, dérapage à paliers, turbo,
  caméra de poursuite, effets.
- Visuel : le **modèle provisoire** en formes simples (`karts/visual/modele_provisoire.gd`),
  avec une couleur par joueur.
- **100 PV**. À 0 : explosion, +1 élimination pour le tireur, réapparition après **3 s** à un
  point libre au hasard, quelques secondes d'invincibilité.
- Pseudo affiché au-dessus du kart.

### 4.4 Cubes bonus
- Apparaissent sur les 6 points fixes ; reviennent **10 s** après avoir été ramassés.
- Donnent un des dix objets du §4.5 avec des poids égaux. **Une seule arme portée à la fois** (on ne ramasse pas si on en a déjà une).

### 4.5 Objets et Googoo time

Le serveur choisit les objets, résout les contacts, applique les dégâts et valide les recharges. Le propriétaire du kart applique les contraintes de conduite qu'il reçoit.

| Objet | Effet en Bataille |
|---|---|
| Knacki froide | Roquette rectiligne, jusqu’à 100 PV au centre de l’explosion, rayon de 6 m |
| Eau gazeuse à prouts | Turbo et nuage vert pendant 2 s, toucher un kart pendant le turbo l'élimine |
| Salve de pop-ups | 25 fenêtres de mèmes par adversaire, réparties sur une grille de 5 × 5. Elles apparaissent en cascade avant de se refermer dans la même salve, qui dure 2,5 s en 1v1 et 1,5 s à huit pilotes. |
| Bouclier | Bulle visible pendant 6 s, consommée au premier coup ou effet hostile |
| Mine glitch | Mine posée derrière soi, visible des adversaires à 8 m, durée de vie de 30 s, impact à 25 PV et pixelisation de 3 s |
| Confiture de fraises | Pot lancé tout droit. « Ramène ta fraise » : un élastique de confiture tire le kart touché jusqu’au lanceur, pendant 2 s au plus, sans dégâts |
| Confiture de pommes | Pot lancé tout droit. Le pilote touché « tombe dans les pommes » : paupières fermées et kart qui file tout droit pendant 5 s, ou jusqu’à 10 appuis sur le saut |
| Crâne FAAAH | Le kart bondit très haut en criant « FAAAAH », un crâne violet au-dessus de la tête. À l’atterrissage, 40 PV et une poussée pour chaque adversaire à moins de 7 m |
| Sauce Lawin | Le pilote crache du feu devant lui pendant 5 s, un petit feu grognon au-dessus du kart. Chaque adversaire dans le jet (8 m, qui s’élargit) perd 8 PV toutes les 0,4 s et prend feu : 5 PV toutes les 0,5 s pendant 3 s, durée relancée à chaque touche |
| Caca boudin | Un mortier sur le kart envoie trois boules de caca dans le ciel. Elles retombent l’une après l’autre à 10, 16 et 22 m devant le lanceur (plus loin s’il roule), une cible au sol marquant chaque point de chute. Chaque boule élimine d’un coup les adversaires à moins de 4 m |

La Knacki, les deux confitures et le Caca boudin partent vers l’arrière si on freine ou recule au moment de les utiliser, comme le projectile de Rémy.

Le Googoo time est prêt dès le début de la manche. La recharge est de 30 s pour chacun des huit pilotes. Le HUD affiche le pouvoir et son délai.

| Pilote | Pouvoir |
|---|---|
| GooGoo | Flaque de 10 s, direction inversée pendant 3 s |
| Aléatoire | Le HUD annonce le pouvoir emprunté avant son activation, puis révèle le tirage suivant |
| Hmigo | Bras de 7 m de chaque côté, extension en 0,5 s et paralysie de 2,5 s |
| Rémy Gerbe-bille | Projectile à tête chercheuse, vers l’arrière au freinage ou en marche arrière. La victime suit un ordre toutes les 1,5 s pendant 6 s |
| Margeniol-Gardenwarfer II | Drone transférable par contact, 12 PV toutes les 2 s pendant 12 s |
| Carbo-man | Ventre-glisse de 4 s, paralysie de 2 s et 35 PV par adversaire touché |
| Vinaigre Balzamik | Quatre sbires rebondissent pendant 6 s et font perdre 15 PV par contact en Bataille ou ralentissent en Course |
| DJ Alpinus | Une onde atteint 14 m en 0,6 s et fait danser pendant 6 s. Le kart touché ne peut pas tirer |

### 4.6 Partie et HUD
- Durée : **3 minutes**.
- HUD : PV, arme portée, chrono, mes éliminations.
- Fil des éliminations (« X a knacké Y ») : bonus si simple.
- Fin : tableau des scores (éliminations, morts), puis nouvelle partie.

### 4.7 Contrôles (clavier + manette)

Repris de `core/commandes.gd` de `gougoukart-tmp` (joueur `p1` uniquement) :

| Action | Clavier | Manette (Xbox) |
|---|---|---|
| Accélérer | Z / ↑ | A ou gâchette droite |
| Freiner / reculer | S / ↓ | B / X ou gâchette gauche |
| Tourner | Q D / ← → | Stick gauche |
| Sauter / déraper | Espace / Maj | RB |
| Googoo time | F | Y |
| Utiliser l'arme | E / Ctrl | LB |
| Se replacer | R | Bas de la croix directionnelle |
| Vue arrière (maintenir) | C | R3 (clic du stick droit) |
| Tableau des scores | Tab | Back / Select |
| Quitter la partie | Échap | Start |
| Menus : parcourir / valider / retour | Flèches / Entrée / Échap | Croix ou stick gauche / A / B |

Les touches sont physiques : ZQSD en AZERTY = WASD en QWERTY.

---

## 5. Ce qu'on reprend de `gougoukart-tmp`

| Fichier(s) | Réutilisation |
|---|---|
| `karts/kart.gd` + `kart_stats.gd` + `stats/*.tres` | Physique de conduite, dérapage, turbo, saut, chocs |
| `karts/kart_camera.gd` | Caméra de poursuite |
| `karts/kart_rig.gd`, `karts/effects/*` | Inclinaisons, roues, étincelles, flammes (côté client) |
| `karts/visual/modele_provisoire.gd` | Visuel en formes simples (pas de vrai modèle 3D) |
| `karts/input/kart_input.gd`, `player_kart_input.gd` | Commandes du joueur |
| `core/commandes.gd` | Création des actions clavier + manette |

Points d'attention pour le réseau :
- Le kart lit ses commandes via un `KartInput` : idéal pour le réseau. Seul le kart local a un
  `PlayerKartInput` ; les karts des autres joueurs n'ont pas de commandes et sont seulement
  positionnés par la synchronisation.
- Les effets écoutent les signaux du kart (`derapage_*`, `turbo_*`, `saut`…) : il faudra
  transmettre l'état utile (dérapage, palier, turbo) pour que les autres voient les étincelles.
- Le bouton « objet » (`objet_appui`) existe déjà dans `KartInput`.
- Pas besoin de l'IA (`ia_kart_input.gd`) ni du plugin Meshy pour le MVP.

---

## 6. Hors MVP (plus tard)

- Autres objets : pain explosif, mitraillette, boulets en cloche, boule de neige qui gèle,
  boules à pics, invincibilité… avec des **raretés** (inspiré de Smash Karts)
- **Persos du Google Doc** et choix du kart, vrais modèles 3D
- Autres modes (« Embrouilles », etc.), plusieurs arènes
- Sons et musique, vibrations de manette
- Reconnexion automatique après une coupure
- Bots

---

## 7. Plan de réalisation proposé

1. ✅ **Base du projet** : copier le système de karts de `gougoukart-tmp`, une arène simple, un kart
   jouable en solo au clavier et à la manette.
2. ✅ **Réseau** : serveur dédié WebSocket, menu Rejoindre, karts des autres joueurs synchronisés.
3. ✅ **Combat** : PV, knacki-roquette avec explosion à dégâts selon la distance, mort et réapparition.
4. ✅ **Cubes bonus** : apparition, ramassage, Knacki froide comme arme portée.
5. ✅ **Partie** : chrono, éliminations, HUD, tableau des scores, relance.
6. ✅ **Serveur sans fenêtre** : export PCK, lancement local et service sur le Pi.
   Essai réseau avec deux clients headless sur le PC et le serveur sur le Pi via Tailscale.
7. ✅ Client navigateur, export Web sans threads et accès sécurisé par le tunnel Cloudflare.
   Création de salons de bataille publics ou protégés, annuaire dynamique et accès manuel.

---

## 8. Questions encore ouvertes

- Réglages à décider en jouant : rayon d'explosion, dégâts, durée de partie, nombre de cubes.
- Nom de domaine pour le futur VPS.


- Équilibrer les poids des objets et la recharge de chaque pouvoir après des parties à plusieurs.
- Pour le futur mode Course, définir le classement utilisé par les pop-ups.

### Salons de bataille sur le Pi

La grille consulte `/api/salons` toutes les cinq secondes. Le lobby Python
(`salons/lobby.py`) supervise l’officiel sur 9080 et un processus Godot
par salon temporaire sur 9101–9116. Le réglage systemd `SALONS_MAX=6`
comprend l’officiel. Le délai de fermeture à vide est fixé à 120 secondes. Les salons temporaires disparaissent au redémarrage du service.
Le créateur choisit de zéro à sept bots et leur niveau (facile, normal ou
difficile). Les bots occupent les places libres et les libèrent à l’arrivée
des humains. Seuls les humains maintiennent le salon ouvert. L’officiel a
zéro bot par défaut, réglable avec `SALONS_BOTS_OFFICIEL`. Le catalogue
d’arènes du pack officiel fournit au lobby les identifiants autorisés.
L’écran « Options de partie » de la création choisit les objets que donnent
les cubes (tous par défaut, au moins un) et l’option « Pilotes uniques »,
désactivée par défaut, qui réserve chaque pilote à un seul joueur. Un bot cède
le sien à l’humain qui le choisit.
L’API accepte `arene` (identifiant), `bots`, `bots_niveau`, `pilotes_uniques`
et `objets` (liste parmi `knacki`, `eau`, `popups`, `bouclier`, `mine`,
`fraises`, `pommes`, `crane`, `lawin`, `caca`, passée au serveur par `--objets`), puis publie le nom de
l’arène, `arene_id`, le nombre de bots demandé, `bots_presents`, `pilotes_pris`
et `objets`.
Déployer depuis une copie propre avec `bash outils/deployer_pi.sh`.

[Consulter les mesures du Pi et les captures de validation](captures/salons/LISEZMOI.md).
