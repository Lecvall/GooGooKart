# Classements Speedrun

Dans **Multijoueur → Créer un serveur → Course**, activer **Speedrun** pour courir sans objets ni pouvoirs. Les bots sont facultatifs. Depuis **Classements**, choisir un circuit et une cylindrée puis **Contre-la-montre** pour partir directement en salon privé avec le dernier pilote sélectionné.

Le serveur mesure les passages cumulés en millisecondes depuis « Partez ! ». Seuls les humains authentifiés qui passent la dernière ligne sont enregistrés. Un replacement conserve le chrono. Une déconnexion avant l’arrivée invalide la tentative. Chaque compte a une entrée par piste et cylindrée, avec le meilleur tour de sa course la plus rapide. Les invités peuvent jouer partout et consulter le classement public ; la sauvegarde et le kart or nécessitent un compte sans courriel. Le contrat, les sessions de trois mois calendaires et le rattachement administratif des anciens pseudos sont détaillés dans [COMPTES.md](COMPTES.md).

## Déploiement sur le Pi

La procédure habituelle `outils/deployer_pi.sh` met à jour les packs client et serveur, l’annuaire et le vhost. `salons/installer_pi.sh` vérifie la configuration nginx, la recharge et redémarre le service utilisateur. Le compte du service doit pouvoir écrire dans `~/.local/share/googookart/` et disposer du module Python standard `sqlite3`. Le premier démarrage crée le répertoire puis `speedrun.sqlite3`, hors de `~/googookart/web/` et de la distribution. Pour une sauvegarde à chaud, utiliser l’API de sauvegarde SQLite.

### Mise en ligne du nouveau drift

Sur une copie de la base, la commande suivante affiche les temps recalculés et les tailles des traces.

```sh
python3 outils/convertir_classements.py --essai /chemin/vers/speedrun.sqlite3
```

Pour la mise en ligne du nouveau drift, lancer depuis la racine du dépôt.

```sh
bash outils/deployer_pi.sh --convertir-classements
```

Avec cette option, le script arrête l’annuaire, installe le pack serveur et lance la conversion sur le Pi avant de remettre les salons en ligne. Un déploiement ordinaire omet cette étape. Si la conversion échoue, l’annuaire reste arrêté. La commande exécutée sur le Pi sous le compte `tomda` est la suivante.

```sh
python3 ~/googookart/convertir_classements.py --appliquer ~/.local/share/googookart/speedrun.sqlite3
```

L’outil affiche le chemin de la sauvegarde SQLite complète `speedrun.avant-drift-*.sqlite3`. La transaction enregistre une marque qui rend toute relance sans effet sur les records. Les repères des quatre bots sont figés aux révisions `91c09ff` et `fb07d39`. À 300 et 500 cc, GooGoo utilise le rapport moyen des trois essais avec dérapages du banc d’équilibrage. Empire utilise la moyenne des rapports des bots à cylindrée égale. Les anciennes archives 150 cc gardent leur durée d’origine puisque cette cylindrée a été retirée. Les victoires et les karts médailles acquis sont conservés.

### API et service

L’annuaire écoute sur `127.0.0.1:9099`. À chaque démarrage il génère un secret de 32 octets aléatoires et le transmet dans `GOOGOO_SPEEDRUN` à tous les salons officiels. Les sessions restent en SQLite à travers les redémarrages. Aucune clé serveur à installer dans les clients ni dans nginx.

- `POST /api/salons` accepte `"speedrun": true` en Course. Une place exige un mot de passe et supprime la balade.
- `GET /api/classement?piste=voie_lardon&cylindree=300` renvoie `top` (dix records maximum, ex æquo au même rang) et `personnel` (null en invité, record du compte avec session). Tout paramètre `pseudo` est ignoré. Dates UTC. Les circuits sont `voie_lardon`, `blocus_2`, `googoo`, `hmigo`, `alpinus` et `aleatoire` (Le Grand Tirage). Les cylindrées sont 300 (par défaut), 500 et 1000 cc uniquement.
- `POST /interne/speedrun` reste local, sans route nginx. Godot fournit l’en-tête `Authorization: Bearer …`, une `preuve` de session obligatoire et les champs `piste`, `cylindree`, `pilote` et `passages`. Le pseudo fourni est ignoré. L’annuaire calcule le total et le meilleur tour, puis renvoie aussi le rang obtenu et le booléen `record`.
- La même requête peut joindre `trace`, la course enregistrée par le serveur Godot (base64, format décrit dans `goo-goo-kart/modes/course/trace_course.gd`). Elle contient l’état du kart toutes les trois étapes physiques (20 Hz), soit environ 12 Kio pour 20 s, au plus dix minutes. La trace n’est stockée (table `traces`) que si le temps améliore le record. Un nouveau record sans trace valide efface l’ancienne. Une trace invalide ne fait jamais perdre le record. Cette route interne accepte 640 Kio, les routes publiques restent à 8 Kio.
- `GET /api/trace?piste=googoo&cylindree=1000&pseudo=Camille&historique=0` est public et renvoie le record (`pseudo`, `pilote`, `temps`, `meilleur`, `passages`, `piste`, `cylindree`) avec sa `trace`, ou 404 sans trace. Dans `top`, le booléen `revue` signale les records qui en ont une. Utiliser le pseudo exact et le booléen `historique` de la ligne pour choisir le record du compte (`historique=0`) ou l’archive (`historique=1`). Sans ce paramètre, la requête renvoie 409 en cas d’homonymie. Classements les affiche précédés de ▶ : un clic rejoue la course avec les quatre bots de référence, à la cylindrée du record.

Sans champ `cylindree`, la création d'un salon Course ou Speedrun choisit 300 cc.
L'API refuse les anciennes classes (50, 100, 150, 200 et 250) pour les salons et
les classements, en lecture comme en écriture. Les records déjà sauvegardés pour
ces classes restent dans SQLite mais ne sont plus proposés. Ils ne sont jamais
convertis en records 300 cc, dont l'équilibrage est différent. Les records 500 et
1000 cc restent accessibles. Déployer l'annuaire et les packs ensemble.

## Vérifications locales

Avec les ressources Godot déjà importées, lancer depuis la racine du dépôt les commandes suivantes. Le second test fait parcourir les circuits du catalogue à des karts simulés avec une horloge déterministe et un vrai annuaire HTTP temporaire. Ne pas lancer d'import global dans le dépôt partagé.

```sh
export TMPDIR=/var/tmp
nice -n 10 python3 -m unittest salons.test_lobby salons.test_comptes
nice -n 10 python3 outils/essai_speedrun.py
```

Pour les quatre captures, définir `GGK_CAPTURES` sur un répertoire temporaire existant et lancer le second test sous Xvfb. Cette variante utilise la Voie Lardon et neuf records de démonstration dans la base temporaire.

`nice -n 10 python3 outils/essai_revue_record.py` (fenêtré ou sous Xvfb) fait courir un kart humain, conduit par le bot Or, sur googoo. Le serveur Godot envoie le record et sa trace à un annuaire temporaire. L'essai vérifie ensuite que la revue retrouve les mêmes passages, à une étape près. Il ouvre enfin la revue depuis le vrai menu Classements. Pour une autre piste, `tests/essai_trace_record.gd` se lance seul en headless (voir son en-tête).

## Défis des bots médailles

En Course, activez les quatre fantômes et choisissez **1 000 cc**. En Speedrun, les fantômes sont déjà présents. Pour chaque kart médaille, terminez devant le bot correspondant sur chaque circuit. Le serveur compare les arrivées après avoir traité tous les pilotes du même pas. Une égalité, un abandon humain ou un remplacement du bot pendant la manche ne compte pas.

Le choix du kart affiche la progression du compte connecté et propose les livrées débloquées en solo et en réseau. Le serveur vérifie l’identité par ticket à usage unique et autorise les livrées. Le kart joueur garde ses collisions et reste opaque.

Les résultats du salon indiquent le temps total et le meilleur tour de chacun, y compris les bots. Les concurrents encore en piste à la clôture sont non classés. En Speedrun à plusieurs, le titre indique aussi le rang personnel en ligne. Le top 10 reste accessible depuis Classements et après le contre-la-montre solo.

### Migration et routes

Sauvegarder la base SQLite puis déployer ensemble les packs (avec les ressources TAS), les modules Python de l'annuaire et nginx. Au redémarrage, la migration remplace les anciennes clés et supprime `pseudos_reserves`, y compris sur les bases qui ont déjà des comptes. Ne pas supprimer ni remplacer la base des records.

Un pseudo historique reste disponible à l’inscription si aucun compte ne possède sa clé normalisée. Les anciens records sans propriétaire restent publics sous le libellé « Ancien · ». L’inscription ne transfère aucun record, replay ou victoire. Le premier chrono du compte est enregistré même s’il est plus lent que l’archive. Les index uniques séparent les résultats des homonymes et limitent les victoires à une par compte, piste et médaille.

Après vérification humaine, l’administrateur peut rattacher localement les résultats à un compte existant avec `python3 comptes_admin.py rattacher-existant`. Tout conflit de record ou de victoire annule le rattachement entier. Voir la [procédure dans COMPTES.md](COMPTES.md#rattacher-à-un-compte-déjà-créé).

Les quatre karts médailles se gagnent à 1 000 cc contre les bots correspondants sur tous les circuits de `PISTES`. Une arrivée compte pour les bots du départ effectivement devancés. Un bot remplacé en cours de manche et un ex æquo ne comptent pas. Lors de la migration, les comptes Or complets sur les cinq circuits historiques reçoivent le déblocage permanent dans `karts_medailles`.

- `GET /api/or` nécessite une session. Avec `?medailles=1`, la réponse inclut la progression `{circuits,total,debloque}` pour les quatre médailles.
- `POST /interne/speedrun` reçoit les victoires avec `{"victoires":["argent","or"],"preuve":"…","piste":"googoo","cylindree":1000}`. L’annuaire revérifie la session à chaque sauvegarde et signale les nouveaux déblocages.
- Sans annuaire, le défi ne peut pas être enregistré et l'inscription conserve le kart standard.

Le test `TMPDIR=/var/tmp nice -n 10 python3 outils/essai_speedrun.py --or` simule les sept courses sur une base temporaire, puis compare les temps et les peintures reçus par deux clients WebSocket indépendants. Ajouter `GGK_CAPTURES` et lancer sous Xvfb pour les captures de démonstration.
