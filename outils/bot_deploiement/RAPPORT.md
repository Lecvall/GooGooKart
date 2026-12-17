# Rapport de livraison

## Fonctionnement

Sur le serveur GooGooKart, `/deploy` affiche les commits et leurs auteurs, ainsi que le nombre de joueurs. Lecval confirme dans les deux minutes. Le bot redemande une confirmation si `main` change. GitHub Actions construit le commit et le Pi télécharge l’artefact, vérifie ses fichiers, sauvegarde le jeu et SQLite, puis contrôle le salon officiel. Le suivi se fait dans un seul message. `/rollback` restaure la version précédente et `/version` affiche la dernière mise en ligne. En cas de redémarrage, le bot reprend le suivi d’une construction connue ou restaure la version locale précédente.

## Livrables

- `.github/workflows/construire.yml` et `outils/construire_jeu.sh` contiennent la construction manuelle, les caches et les exports partagés avec le déploiement depuis le PC.
- `outils/bot_deploiement/` contient le bot, l’installateur local, l’unité systemd utilisateur, les dépendances épinglées, les tests et le [guide de mise en service](README.md).
- Le jeton d’installation GitHub est renouvelé par le Pi avec la clé d’une application limitée au dépôt. Le fichier privé contient cette clé par référence et le jeton Discord. Les fichiers système modifiés bloquent le déploiement. Les changements du studio de sons sont signalés.

## Vérifications

- **22 tests hors réseau réussis** sous Python 3.11.15. Ils couvrent les autorisations, l’expiration, la concurrence, les changements de commit, l’archive, l’ordre de publication, la santé, SQLite, le retour arrière et la reprise.
- La suite existante de `salons` compte **39 tests réussis et 4 ignorés**. `actionlint` 1.7.11, `bash -n` et la vérification statique de l’unité systemd avec les chemins locaux ont réussi.
- Les archives Godot 4.7.2 ont passé le contrôle SHA-512. Les trois exports et Brotli ont produit un manifeste de **30 fichiers** pour `c954af7ce33921836beba93eafd4087939be51c1` et la version réseau `b3b601403ed5fee70c6f`. L’installateur a relu et vérifié le ZIP réel. Le premier import Godot a signalé des ressources de police encore en cours d’importation. Les exports et le second passage ont abouti.

## Mise en service et risques

Après relecture, intégrer le workflow sur `main`, installer l’application GitHub sur le seul dépôt GooGooKart, renseigner les identifiants privés sur le Pi, déclarer la version effectivement en ligne puis activer le service utilisateur. Le Pi, Discord et le déclenchement GitHub restent à valider en conditions réelles.

Une personne ayant un droit d’écriture dans le dépôt peut proposer du code malveillant. Si ce code arrive sur `main` et que Lecval déploie le commit, il peut s’exécuter avec les droits du compte du jeu, qui a aussi accès aux données et secrets du Pi. Une personne contrôlant le compte Discord de Lecval peut déployer la tête de `main`, restaurer la version précédente et interrompre les parties. Un schéma SQLite modifié peut demander une intervention du propriétaire avant de relancer la version précédente.
