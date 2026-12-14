# Classements Speedrun

Dans **Multijoueur → Créer un serveur → Course**, activer **Speedrun** pour courir sans objets ni pouvoirs. Les bots sont facultatifs. Depuis **Classements**, choisir un circuit et une cylindrée puis **Contre-la-montre** pour partir directement en salon privé avec le dernier pilote sélectionné.

Le serveur mesure les passages cumulés en millisecondes depuis « Partez ! ». Seuls les humains qui passent la dernière ligne sont enregistrés. Un replacement conserve le chrono. Une déconnexion avant l’arrivée invalide la tentative. Chaque pseudo a une entrée par piste et cylindrée, avec le meilleur tour de sa course la plus rapide. Les pseudos sont déclaratifs et sensibles à la casse. Deux personnes utilisant le même pseudo partagent le même record.

## Déploiement sur le Pi

La procédure habituelle `outils/deployer_pi.sh` met à jour les packs client et serveur, l’annuaire et le vhost. `salons/installer_pi.sh` vérifie la configuration nginx, la recharge et redémarre le service utilisateur. Le compte du service doit pouvoir écrire dans `~/.local/share/googookart/` et disposer du module Python standard `sqlite3`. Le premier démarrage crée le répertoire puis `speedrun.sqlite3`, hors de `~/googookart/web/` et de la distribution. Pour une sauvegarde à chaud, utiliser l’API de sauvegarde SQLite.

L’annuaire écoute sur `127.0.0.1:9099`. À chaque démarrage il génère un secret de 32 octets aléatoires et le transmet dans `GOOGOO_SPEEDRUN` aux seuls processus de course classée. Aucune clé à installer dans les clients ni dans nginx.

- `POST /api/salons` accepte `"speedrun": true` en Course. Une place exige un mot de passe et supprime la balade.
- `GET /api/classement?piste=voie_lardon&cylindree=150&pseudo=Camille` renvoie `top` (dix records maximum, ex æquo au même rang) et `personnel` (objet ou null, pseudo facultatif). Dates UTC. Les circuits sont `voie_lardon`, `blocus_2`, `googoo`, `hmigo`. Les cylindrées sont 50, 100, 150, 200, 500 et 1000.
- `POST /interne/speedrun` reste local, sans route nginx. Godot fournit l’en-tête `Authorization: Bearer …` et les champs `piste`, `cylindree`, `pseudo`, `pilote` et `passages`. L’annuaire calcule le total et le meilleur tour, puis renvoie aussi le rang obtenu et le booléen `record`.

## Vérifications locales

Après import des ressources Godot, lancer depuis la racine du dépôt les commandes suivantes. Le second test fait parcourir les quatre tracés à des karts simulés avec une horloge déterministe et un vrai annuaire HTTP temporaire.

```sh
export TMPDIR=/var/tmp
nice -n 10 python3 -m unittest salons.test_lobby
nice -n 10 python3 outils/essai_speedrun.py
```

Pour les quatre captures, définir `GGK_CAPTURES` sur un répertoire temporaire existant et lancer le second test sous Xvfb. Cette variante utilise la Voie Lardon et neuf records de démonstration dans la base temporaire.
