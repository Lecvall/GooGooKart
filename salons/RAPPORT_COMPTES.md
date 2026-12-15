# Livraison backend comptes — 15 décembre 2026

Périmètre modifié : `salons/` et `outils/deployer_pi.sh` uniquement. Aucun déploiement,
commit, push ou import Godot. Les cinq imports et les changements du classement
Bot or présents dans le dépôt partagé n'ont pas été modifiés par ce travail.

## Résultat

- Contrat public et privé JSON implémenté, identité issue de la preuve et jamais du
  pseudo déclaré, session revérifiée dans la transaction de sauvegarde.
- SQLite WAL avec clés étrangères, transactions, permissions privées et migration
  additive conservant les anciennes données publiques sans propriété automatique.
- Pseudos historiques réservés avec NFC/casefold ; rattachement local après vérification
  humaine avec saisie masquée du mot de passe, sans secret en argv.
- Scrypt salé et borné en mémoire/concurrence, limites de tentatives, corps et threads.
- Sessions et preuves persistantes sous empreinte, trois mois calendaires UTC,
  expiration Unix, aucune révocation par nouvelle connexion ou quota de preuves.
- Cookie Web sécurisé HttpOnly, contrôles d'origine, Bearer natif, révocation immédiate.
- nginx : HTTPS attesté uniquement par le tunnel loopback, IP remplacée côté proxy,
  routes internes inaccessibles, quotas et erreurs JSON ; HSTS activé.
- Rsync : `bot-or/` et `club-alpinus-bot-or-1000cc-afadbe9.mp4` préservés.

## Preuves locales

32 tests réussis au total :

1. `python3 -m unittest salons.test_lobby salons.test_comptes salons.test_nginx`,
   avec `NGINX_TEST_BINARY` et `NGINX_TEST_BROTLI_MODULE` définis : **31 tests OK**,
   20,809 secondes. nginx 1.24.0 et son module Brotli ont été extraits de paquets
   Ubuntu dans `/tmp`, sans installation système. Le vrai vhost est chargé en ne
   changeant que les ports et chemins de test.
2. `GGK_BROWSER_TESTS=1 python3 -m unittest salons.test_compte_navigateur` :
   **1 test OK**, 1,158 seconde. Chromium réel, rechargement et GET sans Origin,
   cookie inaccessible à JavaScript, reprise et effacement à la déconnexion.
3. `bash -n outils/deployer_pi.sh salons/installer_pi.sh` et `git diff --check -- salons outils/deployer_pi.sh` : OK.

Les essais couvrent un schéma historique réel, le refus de récupération par pseudo,
l'absence de progression héritée, le rattachement administratif, la révocation des
tickets et preuves, la limite exacte de trois mois (dont année bissextile), une
réouverture de la base, dix nouvelles connexions sans révocation de la première,
plus de 32 tickets consommés, huit échanges simultanés d'un ticket, les limites
scrypt/IP/pseudo, le protocole malformé, la saturation HTTP et une synchronisation
rsync réelle dans un dossier temporaire.

## Limites de vérification

Les tests navigateur interceptent entièrement l'origine officielle vers le backend
local : aucun accès au site publié et aucun export Web du jeu chargé. Les essais
Godot et la validation de la persistance native appartiennent aux autres agents.
La durée et la persistance natives ont été alignées en documentation sur la nouvelle
demande : fichier privé de session, sans mot de passe, avec permissions dépendant
de l'OS. Le stockage natif n'est pas chiffré contre les processus du même utilisateur.

Le secret interne change au redémarrage du service, tandis que les sessions survivent.
Le déploiement doit donc livrer ensemble les packs serveur/client, Python et nginx.
Les commandes de vérification sont reproduites dans [COMPTES.md](COMPTES.md).
