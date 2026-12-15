# Classements Speedrun

Dans **Multijoueur → Créer un serveur → Course**, activer **Speedrun** pour courir sans objets ni pouvoirs. Les bots sont facultatifs. Depuis **Classements**, choisir un circuit et une cylindrée puis **Contre-la-montre** pour partir directement en salon privé avec le dernier pilote sélectionné.

Le serveur mesure les passages cumulés en millisecondes depuis « Partez ! ». Seuls les humains qui passent la dernière ligne sont enregistrés. Un replacement conserve le chrono. Une déconnexion avant l’arrivée invalide la tentative. Chaque pseudo a une entrée par piste et cylindrée, avec le meilleur tour de sa course la plus rapide. Les pseudos sont déclaratifs et sensibles à la casse. Deux personnes utilisant le même pseudo partagent le même record.

## Déploiement sur le Pi

La procédure habituelle `outils/deployer_pi.sh` met à jour les packs client et serveur, l’annuaire et le vhost. `salons/installer_pi.sh` vérifie la configuration nginx, la recharge et redémarre le service utilisateur. Le compte du service doit pouvoir écrire dans `~/.local/share/googookart/` et disposer du module Python standard `sqlite3`. Le premier démarrage crée le répertoire puis `speedrun.sqlite3`, hors de `~/googookart/web/` et de la distribution. Pour une sauvegarde à chaud, utiliser l’API de sauvegarde SQLite.

L’annuaire écoute sur `127.0.0.1:9099`. À chaque démarrage il génère un secret de 32 octets aléatoires et le transmet dans `GOOGOO_SPEEDRUN` aux seuls processus Speedrun ou Bot or. Aucune clé à installer dans les clients ni dans nginx.

- `POST /api/salons` accepte `"speedrun": true` en Course. Une place exige un mot de passe et supprime la balade.
- `GET /api/classement?piste=voie_lardon&cylindree=300&pseudo=Camille` renvoie `top` (dix records maximum, ex æquo au même rang) et `personnel` (objet ou null, pseudo facultatif). Dates UTC. Les circuits sont `voie_lardon`, `blocus_2`, `googoo`, `hmigo`. Les cylindrées sont 300 (par défaut), 500 et 1000 cc uniquement.
- `POST /interne/speedrun` reste local, sans route nginx. Godot fournit l’en-tête `Authorization: Bearer …` et les champs `piste`, `cylindree`, `pseudo`, `pilote` et `passages`. L’annuaire calcule le total et le meilleur tour, puis renvoie aussi le rang obtenu et le booléen `record`.

Sans champ `cylindree`, la création d'un salon Course ou Speedrun choisit 300 cc.
L'API refuse les anciennes classes (50, 100, 150, 200 et 250) pour les salons et
les classements, en lecture comme en écriture. Les records déjà sauvegardés pour
ces classes restent dans SQLite mais ne sont plus proposés. Ils ne sont jamais
convertis en records 300 cc, dont l'équilibrage est différent. Les records 500 et
1000 cc restent accessibles. Déployer l'annuaire et les packs ensemble.

## Vérifications locales

Après import des ressources Godot, lancer depuis la racine du dépôt les commandes suivantes. Le second test fait parcourir les quatre tracés à des karts simulés avec une horloge déterministe et un vrai annuaire HTTP temporaire.

```sh
export TMPDIR=/var/tmp
nice -n 10 python3 -m unittest salons.test_lobby
nice -n 10 python3 outils/essai_speedrun.py
```

Pour les quatre captures, définir `GGK_CAPTURES` sur un répertoire temporaire existant et lancer le second test sous Xvfb. Cette variante utilise la Voie Lardon et neuf records de démonstration dans la base temporaire.

## Défi du Bot or

Dans un salon Course, activez **Bot or** et choisissez **1000cc**. En course classique comme en Speedrun, terminez devant lui sur chacun des quatre circuits. Une égalité, un abandon humain ou un remplacement du Bot or pendant la manche ne comptent pas. Le serveur compare les arrivées après avoir traité tous les pilotes du même pas. Vous pouvez donc gagner le défi même si un autre joueur finit premier. Le fantôme suit les règles de la piste, sans collisions avec les concurrents ni interaction avec les objets et pouvoirs.

**Classements** et **Choisir un pilote** affichent la progression. Après la dernière victoire, utilisez le bouton **Kart standard** du choix du pilote en réseau pour passer au **Kart or**. Le serveur vérifie le pseudo à l'inscription. Le kart joueur garde ses collisions et reste opaque. Comme les records, le défi repose sur le pseudo déclaré, sans authentification de son propriétaire.

Les résultats du salon indiquent le temps total et le meilleur tour de chacun, y compris les bots. Les concurrents encore en piste à la clôture sont non classés. En Speedrun à plusieurs, le titre indique aussi le rang personnel en ligne. Le top 10 reste accessible depuis Classements et après le contre-la-montre solo.

### Migration et routes

Déployer ensemble les packs (avec les ressources TAS), l'annuaire et la configuration nginx. Au redémarrage, `initialiser()` ajoute automatiquement `victoires_or(pseudo, piste, date)` si elle manque. La clé primaire composée rend les répétitions sans effet. Ne pas supprimer ni remplacer la base des records. La liste `PISTES` détermine les circuits exigés au moment de la lecture.

- `GET /api/or?pseudo=Camille` fournit `circuits` (identifiants battus), `total` et `debloque`. nginx autorise uniquement la lecture.
- `POST /interne/speedrun` reçoit aussi les victoires avec `{"victoire_or":true,"pseudo":"Camille","piste":"googoo","cylindree":1000}`. Seuls les serveurs Speedrun ou Bot or reçoivent le jeton. L'annuaire refuse toute autre cylindrée pour le défi. Une victoire n'insère aucun record.
- Sans annuaire, le défi ne peut pas être enregistré et l'inscription conserve le kart standard.

Le test `TMPDIR=/var/tmp nice -n 10 python3 outils/essai_speedrun.py --or` simule les quatre courses sur une base temporaire, puis compare les temps et les peintures reçus par deux clients WebSocket indépendants. Ajouter `GGK_CAPTURES` et lancer sous Xvfb pour les captures de démonstration.
