# Administration de partie

Ouvrir le panneau avec Ctrl+Maj+F10, Select+Start maintenus deux secondes,
ou cinq taps sur le chrono en moins de 1,8 seconde. Le panneau ne suspend pas
la partie. Les pouvoirs et bascules concernent le joueur qui les demande.
Le Vénérarbre donne une charge non cumulable, utilisable avec V en Bataille.
La Course ne prend pas en charge cette transformation. Le bouclier remplace
l'objet en main ; la recharge rend le Googoo time immédiatement disponible.
Les commandes réussies sont annoncées à tous dans le fil des éliminations.

En solo/local, le joueur hébergeur accède sans code. En ligne, saisir le code
une fois pour la partie connectée. Le serveur conserve l'autorisation jusqu'à
la déconnexion. Cinq erreurs bloquent cet identifiant et cent tentatives au
total bloquent les nouvelles authentifications jusqu'au redémarrage du serveur.
Les demandes sont limitées à une toutes les 500 ms par joueur.

Sur le Pi, le service est un service utilisateur (`systemctl --user`). Le
secret se place hors dépôt dans `~/.config/googookart-admin.env` (mode 600),
et un complément de service le charge. Ce complément est dans
`googookart.service.d`, que le déploiement ne réécrit pas. Depuis une session
SSH sur le Pi :

```sh
read -rs -p "Code admin : " c && echo && (umask 077 && printf 'GOOGOOKART_ADMIN=%s\n' "$c" > ~/.config/googookart-admin.env) && unset c
mkdir -p ~/.config/systemd/user/googookart.service.d
printf '[Service]\nEnvironmentFile=%%h/.config/googookart-admin.env\n' > ~/.config/systemd/user/googookart.service.d/admin.conf
systemctl --user daemon-reload && systemctl --user restart googookart.service
```

Le redémarrage coupe les parties en cours. `lobby.py` transmet automatiquement
cette variable aux nouveaux serveurs Godot, sans la publier dans l'annuaire.
Sans variable, ou si elle est vide, l'administration en ligne est désactivée.
Utiliser la connexion WSS habituelle du Pi pour protéger le code en transit.

Le panneau consulte le statut du serveur à chaque ouverture, sans compter une
tentative de code. Sans secret, il affiche « Admin désactivé sur ce serveur ».
Avec un secret, le champ masqué et Valider permettent l'authentification ; un
refus reste visible. Une session autorisée affiche les sept actions avec le
motif des indisponibilités (phase d'attente, Course, pilote éliminé, etc.).
Échap ou B ferme le panneau ; le premier contrôle utilisable reçoit le focus.

Ajouter un bot et Retirer un bot réutilisent le remplissage de bataille en
attente et en cours de partie. Le salon reste limité à huit places (ou au
maximum configuré s'il est inférieur). Le retrait choisit le dernier bot et
ne retire jamais d'humain. Ces actions sont grisées en Course, aux scores,
si le salon est complet ou si aucun bot n'est présent, selon l'action.

Invincible bloque tous les dégâts au point d'entrée serveur du combat.
Une chute ou noyade replace immédiatement le pilote sur un point libre sans
perdre de PV, en terminant sa transformation éventuelle en Vénérarbre.
Invisible masque le kart, son nom, sa barre de vie et le piéton du Vénérarbre
chez les autres joueurs. Le pilote conserve sa vue habituelle et les bots
ignorent cette cible. Les collisions restent actives pour conserver la même
simulation physique autoritaire et le classement reste inchangé.
Les boutons indiquent l'état activé ou désactivé ; une mention discrète du
HUD rappelle les modes personnels actifs. Chaque bascule est annoncée
publiquement avec son nouvel état et disparaît à la déconnexion ou aux scores.
