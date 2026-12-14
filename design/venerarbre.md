# Vénérarbre

Le Vénérarbre intervient seulement en Bataille. Le serveur choisit un des repères
`emplacements_venerarbre` de l'arène. Un kart vivant à moins de 2,5 m reçoit une
charge distincte de son objet et de son GooGoo Time, s'il n'en possède pas déjà.
Le prochain arbre revient 60 secondes après le ramassage, à un autre repère.
Une colonne lumineuse, une graine en hauteur et une indication de direction et
de distance signalent l'arbre. Les arbres du décor restent en place.

L'activation consomme la charge et gare le kart. Le pilote dispose de 15 secondes
à pied, en vue subjective, puis retrouve son kart à l'endroit où il l'avait
laissé. Mourir termine également la transformation et conserve les règles de
score et de réapparition de la Bataille. Le kart garé conserve son châssis mais
masque son pilote et ne reçoit plus de collisions ni de dégâts. Les armes et
les dangers visent la position du personnage à pied. Une frappe aérienne en
cours empêche l'activation du Vénérarbre, et un piéton ne déclenche pas son
GooGoo Time ni son objet de kart.

## Valeurs

| Paramètre | Avant | Avec le Vénérarbre |
| --- | --- | --- |
| Charge distincte | Absente | 1, non cumulable, conservée jusqu'à utilisation |
| Délai de retour de l'arbre | Absent | 60 s après le ramassage |
| Transformation | Absente | 15 s, sans recharge supplémentaire |
| Marche | Absente | 6 m/s, gravité et collisions serveur |
| Fusil | Absent | 8 dégâts par balle, 10 balles/s, munitions illimitées |
| Portée | Absente | 80 m, arrêt par le décor |
| Dispersion par axe | Absente | ±0,006 radian |
| Compensation de visée | Absente | Historique à 80 ms, recul borné à 2 m |
| Champs de vision | Absents | 75 degrés, 45 en visée |

Les règles des autres armes gardent leurs valeurs existantes.

## Volumes de tir et aide à la visée

Le serveur interpole la position et l’orientation du kart 80 ms avant le tir.
Le déplacement compensé reste limité à 2 m et ne franchit pas un changement
entre kart et piéton. Le premier contact direct avant le décor a priorité.
La boîte orientée du châssis mesure 1,32 × 0,84 × 1,94 m (largeur, hauteur,
longueur), roues et échappements compris. Son centre local est à (0, 0,42, 0,05) m.
Une ou deux boîtes supplémentaires couvrent le torse et la tête assise.
Les volumes suivent la pose du kart, sans les oscillations cosmétiques.

Les huit modèles à pied sont redimensionnés à 1,75 m, avec des largeurs
différentes. Les capsules de tir ont des extrémités aplaties de 11 cm,
centrées à 4 cm et 1,72 m pour couvrir les pieds et le rebond de marche.
Les rayons incluent les membres et accessoires du modèle au repos, hors fusil.

| Pilote | Sommet assis (m) | Rayon à pied (m) |
| --- | ---: | ---: |
| GooGoo | 1,45 | 0,82 |
| Aléatoire | 1,26 | 0,88 |
| Hmigo | 1,55 | 0,82 |
| Rémy | 1,38 | 1,07 |
| Margeniol | 1,36 | 0,80 |
| Vinaigre | 1,30 | 0,91 |
| Carbo-man | 1,29 | 0,65 |
| DJ Alpinus | 1,28 | 0,93 |

« Aide à la visée » est activée par défaut dans les paramètres généraux
de l’accueil et de la pause. La préférence accompagne les commandes du joueur.
Après dispersion, si le tir manque, le serveur accepte la plus petite
correction vers un volume visible sous 1,75° et à 60 cm au maximum du rayon.
Le trajet corrigé doit aussi être libre. Les bots ne bénéficient d’aucune correction.
Leur [dispersion par difficulté](rapport-bots-venerarbre.md) vaut ±9°, ±3,9°
ou ±2,7° par axe.

Seul le stick droit en mouvement bénéficie d’une sensibilité réduite à 72 %
au survol direct. Il reprend 18 % du déplacement angulaire de la cible,
limités à 0,18 rad/s. Relâcher le stick arrête le suivi. La souris et le
tactile gardent leur rotation libre. Le réticule devient rouge au survol
direct, même sans aide. Une croix jaune de 140 ms et un son bref confirment
la perte de PV signalée par le serveur. La tête reçoit les mêmes 8 dégâts.

En version de débogage, lancer avec `-- --debug-volumes-venerarbre` pour voir
le châssis en cyan, les pilotes assis en jaune et les piétons en vert.
Depuis `goo-goo-kart`, `nice -n 10 godot -s tests/capturer_volumes_venerarbre.gd`
produit `/tmp/volumes-venerarbre.png` pour les [huit modèles dans les deux poses](../captures/arbre/volumes-venerarbre.png).
Le contrôle géométrique se lance avec
`nice -n 10 godot --headless -s tests/essai_visee_venerarbre.gd`.

## Commandes

V au clavier et L3 à la manette activent la charge. L'action est modifiable
dans les paramètres de l'accueil et de la pause. À pied, les commandes de
direction déplacent le pilote, la souris et le stick droit orientent la vue,
clic gauche et RT tirent, clic droit et LT rapprochent le fusil et réduisent
le champ de vision de 75° à 45°. Avec la souris verrouillée, V demande la capture.
Sur le Web, après Échap, le premier clic gauche ou droit dans le canevas ou le
bouton « Clique pour capturer la souris » reprend la capture. Avec la « Visée de
précision sans verrou », maintenir la molette permet de replacer le pointeur au
centre sans tourner la caméra. Ce réglage est disponible dans les paramètres de
pause et actif par défaut sur Firefox de bureau sous Linux avec souris.
Le désactiver rend à la souris sa rotation continue au-delà des bords de l'écran.
La pause libère la souris et neutralise marche et tir.

Au tactile, le bouton Vénérarbre apparaît seulement avec une charge. À pied,
le joystick sert à marcher ; un doigt glissé dans la zone libre oriente la
caméra, avec deux boutons de tir et de visée. Les doigts et états de commande
sont libérés lors des transitions, de la pause et de la fin de partie.

## Organisation

- `partie/venerarbre.gd` possède les charges, les personnages, les échéances,
  l'historique et le tir. Les transitions réseau sont fiables ; les poses
  serveur partent à 20 Hz. Le client prédit sa capsule à chaque pas physique
  et transmet des lots de commandes numérotées à 20 Hz, avec répétition des
  32 derniers pas non acquittés. Le serveur ne reçoit ni position ni durée
  client : il normalise les entrées et consomme au plus un pas par tick, une
  seule fois par numéro. La file et l'historique sont bornés à 128 pas ; une
  session distingue chaque transformation. Marche et tir sont neutralisés
  après 250 ms sans nouvelle commande.
- `partie/personnage_venerarbre.gd` déplace une capsule de 1,75 m et de rayon
  0,35 m. Le serveur cherche un sol et un espace libre autour du kart avant
  d'accepter la descente. Les volumes du fusil sont définis séparément
  dans `partie/volumes_venerarbre.gd`. Chaque pose acquitte le dernier
  pas simulé : le client repart de cette pose et rejoue les pas restants.
  Le propriétaire initialise son regard depuis le cap du kart garé. Le serveur
  réserve le lacet et le tangage répliqués aux autres clients, dont les piétons
  distants utilisent le tampon horodaté des karts (60 à 160 ms). Le serveur
  décide de chaque tir, de son point d'impact et des dégâts.
- `ui/venerarbre_controles.gd` possède seulement la caméra et les entrées
  locales. Sa caméra suit la position prédite interpolée entre deux pas
  physiques, sans interpolation supplémentaire de sa rotation. Un petit
  désaccord est absorbé à au plus 1,5 m/s ; un écart supérieur à 3 m replace
  immédiatement la vue. Le recul reste uniquement sur l'arme : il la relève
  puis revient au repos sans modifier le tangage de la visée, à la souris,
  à la manette et au tactile. Le HUD indique la charge, la durée et la
  direction de l'arbre.
- `effets/pilote_a_pied.gd` assemble la tête du kart et le corps articulé
  de chaque pilote (`assets/pilotes/*/marche.glb`). Dans Blender, les origines
  des pièces marquent les articulations et les segments pointent vers le bas.
  Le déplacement après collision ou interpolation règle la foulée. Le tangage,
  la visée, le tir confirmé et les PV pilotent le haut du corps. Le dessin
  termine sa chute après le retrait de la capsule, sans prolonger le bonus.
- Le lance-glands se reconstruit seul avec
  `blender -b -P outils/blender/venerarbre/lance_glands.py`. Sa crosse
  ajourée, son canon en calice et ses trois glands sont communs aux deux vues.
  À la première personne, les gants encadrent la poignée et le fût en bas à
  droite. La marche fait osciller l'arme. En visée elle se rapproche du
  réticule central, avec un balancement réduit. Le recul et l'éclair de bouche
  jouent également sur le modèle tenu par les autres pilotes.
- `effets/tir_venerarbre.gd` dessine la traçante et joue le claquement. Le
  tireur les déclenche localement avec le recul et l'éclair. À la confirmation,
  il affiche l'impact éventuel. Les autres pilotes reçoivent le tir complet avec
  son spatialisé. Le serveur dédié applique les règles de tir.
- Les bots choisissent l'arbre comme destination puis avancent vers un
  adversaire et tirent une fois transformés.

## Vérifications ciblées

Godot s'exécute avec `--headless --audio-driver Dummy --path goo-goo-kart` et
`-s res://tests/<nom>.gd`. Le runner réseau est
`python3 outils/essai_venerarbre_reseau.py --journaux <dossier>`.

| Essai | Preuve |
| --- | --- |
| `essai_emplacements_venerarbre` | 19 repères dans les six arènes, sol, volume libre, 12 approches par repère, hors marteau au palais, après fusion de main |
| `essai_animation_venerarbre` | Activation des huit pilotes, taille debout, respiration, appuis à 6 et 10 m/s, saut, visée, recul, choc et mort |
| `essai_venerarbre` | Charge non cumulable, délai de 60 s et autre spot, durée de 15 s, retour, cadence, 8 dégâts sur kart et capsule, mort, entrées bornées |
| `essai_bot_venerarbre` | Conduite autonome jusqu'au contact, activation et tir sur une cible en kart : 4,61 m parcourus, 1 tir, 92 PV restants |
| `essai_dangers_venerarbre` | Marteau, mine, noyade et frappe aérienne ignorent le kart garé et blessent le pilote à pied |
| `essai_venerarbre_tactile` | Bouton conditionnel, toucher jusqu'au gestionnaire, marche, regard, tir et visée simultanés, pause et sortie FPS |
| `essai_remappage_venerarbre` | Vrais paramètres accueil et pause, capture clavier et manette, persistance et restauration des préférences |
| `essai_visuels_venerarbre` | Huit pilotes, taille, semelles, marche, recul, balise et effets de tir distincts pour le tireur et les autres pilotes |
| `essai_positions` | Régression du balayage, de l'interpolation et des apparitions |
| `essai_venerarbre_reseau.py` | Serveur et huit clients WebSocket, arrivée tardive sur sept piétons, activation RPC, poses et dégâts répliqués, expiration réelle, retour et déconnexion |
| `essai_venerarbre_fluidite` | Prédiction et vrais acquittements, 80 à 150 ms de latence par trajet avec gigue, correction serveur de 40 cm, images à 120 Hz : pas de 3,75 à 5 cm, aucun retour ni image immobile ; interpolation distante, bornage serveur et doublons ; 2 s de tir puis 1 s de repos pour chaque entrée, tangage constant et arme revenue au repos |
| `essai_venerarbre_web.cjs` | Même banc dans Chromium, WASM/Jolt et GL Compatibility, via un serveur HTTP local et un export d'essai qui inclut les scripts de tests |

La marche reste à 6 m/s, le fusil à 8 dégâts et 10 balles/s, la transformation
à 15 s. Le recul de caméra passe de 0,025 radian par tir à zéro ; celui de
l'arme conserve son amplitude de 0,105 radian et son retour à zéro.

Pour le banc navigateur, lancer
`NODE_PATH=~/.local/share/googookart-outils/node_modules node outils/essai_venerarbre_web.cjs`.
Le script crée un export temporaire dont la scène principale est le banc et
inclut les scripts de tests. Il restaure les réglages du projet et de
l'export avant de démarrer Chromium. Un dossier d'export d'essai existant
peut être passé en argument pour éviter de le reconstruire.

Le script `tests/capturer_venerarbre.gd` produit les six vues d'arène et les
vues subjective, visée et extérieure dans le dossier de rendus demandé.
`--scenario-bonus venerarbre` prépare un ramassage sur le serveur pour un
contrôle manuel du client web. Ce scénario reste inactif en partie normale.

## Limites de validation

Le réseau est testé sur loopback à huit clients. L'export Web et le rendu GL
Compatibility sont validés localement ; aucune mesure sur Raspberry Pi ni
sur téléphone physique n'est effectuée. Le banc déterministe injecte latence
et gigue. Le banc de micro-visée WebSocket ajoute 50 ms par trajet sur loopback.
La marche n'inclut pas de saut et les bots utilisent une
poursuite simple sans navigation spécifique au piéton.
La capture du pointeur est vérifiée dans Chromium et Firefox
fenêtrés sous Xvfb, ainsi que dans Firefox sous Wayland/Mutter. Les scripts des paramètres et des
captures attendent la libération des lecteurs audio avant de se fermer.

## Visée souris dans le navigateur

Sur le Web, la coquille additionne les `movementX/Y` des événements `mousemove`
sous verrou. En visée de précision, elle additionne les écarts entre positions
`clientX/Y` du pointeur dans le canevas.
Le contrôleur lit ces pixels CSS une fois par image par `JavaScriptBridge`.
En natif, il traite toujours les `InputEventMouseMotion.screen_relative`.
La sensibilité de base vaut 0,0025 radian par pixel. « Souris à pied » règle le gain de 25 à 300 %.
La butée à ±1,35 radian s'applique une fois par image, après la souris, le stick
et le tactile. Dès l'image suivante, un mouvement en sens inverse quitte la butée.
Le clic droit commande le zoom et la position du fusil. Le tir anime le recul du
fusil et transmet la commande au serveur.

### Micro-mouvements et délai du tir

Témoin `a46db8c` (incluant `3b11dd1`), export Web en partie avec serveur dédié.
À DPR 1 sous X11, Firefox 162 et Chromium 160 rendent, avant et après correction,
0,150 / 0,300 / 0,450 rad pour 60 mouvements de 1 / 2 / 3 px à 0,0025 rad/px.
Les 24 séries par navigateur couvrent les deux axes, à l'arrêt et en marche,
clic gauche relâché et maintenu. Tolérance par image de 0,00001 rad.

Sous Firefox/Wayland, 60 mouvements de (0, −0,5 px) donnent 0 rad de tangage sous
verrou, puis +0,075 rad en visée de précision. Avec (1, −0,5 px), le lacet vaut
−0,150 rad dans les deux cas, le tangage passe également de 0 à +0,075 rad.
Firefox tronque chaque composante en entier et élimine les vecteurs nuls avant
le DOM. À la ligne 248 de l'ancienne `web/coquille.html`, `movementX/Y` a donc
déjà perdu la fraction. [Conversion dans Firefox 162, lignes 208–212](https://github.com/mozilla-firefox/firefox/blob/FIREFOX_162_0_RELEASE/widget/gtk/nsWindowWayland.cpp#L208-L212)

Délais depuis `mousedown` avec 100 ms aller-retour ajoutées (50 ms par sens).
Trois clics espacés, horloge du navigateur, son coupé. La mesure audio date l'appel
à `play()` et la mesure visuelle vérifie l'éclair au premier rendu.

| Navigateur | Clic → son et traçante, avant → après | Clic → éclair, avant → après |
| --- | --- | --- |
| Firefox 162, X11 | 207–256 → 3–4 ms | 2–8 → 3–4 ms |
| Firefox 162, Wayland | 155–182 (2 tirs reçus sur 3) → 4–6 ms | 0–5 → 3–6 ms |
| Chromium 160, X11 | 381–394 → 3,3–6 ms | 2,3–2,5 → 2,7–3,7 ms |

Dans le témoin, seul le RPC `coup` créait la traçante et le son
(`partie/venerarbre.gd:368–370`). L'éclair et le recul partaient déjà localement.
La lecture du bouton une fois par image (`ui/venerarbre_controles.gd:180`) perdait
un quatrième clic pressé et relâché entre deux rendus. Après correction, ce clic
produit un tir serveur et un seul départ d'effets, avec zéro rendu intermédiaire.
En rafale, le fusil vieillit l'éclair précédent avant le tir suivant pour que même
les images de plus de 85 ms montrent le nouvel éclair. Le banc de fluidité mesure
20 tirs en 2 s à 120 images/s et 10 tirs dans la seconde suivant le clic à 8 images/s.
Le banc `outils/banc_visee_venerarbre_web.cjs` accepte `MICRO_VISEE=1` pour ces
séries, `MICRO_VISEE=tir` pour les clics seuls et `MUTTER_VISEE=1` pour les
mouvements fractionnaires sous un compositeur Mutter privé.

### Mesure sur le pack publié

Le témoin est le pack `index-dbac70c60b994e6f.pck` servi par le site, exécuté
localement avec sa coquille et son moteur. Le navigateur, le serveur dédié et
le deuxième pilote ouvrent le même pack. Le banc présente le serveur local dans
l'annuaire. XTest clique sur Multijoueur, sur le salon, puis sur le premier
pilote dans le navigateur fenêtré. Le scénario du serveur fournit la charge et
prolonge sa durée. Le pilote navigateur utilise V, le tir et le zoom ordinaires.

**Verrou Firefox.** Dans le pack publié, V arrive au script après la fin du
`keydown`. Godot met la touche en file à la ligne 221 de
`display_server_web.cpp` et appelle `process_keys()` dans `process_events()`
à la ligne 1470. L'ancienne coquille demandait ensuite `unadjustedMovement`
et réessayait de façon asynchrone après un refus. Firefox vérifie la présence
d'une activation utilisateur sur chaque demande. [Traitement de la touche par Godot](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/display_server_web.cpp#L216-L225) · [Vidage de la file](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/display_server_web.cpp#L1469-L1499) · [Condition de capture dans Firefox](https://github.com/mozilla-firefox/firefox/blob/main/dom/base/PointerLockManager.cpp#L278-L289)

Avec la durée d'activation Firefox du profil de test réduite de 5 000 à 20 ms,
l'ancien export a reçu `NotSupportedError`, puis `NotAllowedError` à la
seconde demande. Le curseur est resté libre. Avec le correctif, le gestionnaire
du `keydown` traite la file Godot pendant le geste si le pilote possède la
charge. La touche configurée déclenche une seule demande ordinaire et
`document.pointerLockElement` devient le canevas. Une demande refusée ou un
Échap affiche le bouton « Clique pour capturer la souris ». Son appui demande
le verrou avant le relâchement. Le premier clic sur le canevas peut aussi le
reprendre. Si le joueur maintient le bouton droit pendant cette reprise, le
`mousedown` du bouton gauche parvient à Godot et le serveur confirme les tirs.

Un second essai sert la page avec une politique CSP qui interdit le verrou.
Sur Firefox, le pack publié a tiré onze projectiles avec le curseur libre et
n'a proposé aucune reprise. L'export corrigé a affiché le bouton. Les déplacements
du curseur libre et les clics ont produit zéro rotation et zéro tir. Ce cas
exerce le refus du navigateur sans remplacer son API par un simulacre.

Dans Godot 4.7.2, `library_godot_input.js` multiplie le déplacement de chaque
`pointermove` par le rapport taille du tampon / taille CSS du canevas.
`display_server_web.cpp` recopie les deux axes dans `screen_relative`. Le
gestionnaire de `mousedown` du moteur donne le focus au canevas et transmet le
bouton. [Mouvements et boutons dans le moteur Web](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_input.js#L524-L569) · [Construction de l'événement Godot](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/display_server_web.cpp#L327-L350)

À une échelle d'écran de 80 %, le moteur multiplie chaque axe par environ 0,8.
L'ancienne ligne 87 de `ui/venerarbre_controles.gd` divisait ensuite par
`maxf(DisplayServer.screen_get_scale(), 1.0)`, donc par 1. Un balayage de
120 pixels CSS vers le haut perdait 3,43° à 3,44° de tangage, y compris au
clic gauche, au clic droit et aux deux clics maintenus. Le banc précédent
utilisait une échelle de 100 %, écoutait le même `pointermove` que Godot et
attendait la confirmation d'un bouton avant de commencer le geste suivant. Il
attendait également un verrou effectif avant la première mesure, avec un clic
gauche de rattrapage si V échouait. Un joueur dont le curseur restait libre
sortait donc du cas mesuré.

Les fractions donnent le nombre d'images dépassant 0,00001 radian d'erreur
sur le nombre d'images du balayage à 80 % d'échelle.

| Navigateur | Gauche avant | Gauche après | Droit avant | Droit après | Les deux avant | Les deux après |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Firefox 162 | 14/16 | 0/16 | 11/14 | 0/15 | 13/16 | 0/20 |
| Chromium 160 | 15/17 | 0/13 | 10/13 | 0/8 | 28/31 | 0/23 |

Avec les deux boutons maintenus, 15 pixels CSS vers le haut dans une image
doivent ajouter 0,037500 radian de tangage. Les exports publiés ont ajouté
0,030000 dans Firefox (image 219) et 0,030028 dans Chromium (image 294).
Les exports corrigés ont ajouté 0,037500 dans Firefox (image 248) et dans
Chromium (image 286).

Sur l'ensemble des séquences à cette échelle, les deux angles suivent le
document sur 221 images Firefox et 232 images Chromium après correction. La
position de la caméra du pilote immobile est constante à 0,0001 m près. Le
tableau par image conserve aussi les essais interrompus et leur motif dans
`fin_essai`. [Mesures de la partie Web](../captures/perf/visee-venerarbre-web.csv)

Le nouveau banc enregistre séparément `mousemove`, `pointermove` et
`pointerrawupdate`, y compris quand les boutons changent au milieu d'une
diagonale. Il compare le déplacement X11 à celui livré au document puis
intègre `mousemove` jusqu'à chaque `frame_pre_draw` pour retrouver les angles
attendus. Il contrôle aussi les tirs confirmés par le serveur et le champ de
vision. La colonne `coups` compte les confirmations reçues du serveur depuis
le début du relevé. Une cellule vide indique une mesure indisponible. Le pack
publié journalisait l'orientation de la caméra et les commandes.

À 100 %, chaque mouvement isolé d'un pixel CSS donne 0,0025 radian sur
l'axe correspondant. À 125 %, Firefox restitue aussi les séries de douze
pas d'un pixel physique, chacun inférieur à un pixel CSS. Avec le clic droit
maintenu, trois appuis de tir à souris immobile ont laissé les deux angles
au repos sur toutes les images. Dans Firefox à 80 %, le client avait reçu
quatre confirmations de tir à l'image 175. Le tangage et le lacet y
valaient chacun 0,00000000 radian.

Une sonde sur le contrôleur antérieur a comparé le même parcours Firefox avec
le Control plein écran `/root/Accueil/Menu` visible puis masqué. Visible, son
signal `gui_input` a reçu 16 événements de bouton et 42 de glisser. Masqué,
il en a reçu zéro. Les deux parcours ont donné zéro écart entre les pixels
et la caméra avec des tirs confirmés. Le contrôleur du Vénérarbre recevait
déjà `_input` avant la GUI. La frappe de Margeniol utilise `_unhandled_input`
après la GUI.

Pendant les rafales, le verrou est resté sur le canevas. Les clics successifs
et simultanés ont produit zéro nouvelle demande. Une nouvelle session de
capture, la pause et la sortie à pied vident les déplacements en attente.
Sur la version corrigée,
`?mesure_visee=1` journalise dans la console du navigateur chaque déplacement
reçu avec ses boutons, le verrou et la pose de la caméra à chaque image.

Sur le pack publié, le refus de V et la perte de sensibilité ont été reproduits.
Avec le délai d'activation Firefox par défaut à 100 %, la deuxième demande
de V a obtenu le verrou et les 192 images du parcours ont suivi la souris.
La bascule jusqu'aux pieds après trois balles reste à confirmer sur le poste
du joueur. À 100 %, pendant un essai Chromium du pack corrigé avec le clic
gauche maintenu, XTest a envoyé dix pas verticaux de 10 pixels. Les trois
flux du navigateur ont livré 90 pixels sur 100. Le banc a signalé l'écart de
livraison. La caméra a suivi les pixels reçus sur les 162 images enregistrées
avant l'arrêt de cet essai. Un parcours Chromium indépendant à 100 % a
abouti avec 227 images sans écart, y compris le premier pas d'un pixel après
la reprise du verrou. Lorsque le joueur garde le clic droit de reprise
enfoncé, le serveur confirme au moins trois nouveaux tirs dans chaque
navigateur. Les 252 images du parcours Chromium et les 269 images Firefox
restent dans la tolérance.

Les essais natifs `essai_venerarbre`, `essai_venerarbre_fluidite`,
`essai_venerarbre_tactile` et `essai_remappage_venerarbre` terminent avec
le code 0. Le serveur et les huit clients de `essai_venerarbre_reseau.py`
terminent aussi avec le code 0, sans erreur de script ni de RPC.

Pour refaire la mesure du pack courant, lancer ces commandes depuis la racine du dépôt.
Utiliser `NAVIGATEUR=firefox` pour Firefox, `ECHELLE=1` pour 100 % et
`CLIC_REPRISE=3` pour reprendre le verrou avec le bouton droit. Ajouter
`ACTIVATION_MS=20` pour le profil Firefox à activation courte ou
`CAPTURE_INTERDITE=1` pour la page où le navigateur refuse la capture.

```sh
export_visee=$(mktemp -d)
~/.local/bin/godot --headless --audio-driver Dummy --path goo-goo-kart --export-release Web "$export_visee/index.html"
ECHELLE=0.8 TRACE_VISEE=/tmp/visee.csv JOURNAL_VISEE=/tmp/visee.log \
  NODE_PATH=~/.local/share/googookart-outils/node_modules \
  xvfb-run -a -s '-screen 0 1920x1080x24' node outils/banc_visee_venerarbre_web.cjs "$export_visee"
```

### Régression mesurée sur la révision 90d264b

Sur la révision `90d264b`, le code de `ui/venerarbre_controles.gd` introduit
par `626ffc2` produisait deux défauts mesurables pendant une rafale.

- **Retour de butée au clic gauche.** Aux lignes 95 à 105, un déplacement
  vertical de plus de 0,25 radian conservait l'excès pendant 0,2 s. Depuis
  1,20 rad, 160 px vers le haut produisaient 1,60 rad en mémoire et 1,35 rad
  à l'écran. À l'image suivante, 24 px à droite et 40 px vers le bas devaient
  donner −0,06 rad de lacet et 1,25 rad de tangage. Chromium donnait −0,06 et
  1,35 rad. Avec le correctif, les deux angles suivent le premier mouvement de
  retour. Le délai était réarmé par un grand mouvement vertical.
- **Diagonale rapide, clics droit et gauche maintenus.** Aux lignes 89 à 91,
  dès qu'un axe dépassait 45 % de la fenêtre dans un événement reçu par Godot,
  les deux axes étaient rejetés. Chromium a livré 64 px à droite et 336 px vers
  le bas dans une image à 45° de champ de vision. La caméra a perdu les 48,13°
  de tangage et les 9,17° de lacet correspondants. Le contrôleur utilise
  désormais tous les pixels reçus dès la capture, y compris les premières 0,1 s.

Le banc de cette révision lance l'export Web de la partie
et un serveur dédié WebSocket local. Il active le Vénérarbre avec V et envoie
les mouvements et les boutons par X11. Pour chaque trajet, il vérifie les pixels
et les boutons livrés au navigateur. À chaque image, il compare leur intégrale
à l'orientation de la caméra active juste avant le rendu et compte les tirs
confirmés par le serveur. Le témoin utilise les règles de `90d264b` et la même
sonde de mesure. Le verrou est resté sur le canevas pendant les rafales.
Les balayages lents à mi-hauteur suivaient déjà les deux axes dans le témoin.
Sous Xvfb, un envoi XTest en bloc sans intervalle peut perdre des pixels avant
leur livraison au jeu, y compris sur un canevas vide. Le banc espace les pas
rapides de 2 ms et signale tout écart entre le trajet X11 et les événements DOM.

| Navigateur sous Xvfb | Écart maximal avant, tangage / lacet | Images hors tolérance avant | Images hors tolérance après |
| --- | --- | --- | --- |
| Chromium 160 | 48,13° / 9,17° | 18 / 104 | 0 / 76 |
| Firefox 162 | 48,13° / 8,02° | 13 / 133 | 0 / 124 |

La tolérance vaut 0,00001 radian, soit 0,004 pixel au réglage par défaut.
Le fichier contient les déplacements, les commandes, les tirs confirmés et les
angles attendus et observés pour chaque image. [Mesures avant et après](../captures/perf/visee-venerarbre.csv)

## Finition du HUD

Le panneau Vénérarbre reprend le thème partagé du HUD : fond sapin arrondi,
police grasse italique et texte citron. Centré en haut à 82 pixels, il affiche
la charge prête et la commande configurée, puis une jauge sur 15 secondes
pendant la transformation. Sans charge, seule la direction et la distance
d'un arbre disponible apparaissent. La mention « emplacement vide » est supprimée.
Validation : import éditeur Godot sans erreur de script. Les captures en jeu
aux deux résolutions restent à effectuer pour confirmer les collisions visuelles.

L'icône définitive est un rendu transparent du modèle `arbre_meme.glb`, produit
par `tests/rendre_icone_venerarbre.gd`. Le script ciblé
`tests/capturer_hud_venerarbre.gd` photographie la charge en kart et le pouvoir
à pied aux deux résolutions, avec commandes tactiles en 844×390.
Les quatre captures ont été inspectées : panneau entièrement dans l'écran,
sans chevauchement avec les autres panneaux ni la zone centrale de visée.
