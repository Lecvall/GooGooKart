# Comptes sans courriel

Un invité peut jouer partout. Un compte est nécessaire pour enregistrer un Speedrun,
une victoire Bot or et équiper le kart or sur les serveurs officiels. Le classement
reste public. Aucun courriel n'est demandé. Sans vérification humaine indépendante,
un mot de passe perdu ne peut pas être récupéré automatiquement.

## Contrat HTTP

Origine officielle : `https://googookart.davidtom.ovh`. Corps POST et réponses JSON.
Tout refus applicatif renvoie `{"erreur":"message français"}` et un statut adapté :
400 (entrée), 401 (identité), 403 (accès interne/origine), 404, 405, 409 (compte déjà pris ou trace ambiguë),
413, 415, 429 (quota temporaire) ou 503 (SQLite indisponible).

| Route | Entrée | Succès HTTP 200 |
| --- | --- | --- |
| POST `/api/compte/inscription` | `{pseudo,mot_de_passe}` | `{pseudo,jeton,expiration}` |
| POST `/api/compte/connexion` | `{pseudo,mot_de_passe}` | `{pseudo,jeton,expiration}` |
| GET `/api/compte/moi` | Session | `{pseudo,expiration}` |
| POST `/api/compte/deconnexion` | Session, `{}` | `{}` |
| POST `/api/compte/ticket` | Session, `{}` | `{ticket}` |
| GET `/api/or` | Session | `{circuits,total,debloque}` |
| GET `/api/or?medailles=1` | Session | Progression des quatre médailles |
| GET `/api/classement?piste=...&cylindree=...` | Session facultative | `{top,personnel}` |
| GET `/api/trace?piste=...&cylindree=...&pseudo=...&historique=1` | Public | Record et trace base64 |

Le pseudo, après retrait des espaces de bord, compte 3 à 24 caractères imprimables.
Seuls les comptes imposent l’unicité du pseudo. Après retrait des espaces de bord,
le serveur applique NFC puis `casefold()` pour la clé unique `comptes.cle`. Le pseudo
affiché garde sa casse. La vérification et la création ont lieu sous `BEGIN IMMEDIATE`.
Un pseudo présent uniquement dans les anciens résultats est libre.
Le mot de passe compte 12 à 128 caractères, sans retrait d'espaces. Les champs
additionnels sont refusés à l'inscription et la connexion. Les paramètres `pseudo`
du classement et de la progression sont ignorés. Sans session, `personnel` vaut null.

Chaque entrée de `top` indique si elle est `historique` (sans compte). Le jeu affiche
« Ancien · » devant le pseudo de ces lignes et les exclut du surlignage personnel.
Le pseudo brut reste inchangé dans le JSON. Pour revoir une course, envoyer son
pseudo exact encodé en URL et `historique=1` pour une archive ou `historique=0`
pour un compte. Une trace absente donne 404. Sans ce paramètre, la requête des
anciens clients reste valide si le record est unique et donne 409 en cas d’homonymie.

Une session expire **trois mois calendaires depuis sa création en UTC**. Le jour est
ajusté au dernier jour du mois cible : 31 janvier → 30 avril ; 30 novembre → 28 ou
29 février. `expiration` est un entier Unix en secondes. Ni un redémarrage, ni une
nouvelle connexion, ni le nombre de preuves ne révoquent une session existante.
La déconnexion révoque immédiatement la session utilisée et ses tickets et preuves.
Une requête ne prolonge pas l'expiration ; se reconnecter crée une session indépendante.

Un client natif transmet `Authorization: Bearer <jeton>`. Pour reprendre la session
après fermeture, il conserve exclusivement l'origine, le jeton et l'expiration dans
`user://sessions/<empreinte-origine>.json`, sans mot de passe. Sur Linux et macOS,
le répertoire est privé (700) et le fichier en 600 ; si ces permissions ou l'écriture
échouent, la connexion reste limitée à l'ouverture courante. Sur Windows et les
autres OS, la confidentialité dépend des permissions du profil utilisateur ; le
fichier n'est pas chiffré et ne protège pas contre un autre processus du même compte.
La déconnexion, l'expiration détectée et un refus 401 effacent ce stockage. La reprise
valide systématiquement la session auprès de `/api/compte/moi` avant de l'utiliser.
Aucun secret ne doit être placé en URL, dans les journaux, les préférences générales
ou la réplication des joueurs. Tickets et preuves restent en mémoire uniquement.

### Web officiel

Le Web même origine envoie `X-GGK-Web: 1`. Sur inscription et connexion, le serveur
omet `jeton` du JSON et crée `__Host-ggk` avec `Secure; HttpOnly; SameSite=Strict;
Path=/; Max-Age=...`, sans `Domain`. Le navigateur conserve ce cookie pendant la
session, y compris après sa fermeture. La réponse contient `{pseudo,expiration}`.
Le cookie est accepté uniquement avec `X-GGK-Web: 1` et sans Bearer. Le Bearer reste
prioritaire. Le JavaScript de l'application ne lit jamais ce cookie.

Les POST Web exigent `Origin: https://googookart.davidtom.ovh` ; une origine absente
ou `null` est refusée. `Sec-Fetch-Site`, quand fourni, doit être `same-origin` ou `none`.
Les GET refusent une origine différente ou provenance croisée. Aucune autorisation
CORS n'est publiée et les prévols sont refusés. La déconnexion Web efface le cookie
avec `Max-Age=0`.

## Liaison privée entre Godot et Python

Tous les salons lancés par l'annuaire reçoivent `GOOGOO_SPEEDRUN`. Ce secret reste
dans l'environnement des processus serveur. Ils appellent uniquement le loopback
`http://127.0.0.1:9099` avec `Authorization: Bearer <GOOGOO_SPEEDRUN>` :

| Route interne | Corps | Succès HTTP 200 |
| --- | --- | --- |
| POST `/interne/identite` | `{ticket}` | `{pseudo,preuve,debloque}` |
| POST `/interne/reference` | `{preuve,piste,cylindree}` | `{top,personnel}` |
| POST `/interne/speedrun` | `{preuve,piste,cylindree,pilote,passages}` | `{top,personnel,record,rang}` |
| POST `/interne/speedrun` | `{preuve,victoire_or:true,piste,cylindree:1000}` | `{circuits,total,debloque}` |

Un ticket contient 256 bits aléatoires et expire au bout de 60 secondes. Son échange
est atomique et ne réussit qu'une fois, même en concurrence. Huit tickets peuvent
être en attente sur une session ; leur consommation libère les places. Il n'existe
pas de quota cumulé de preuves. Une preuve opaque est liée à la session, revérifiée
à chaque référence ou sauvegarde. Tout champ `pseudo` fourni par Godot est ignoré.

La vérification de session et l'écriture du résultat partagent une transaction
SQLite `BEGIN IMMEDIATE`, ce qui ordonne aussi la déconnexion face à une sauvegarde.
Une preuve révoquée ou expirée ne peut enregistrer de record ou victoire. Le serveur
Godot garde la preuve privée et refuse le kart or sans identité et progression valides.

## Stockage et limites

Base : `~/.local/share/googookart/speedrun.sqlite3`, hors du web. Répertoire 700,
base 600, service avec `UMask=0077`, core dumps désactivés. SQLite utilise WAL,
clés étrangères, requêtes paramétrées, transactions et attente verrouillée bornée à
cinq secondes. Pour une sauvegarde à chaud, utiliser l'API backup SQLite ; ne copier
que le fichier principal à chaud peut perdre des transactions du WAL.

Mot de passe : scrypt `N=32768, r=8, p=1`, sel aléatoire de 16 octets, sortie de
32 octets. Un sémaphore limite à un seul calcul à la fois (environ 32 Mio), avec
`maxmem=64 Mio`. Les demandes concurrentes au calcul occupé reçoivent 429. Les
pseudos inconnus font le même calcul. Ces paramètres sont fixes pour le schéma initial.

Inscription et connexion partagent une fenêtre d'une minute : 30 tentatives globales,
10 par IP, 5 par pseudo normalisé. Les clés mémoire sont bornées à 4096 et purgées.
Corps limités à 8 Kio, lecture à dix secondes, serveur limité à 32 threads. nginx ajoute
ses limites et fournit une IP validée. Ces quotas temporaires ne suppriment jamais une
session. Sessions, tickets et preuves sont stockés sous empreinte SHA-256 uniquement ;
leurs valeurs brutes ont 256 bits aléatoires. Le nettoyage des lignes expirées est
opportuniste lors des transactions de création/échange réussies.

nginx ne relaie que les routes publiques listées. `/interne` est explicitement bloqué.
TLS est terminé par le tunnel local : ses en-têtes HTTPS et IP ne sont acceptés que
depuis `127.0.0.1` ou `::1`. Toute API sans HTTPS attesté est refusée. Un client direct
ne peut pas rendre ses en-têtes de tunnel fiables. Les journaux d'accès API et les
journaux de requête Python sont désactivés. Ne pas configurer le proxy/tunnel pour
journaliser Authorization, Cookie ou les corps.

## Historique et rattachement après vérification humaine

Au premier démarrage, une transaction remplace les anciennes clés SQLite et retire
`pseudos_reserves`, y compris sur les bases ayant déjà des comptes. Une base neuve
utilise directement le nouveau schéma. Les redémarrages préservent les identifiants
de compte, les sessions, les temps, les passages, les dates, les cylindrées et les
propriétaires existants. Prévoir une sauvegarde et de la place pour la copie des
tables et du WAL. En cas d’échec, la transaction est annulée. Pour revenir à un
ancien serveur, restaurer aussi la sauvegarde correspondante.

Les records sans propriétaire (`compte_id IS NULL`) restent publics. Deux index
uniques partiels distinguent, pour chaque piste et cylindrée, le pseudo historique
exact et l’identifiant du compte. Les victoires suivent le même principe par piste.
La trace suit le record par clé étrangère `traces.record_id`. La migration utilise
l’ancienne clé exacte (piste, cylindrée, pseudo) et isole les éventuelles traces sans
record dans `traces_orphelines`, hors des replays publics. Le compte homonyme commence
sans record, replay ou victoire. Son premier chrono compte même s’il est plus lent
que l’archive. Ensuite seul un temps strictement meilleur remplace son propre record.

### Rattacher à un compte déjà créé

Vérifier indépendamment l’auteur des anciennes performances et le titulaire du
compte actuel, par exemple grâce à des échanges antérieurs et à des preuves
contextualisées. Posséder le pseudo ou le mot de passe actuel ne prouve pas
l’identité historique. Si plusieurs personnes partageaient le pseudo ou en cas de
doute, laisser les archives sans propriétaire. Après sauvegarde SQLite et migration,
exécuter localement sous l’utilisateur du service :

```sh
cd ~/googookart
python3 comptes_admin.py rattacher-existant
```

Saisir le **pseudo historique exact**, espaces compris, puis le **pseudo affiché
exact du compte vérifié**. Les deux doivent avoir la même clé normalisée. L’outil
ne demande ni ne modifie le mot de passe et ne crée aucune session. Il ne traite
que les lignes libres de cette graphie précise et leur donne le pseudo affiché du
compte. Les traces restent liées aux mêmes records. Vérifier ensuite le classement
et la progression avec la session du titulaire. Aucune route HTTP ne permet ce geste.

Si un record du compte existe déjà pour la même piste et cylindrée, ou une victoire
pour la même piste, l’outil indique le premier conflit et annule **toute** l’opération.
Les deux résultats restent intacts. Conserver cette séparation en attendant une
décision humaine documentée sur les données à garder et une intervention locale
spécifique. Aucun écrasement ou choix automatique du meilleur des deux n’est prévu.
Une cible absente, une autre clé ou un rattachement répété sont également refusés.

Si le compte n’existe pas encore, la commande locale `python3 comptes_admin.py rattacher`
reste disponible après les mêmes vérifications. Elle demande le pseudo historique
exact, valide sans espaces de bord, et deux saisies masquées du nouveau mot de passe.
Elle crée le compte et rattache ses résultats en une transaction. Transmettre le
secret par canal privé, sans le placer en argument de commande ni dans un ticket.

## Vérification et déploiement

```sh
python3 -m unittest salons.test_lobby salons.test_comptes
bash -n outils/deployer_pi.sh salons/installer_pi.sh
```

Les tests utilisent une base et un serveur HTTP locaux jetables : anciens schémas,
usurpation refusée, rattachement, scrypt/concurrence, expiration simulée, reprise et
plus de 32 tickets, cookie/CSRF, révocation, classement, victoires, rsync réel temporaire.
Pour tester le vrai vhost avec un nginx et son module Brotli disponibles localement :

```sh
NGINX_TEST_BINARY=/chemin/nginx NGINX_TEST_BROTLI_MODULE=/chemin/ngx_http_brotli_static_module.so python3 -m unittest salons.test_nginx
```

Le module peut être omis si nginx le charge déjà statiquement. Ces essais n'utilisent
que des ports et répertoires temporaires : syntaxe, HTTPS, origine du tunnel, IP,
cookie, erreurs JSON, quota et absence d'accès aux routes internes. Sans binaire
explicitement fourni, ces tests sont ignorés.

```sh
GGK_BROWSER_TESTS=1 python3 -m unittest salons.test_compte_navigateur
```

Ce dernier essai nécessite Playwright et Chromium déjà disponibles. Toutes les URL
de l'origine officielle sont interceptées vers le backend HTTP local, sans requête
au site publié. Il vérifie le cookie Secure/HttpOnly, un véritable rechargement, le
GET même origine sans `Origin`, la reprise de la jarre de cookies et la déconnexion.
Il inscrit un pseudo déjà classé sur la base temporaire et teste le transport du
compte, sans charger d’export Web du jeu.

Le déploiement transporte les modules Python, l'outil local et cette documentation,
puis les packs et nginx ensemble. Les deux rsync web excluent `bot-or/` et
`club-alpinus-bot-or-1000cc-afadbe9.mp4` ; `--delete` les préserve. Ne pas ajouter
`--delete-excluded`. Aucun déploiement n'a été exécuté pour cette modification.
