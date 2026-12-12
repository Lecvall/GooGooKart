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

## Commandes

V au clavier et L3 à la manette activent la charge. L'action est modifiable
dans les paramètres de l'accueil et de la pause. À pied, les commandes de
direction déplacent le pilote, la souris et le stick droit orientent la vue,
clic gauche et RT tirent, clic droit et LT visent. Le clic gauche demande
également la capture de la souris. Si l'hôte web ne l'accorde pas, glisser en
maintenant le clic droit permet d'orienter la vue. La pause libère la souris
et neutralise marche et tir.

Au tactile, le bouton Vénérarbre apparaît seulement avec une charge. À pied,
le joystick sert à marcher ; un doigt glissé dans la zone libre oriente la
caméra, avec deux boutons de tir et de visée. Les doigts et états de commande
sont libérés lors des transitions, de la pause et de la fin de partie.

## Organisation

- `partie/venerarbre.gd` possède les charges, les personnages, les échéances,
  l'historique et le tir. Les transitions réseau sont fiables ; les poses
  serveur partent à 20 Hz. Les entrées client sont normalisées, bornées et
  cessent de produire marche et tir après 250 ms sans réception.
- `partie/personnage_venerarbre.gd` déplace une capsule de 1,75 m et de rayon
  0,35 m. Le serveur cherche un sol et un espace libre autour du kart avant
  d'accepter la descente. Le fusil utilise cette capsule pour toucher le
  personnage, y compris à hauteur de tête.
- `ui/venerarbre_controles.gd` possède seulement la caméra et les entrées
  locales. Le HUD indique la charge, la durée et la direction de l'arbre.
- `effets/pilote_a_pied.gd` reprend les huit têtes et leurs couleurs sur une
  tenue commune. Le fusil et la balise proviennent des GLB reproductibles
  avec `blender -b -P outils/generer_venerarbre.py`. Marche, visée et tir
  animent les maillages sans modifier les règles du serveur.
- Le lance-glands se reconstruit seul avec
  `blender -b -P outils/blender/venerarbre/lance_glands.py`. Sa crosse
  ajourée, son canon en calice et ses trois glands sont communs aux deux vues.
  À la première personne, les gants encadrent la poignée et le fût en bas à
  droite. La marche fait osciller l'arme. En visée elle se rapproche du
  réticule central, avec un balancement réduit. Le recul et l'éclair de bouche
  jouent également sur le modèle tenu par les autres pilotes.
- `effets/tir_venerarbre.gd` dessine la traçante et l'impact autorisés par le
  serveur et joue un claquement synthétisé. Le serveur dédié ne charge pas
  ces maillages et sons.
- Les bots choisissent l'arbre comme destination puis avancent vers un
  adversaire et tirent une fois transformés.

## Vérifications ciblées

Godot s'exécute avec `--headless --audio-driver Dummy --path goo-goo-kart` et
`-s res://tests/<nom>.gd`. Le runner réseau est
`python3 outils/essai_venerarbre_reseau.py --journaux <dossier>`.

| Essai | Preuve |
| --- | --- |
| `essai_emplacements_venerarbre` | 19 repères dans les six arènes, sol, volume libre, 12 approches par repère, hors marteau au palais, après fusion de main |
| `essai_venerarbre` | Charge non cumulable, délai de 60 s et autre spot, durée de 15 s, retour, cadence, 8 dégâts sur kart et capsule, mort, entrées bornées |
| `essai_bot_venerarbre` | Conduite autonome jusqu'au contact, activation et tir sur une cible en kart : 4,61 m parcourus, 1 tir, 92 PV restants |
| `essai_dangers_venerarbre` | Marteau, mine, noyade et frappe aérienne ignorent le kart garé et blessent le pilote à pied |
| `essai_venerarbre_tactile` | Bouton conditionnel, toucher jusqu'au gestionnaire, marche, regard, tir et visée simultanés, pause et sortie FPS |
| `essai_remappage_venerarbre` | Vrais paramètres accueil et pause, capture clavier et manette, persistance et restauration des préférences |
| `essai_visuels_venerarbre` | Huit pilotes, taille, semelles, marche, recul et réutilisation de la balise |
| `essai_positions` | Régression du balayage, de l'interpolation et des apparitions |
| `essai_venerarbre_reseau.py` | Serveur et huit clients WebSocket, arrivée tardive sur sept piétons, activation RPC, poses et dégâts répliqués, expiration réelle, retour et déconnexion |

Le script `tests/capturer_venerarbre.gd` produit les six vues d'arène et les
vues subjective, visée et extérieure dans le dossier de rendus demandé.
`--scenario-bonus venerarbre` prépare un ramassage sur le serveur pour un
contrôle manuel du client web. Ce scénario reste inactif en partie normale.

## Limites de validation

Le réseau est testé sur loopback à huit clients. L'export Web et le rendu GL
Compatibility sont validés localement ; aucune mesure sur Raspberry Pi ni
sur téléphone physique n'est effectuée. La marche n'inclut pas de saut et
les bots utilisent une poursuite simple sans navigation spécifique au piéton.
Le navigateur intégré Orca utilisé pour le contrôle n'a pas accordé le
verrouillage de souris ; le parcours FPS et pause fonctionne et le glissement
au clic droit reste disponible. La capture effective du pointeur reste à
vérifier dans un navigateur externe. Les scripts des paramètres et des
captures attendent la libération des lecteurs audio avant de se fermer.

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
