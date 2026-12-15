# Comptes sans courriel

Un invité peut jouer partout. Un compte est nécessaire pour enregistrer un Speedrun,
une victoire Bot or et équiper le kart or sur les serveurs officiels. Le classement
reste public. Aucun courriel n'est demandé. Sans vérification humaine indépendante,
un mot de passe perdu ne peut pas être récupéré automatiquement.

## Contrat HTTP

Origine officielle : `https://googookart.davidtom.ovh`. Corps POST et réponses JSON.
Tout refus applicatif renvoie `{"erreur":"message français"}` et un statut adapté :
400 (entrée), 401 (identité), 403 (accès interne/origine), 404, 405, 409 (pseudo réservé),
413, 415, 429 (quota temporaire) ou 503 (SQLite indisponible).

| Route | Entrée | Succès HTTP 200 |
| --- | --- | --- |
| POST `/api/compte/inscription` | `{pseudo,mot_de_passe}` | `{pseudo,jeton,expiration}` |
| POST `/api/compte/connexion` | `{pseudo,mot_de_passe}` | `{pseudo,jeton,expiration}` |
| GET `/api/compte/moi` | Session | `{pseudo,expiration}` |
| POST `/api/compte/deconnexion` | Session, `{}` | `{}` |
| POST `/api/compte/ticket` | Session, `{}` | `{ticket}` |
| GET `/api/or` | Session | `{circuits,total,debloque}` |
| GET `/api/classement?piste=...&cylindree=...` | Session facultative | `{top,personnel}` |

Le pseudo, après retrait des espaces de bord, compte 3 à 24 caractères imprimables.
L'unicité et la réservation utilisent NFC et `casefold()` ; l'affichage garde la casse.
Le mot de passe compte 12 à 128 caractères, sans retrait d'espaces. Les champs
additionnels sont refusés à l'inscription et la connexion. Les paramètres `pseudo`
du classement et de la progression sont ignorés. Sans session, `personnel` vaut null.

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

La migration ajoute `compte_id` aux records et victoires sans modifier temps, dates,
passages, pseudos ni cylindrées. Les anciennes lignes gardent `compte_id = NULL` :
elles restent publiques et ne donnent aucun record personnel ou kart or à un nouveau
compte. Les pseudos historiques et leurs variantes de casse/NFC/espaces sont réservés
durablement. Aucun pseudo déclaré sur Internet ne permet de les rattacher.

L'administrateur doit vérifier l'identité par des éléments humains indépendants du
simple pseudo (échanges préexistants, preuves contextualisées). En cas de doute,
laisser les lignes réservées. Après sauvegarde, sur le Pi sous l'utilisateur du service :

```sh
cd ~/googookart
python3 comptes_admin.py rattacher
```

L'outil demande le pseudo historique **exact**, puis deux saisies masquées du nouveau
mot de passe. Il crée localement un compte de même pseudo et rattache uniquement les
lignes de ce pseudo exact, dans une transaction. Il n'ouvre aucune session de jeu et
refuse un compte existant, un pseudo absent ou un rattachement répété. Transmettre
le nouveau mot de passe au propriétaire par un canal privé approprié. Aucun secret
ne doit être placé en argv, dans l'historique du shell ou dans un ticket.

Un historique de moins de trois caractères, de plus de 24 caractères, avec espaces
de bord, ou plusieurs personnes partageant anciennement un pseudo exige une décision
et une migration locale explicites de l'administrateur. L'outil refuse les cas hors
contrat ; il ne fusionne ni variantes de casse ni identités automatiquement.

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
Il teste le transport du compte ; il ne charge pas un export Web du jeu.

Le déploiement transporte les modules Python, l'outil local et cette documentation,
puis les packs et nginx ensemble. Les deux rsync web excluent `bot-or/` et
`club-alpinus-bot-or-1000cc-afadbe9.mp4` ; `--delete` les préserve. Ne pas ajouter
`--delete-excluded`. Aucun déploiement n'a été exécuté pour cette modification.
