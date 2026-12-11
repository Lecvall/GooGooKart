# Salons de bataille sur le Pi

Le 10 décembre 2026, le Pi a exécuté le code de la branche `salons` au commit
`4d4a8d4`. Le pack serveur, le pack PC et le site Web ont été exportés depuis
une archive Git de ce commit. Les captures viennent du site public dans Chromium.

## Parcours vérifiés

| Action | Résultat observé |
| --- | --- |
| Créer « Piste Citron » et « Garage Praline » | Le premier apparaît sur `/ws/9101`. Chromium crée le second depuis la grille (HTTP 201), choisit un pilote et le rejoint sur `/ws/9102`. |
| Ouvrir la liste | L’officiel et les deux salons apparaissent. Garage Praline indique la protection. |
| Entrer un mauvais mot de passe | Refus côté serveur, retour au champ secret dans la modale « Accès refusé ». |
| Entrer le bon mot de passe | Le Pi enregistre le pilote. Deux clients headless rejoignent ensuite chacun des deux salons. L’API affiche simultanément 2/2 en partie pour les deux. Chaque paire réplique uniquement ses deux pseudos. |
| Rejoindre à trois un salon de deux places | Le troisième client reçoit « Partie complète ou aucun départ libre. ». |
| Dépasser les bornes | Nom contenant des chevrons, maximum de neuf joueurs et mode Course refusés avec HTTP 400. La sixième création en une minute depuis la même adresse est refusée avec HTTP 429. Avec six salons ouverts après expiration de cette fenêtre, la création renvoie HTTP 409. |
| Rejoindre l’officiel pendant que les salons temporaires existent | Deux clients sur le WebSocket historique, déplacement distant 23,70 m, écart moyen 0,63 m. |

Les derniers joueurs ont quitté les deux salons à 23 h 32 min 28 s. À
23 h 37 min 32 s, l’API publique affichait uniquement l’officiel. Les ports
9101–9105 étaient libérés et le lobby conservait son PID.

[Liste des salons](liste.png) · [Création dans Chromium](creation.png) · [Refus du mot de passe](mot-de-passe-refuse.png)

## Consommation mesurée

Mesure du cgroup utilisateur `googookart.service` (lobby Python et processus
Godot réunis), sans joueurs connectés. La mémoire vient de `memory.current`
et comprend le cache imputé au service. Le CPU est le delta de `usage_usec`
dans `cpu.stat` sur cinq secondes. 100 % représente un cœur du Pi 5.

| Salons ouverts, officiel compris | RAM | CPU |
| ---: | ---: | ---: |
| 1 | 55,6 Mio | 0,84 % |
| 3 | 145,3 Mio | 1,86 % |
| 6 | 280,5 Mio | 3,76 % |

Ces chiffres décrivent le coût à vide. La charge en bataille avec 48 joueurs
ou des bots reste à mesurer.

## Exploitation et reproduction

Le service utilisateur Python supervise l’officiel sur 9080 et un serveur Godot
par salon temporaire sur 9101–9116. Les temporaires écoutent uniquement en
loopback. Les processus séparés réutilisent le cycle de manche du jeu et
isolent la réplication. L’API conserve les réglages en mémoire et lit les fichiers
de statut écrits par renommage atomique. Le serveur vérifie le mot de passe lors de
l’authentification réseau, avant la réplication, puis à l’inscription du pilote.
L’empreinte salée est transmise au processus dans son environnement.

Depuis une copie propre, `bash outils/deployer_pi.sh` importe et exporte le jeu,
transfère les packs, installe le lobby et vérifie que l’officiel publie son état.
Le service accepte `SALONS_MAX` (fermeture des salons vides après 120 secondes) dans une surcharge systemd
utilisateur. Le plafond de six inclut l’officiel. Le délai par défaut est 300 s.

Pour reproduire, ouvrir le site, créer deux salons de deux places dont un
protégé, puis choisir un pilote. Vérifier la liste dans un autre client. Pour
joindre automatiquement un salon avec Godot, copier son adresse dans l’API,
puis lancer une instance par joueur avec un pseudo distinct.

```sh
curl -fsS https://googookart.davidtom.ovh/api/salons
godot --headless --audio-driver Dummy --path goo-goo-kart -- \
  --rejoindre wss://googookart.davidtom.ovh/ws/9101 --pseudo Citron1 --journal
```

Pour un salon protégé, le client headless lit `GOOGOO_SECRET_CLIENT` dans son
environnement. Dans un terminal Bash, `read -rs GOOGOO_SECRET_CLIENT` puis
`export GOOGOO_SECRET_CLIENT` permettent de le saisir sans l’inscrire dans
l’historique des commandes. Fermer les clients pour déclencher le délai à vide.
Les notes d’exploitation du Pi sont dans `~/notes-pi/googookart.md`
et `~/notes-pi/reseau.md`.

Le déploiement a sauvegardé le vhost dans
`/etc/nginx/sites-available/googookart.bak-20261210-232819`, validé la configuration
avec `nginx -t`, puis rechargé nginx. Les huit hôtes publics vérifiés avant et
après ont renvoyé les mêmes codes HTTP (note 200, accueil/www/cours/supabase 401,
esp/pb/hooks 404).

## Vérifications du jeu

Import et lancement headless de 300 images avec audio Dummy, sans erreur de
script. Les tests de conduite, dégâts, réplication WebSocket, combat, cubes,
cycle de manche et les onze scénarios de bonus passent. Le parcours de menu
à la manette sous Xvfb affiche « Navigation manette et réplication des pilotes
vérifiées ». Le banc Web Chromium termine ses onze scénarios. Le plus grand
intervalle entre deux images mesurées est 50,0 ms (mine).

Deux anciens clients du commit `a9c5c6f` rejoignent aussi l’officiel actuel
sur `/ws` (écart moyen 0,80 m). Un troisième pilote a rejoint une manche déjà
démarrée avec deux joueurs et le statut historique a publié trois joueurs sur
huit en cours de manche.

## Intégration dans mvp

Le code des effets visuels reste indépendant. Pour les bots, conserver les
contrôles d’inscription et de capacité dans `partie.gd`. Le champ public
`bots` vaut zéro. Une configuration avec bots devra distinguer joueurs humains
et bots dans le statut utilisé pour fermer les salons vides. Le mode Course
devra étendre ensemble les valeurs autorisées du lobby, les arguments du
serveur et le sélecteur de la grille.
