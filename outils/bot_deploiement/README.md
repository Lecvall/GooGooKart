# Déploiement de GooGooKart avec GoogooBot

Sur le serveur Discord GooGooKart (`1583138767114477570`), Lecval utilise `/deploy` pour voir les deux commits, les auteurs des changements et le nombre de joueurs connectés. La confirmation expire au bout de deux minutes. Si `main` avance, le bot présente le nouveau commit et demande de le confirmer. `/rollback` restaure la version précédente après confirmation. Tous les membres peuvent consulter `/version`.

GitHub Actions construit le jeu, puis le Pi télécharge l’artefact et vérifie les empreintes. Le service utilisateur du Pi se connecte à Discord et à GitHub en sortie. Il vérifie le salon officiel via l’API locale sur le port 9099. L’artefact GitHub reste disponible trois jours.

## Obtenir les identifiants

**Discord.** Dans le portail développeur, ouvrez l’application existante GoogooBot (`1583139348566507772`). Dans **Bot**, récupérez un jeton et laissez les trois intents privilégiés désactivés. Si l’application doit être réinstallée sur le serveur, utilisez une installation serveur avec les portées `bot` et `applications.commands`. Dans le salon prévu pour les commandes, donnez à GoogooBot les permissions de voir le salon, d’envoyer des messages, de joindre des fichiers et de lire l’historique. Autorisez les commandes d’application dans ce salon. Le bot enregistre lui-même les trois commandes pour ce serveur au démarrage.

**GitHub.** Le propriétaire du dépôt, sur le compte GitHub **Lecvall**, doit créer une application GitHub et l’installer sur **GooGooKart**. Un PAT à granularité fine créé par un collaborateur externe ne peut pas cibler le dépôt d’un autre compte personnel. Un PAT classique bénéficierait d’une portée plus large. Le bot utilise un jeton d’installation d’application GitHub valable une heure, renouvelé automatiquement sur le Pi. [Limites des PAT](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens#fine-grained-personal-access-tokens), [jetons d’installation](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-an-installation-access-token-for-a-github-app).

1. Depuis le compte Lecvall, ouvrez **Settings > Developer settings > GitHub Apps > New GitHub App**. Donnez-lui un nom distinct et indiquez le dépôt comme URL d’accueil. Décochez l’option **Active** du webhook. Sous **Where can this GitHub App be installed?**, sélectionnez **Only on this account**. [Création d’une application GitHub](https://docs.github.com/en/apps/creating-github-apps/registering-a-github-app/registering-a-github-app).
2. Sous **Repository permissions**, réglez **Actions** sur **Read and write** et **Contents** sur **Read-only**. GitHub ajoute **Metadata** en lecture. Laissez les autres permissions désactivées. GitHub exige **Actions: write** pour déclencher un workflow et inclut dans cette permission d’autres opérations sur Actions. [Déclenchement manuel](https://docs.github.com/en/rest/actions/workflows#create-a-workflow-dispatch-event), [téléchargement d’un artefact](https://docs.github.com/en/rest/actions/artifacts#download-an-artifact).
3. Dans les paramètres de l’application, notez le **Client ID** affiché dans **General**, puis utilisez **Private keys > Generate a private key**. Transférez le fichier PEM dans le dossier privé du Pi et nommez-le `github.pem`. [Gestion des clés privées](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/managing-private-keys-for-github-apps).
4. Dans **Install App**, installez l’application sur le compte Lecvall et choisissez **Only select repositories > GooGooKart**. Ouvrez ensuite **Settings > Applications > Installed GitHub Apps > Configure** pour cette application. Notez le nombre à la fin de l’adresse `/settings/installations/…`. C’est l’identifiant d’installation. L’installation couvre le dépôt public ou privé. [Installation et sélection des dépôts](https://docs.github.com/en/apps/using-github-apps/installing-your-own-github-app).

## Installer sur le Pi

Utilisez le compte qui exécute déjà `googookart.service`. Il faut Python 3.11 avec `venv`, OpenSSL, les services utilisateur systemd, le linger et les espaces de noms utilisateur non privilégiés pour le durcissement de l’unité. Depuis une copie relue du dépôt, une fois `construire.yml` présent sur `main` et GitHub Actions activé, préparez les répertoires et installez les fichiers locaux.

```bash
bot_dir="$HOME/.local/lib/googookart-bot"
conf_dir="$HOME/.config/googookart-bot"
install -d -m 700 "$bot_dir" "$conf_dir" "$HOME/.local/share/googookart-bot"
install -m 600 outils/bot_deploiement/{artefact,bot,configuration,gestion,github,installation}.py "$bot_dir/"
install -m 600 outils/bot_deploiement/requirements.txt "$bot_dir/"
python3.11 -m venv "$bot_dir/.venv"
"$bot_dir/.venv/bin/python" -m pip install -r "$bot_dir/requirements.txt"
install -Dm644 outils/bot_deploiement/googookart-bot.service "$HOME/.config/systemd/user/googookart-bot.service"
```

Créez `~/.config/googookart-bot/autorises.toml` avec le compte initial. Ce fichier doit appartenir au compte du Pi et être en mode `600`.

```toml
comptes = [489384997581488128]
```

Créez `~/.config/googookart-bot/secrets.toml` avec ce format et renseignez les valeurs dans un éditeur sur le Pi. `github_cle` contient le nom du PEM placé dans le même dossier. Le jeton GitHub éphémère reste en mémoire.

```toml
discord = ""
github_client_id = ""
github_installation_id = ""
github_cle = ""
```

```bash
chmod 600 "$conf_dir/"{autorises.toml,secrets.toml,github.pem}
```

Déclarez la version réellement en ligne avec son commit Git complet et la version réseau correspondante. Le même arbre source permet de recalculer la version réseau avec la commande ci-dessous, à exécuter sur une copie de travail du commit à déclarer.

```bash
python3 -c 'from outils.generer_version import calculer; print(calculer())'
```

Sur le Pi, avec la date et l’auteur du déploiement d’origine, exécutez les commandes suivantes. Le bot vérifie la version réseau annoncée par le salon officiel et enregistre les empreintes des fichiers présents. Le premier déploiement réussi par le bot crée la première version disponible pour `/rollback`.

```bash
"$bot_dir/.venv/bin/python" -B "$bot_dir/bot.py" initialiser \
  --commit SHA_GIT_COMPLET --build VERSION_RESEAU \
  --auteur "Nom du déployeur" --date "2026-12-17T18:00:00+01:00"
systemctl --user daemon-reload
systemctl --user enable --now googookart-bot.service
loginctl show-user "$USER" -p Linger
```

Si le démarrage échoue avec « Permission denied », vérifiez les droits de `/var/tmp`. Quand ce dossier est réservé à root, `PrivateTmp` échoue. Donnez au bot un `/tmp` privé en mémoire dans `~/.config/systemd/user/googookart-bot.service.d/tmp.conf`, puis rechargez systemd.

```ini
[Service]
PrivateTmp=no
TemporaryFileSystem=/tmp
```

Vérifiez `/version`, puis testez `/deploy` avec une personne autorisée et avec une autre personne. Une session locale avec `Linger=yes` permet au bot de démarrer au boot et de rester actif après déconnexion.

## Comptes, clés et mises à jour

- Pour ajouter ou retirer une personne, modifiez la liste d’identifiants dans `autorises.toml`, puis redémarrez `googookart-bot.service`. Une liste vide désactive les opérations d’écriture. Les refus et les tentatives de confirmation par un autre compte sont journalisés.
- Pour changer le jeton Discord, régénérez-le dans la section **Bot** du portail développeur, remplacez la valeur `discord`, puis redémarrez le service. Pour faire tourner la clé GitHub, générez un second PEM, mettez-le en place en mode `600`, redémarrez le bot et supprimez l’ancienne clé dans GitHub après vérification.
- `outils/deployer_pi.sh`, lancé depuis le PC, met le bot en pause, installe, puis lui copie son code et lui déclare la version installée avant de le relancer. Il refuse de démarrer si des joueurs sont connectés, sauf avec `--forcer`. Cette déclaration remet à zéro le retour arrière du bot. Pour mettre à jour le bot sans déployer le jeu, attendez la fin d'une opération, arrêtez le bot, réinstallez les fichiers locaux relus et relancez-le.
- Un changement entre les deux versions de `googookart.nginx`, `googookart.service` ou `installer_pi.sh` déclenche un refus. Le propriétaire peut revoir ces fichiers, appliquer le déploiement depuis le PC et déclarer la version installée. Les changements du studio de sons sont signalés dans l’aperçu. Le studio continue d’être déployé depuis le PC.

## Journaux et récupération

```bash
systemctl --user status googookart-bot.service googookart.service
journalctl --user -u googookart-bot.service -n 100 --no-pager
journalctl --user -u googookart-bot.service -u googookart.service -f
```

En cas d’échec de construction, ouvrez le lien du message Discord et lisez les étapes du workflow. Pour un refus GitHub, vérifiez l’installation de l’application sur le dépôt, ses permissions et la présence du workflow sur `main`. Pour un échec au démarrage de l’unité, vérifiez les permissions des fichiers privés et l’état des espaces de noms utilisateur sur le Pi.

Le dossier privé `~/.local/share/googookart-bot/` contient le journal de l’installation et la sauvegarde des fichiers avec `speedrun.sqlite3`. La sauvegarde SQLite utilise l’API de sauvegarde avec le service arrêté. Le bot conserve la sauvegarde associée à la version précédente et celle de la dernière tentative restaurée. Un redémarrage du bot reprend le suivi d’une construction GitHub connue ou restaure une installation locale interrompue. Si le bot a redémarré avant d’enregistrer le numéro de construction, consultez la liste Actions du dépôt avant de relancer `/deploy`.

Quand le contrôle du salon officiel échoue, l’installateur remet les fichiers précédents et conserve la base active. Si le schéma SQLite a changé, le service reste arrêté après restauration des fichiers. Le propriétaire doit examiner les deux bases avant de décider comment rendre les données compatibles. Un `/rollback` manuel refuse aussi un schéma différent de celui de la version cible. Ne remplacez pas la base active par sa copie sans évaluer les écritures à conserver.

Pour réessayer la restauration après correction du problème, arrêtez le bot et lancez la reprise locale. Les journaux indiquent le dossier de sauvegarde en cas d’intervention nécessaire.

```bash
systemctl --user stop googookart-bot.service
"$HOME/.local/lib/googookart-bot/.venv/bin/python" -B \
  "$HOME/.local/lib/googookart-bot/bot.py" reprendre
systemctl --user start googookart-bot.service
```

## Risques restants

- Une personne qui peut écrire dans le dépôt peut proposer ou pousser du code selon les règles de branche, et peut disposer du droit de déclencher des Actions. Une construction seule ne déclenche aucune installation. Si du code malveillant arrive sur `main` et que Lecval déploie ce commit, les empreintes valident son intégrité. Le service du jeu exécute les modules Python installés et charge le pack Godot sous le compte actuel du Pi. Du code malveillant pourrait agir avec les droits de ce compte, y compris sur la base et les identifiants du bot. La revue et la protection de `main` réduisent ce risque.
- Une personne contrôlant le compte Discord de Lecval peut confirmer un déploiement de la tête de `main` ou un retour arrière. Elle peut provoquer des redémarrages et interrompre les parties. Avec ce seul accès, elle dépend du contenu déjà disponible via GitHub et des permissions du bot. Retirer l’identifiant de la liste d’autorisation et redémarrer le bot révoque cet accès.
