# Studio de sons GooGooKart

## Depuis un téléphone

Ouvre [le studio en HTTPS](https://googookart.davidtom.ovh/studio/) dans Safari ou Chrome et saisis les identifiants du studio. Seules les prises validées avec **Enregistrer et suivant** sont envoyées au Pi. Le dossier est partagé entre les utilisateurs autorisés, avec un quota de 512 Mio.

**Tout télécharger (zip)** récupère tout le dossier. Depuis la racine du dépôt sur le PC, `outils/studio-sons/recuperer.sh` copie les sons via Tailscale et SSH dans `goo-goo-kart/sons/enregistrements/`. Il conserve les fichiers locaux du même nom et les originaux du Pi. Les exports publics du jeu excluent ce répertoire de travail.

## Depuis le PC en local

À la racine du dépôt, lance `python3 outils/studio-sons/studio.py`.
Le studio ouvre [localhost:8765](http://localhost:8765) dans ton navigateur.
Python 3 et un Firefox ou Chromium récent suffisent. Arrête le serveur avec Ctrl+C.

1. Clique sur **Autoriser le micro**, puis accepte la demande du navigateur. Le vumètre réagit sans enregistrer et le compteur reste à zéro. Tu peux changer d’entrée dans **Micro actif**.
2. Appuie sur **Espace** pour démarrer, puis à nouveau pour arrêter (2 minutes maximum).
3. La prise se joue automatiquement. Tape son nom puis **Entrée** pour la sauvegarder. **Espace** lance la suivante. **Échap** jette la prise en cours.
4. Le rognage des silences et la normalisation sont activés par défaut. Tu peux les modifier avant de sauvegarder pour réécouter le résultat.

Le micro reste ouvert entre les prises. **Couper le micro** ou fermer la page libère l’entrée. Pour démarrer directement une prise, tu peux aussi appuyer sur **Espace** dès l’ouverture.

Le navigateur produit un WAV PCM mono 16 bits à 48 kHz, directement importable dans Godot.
Le serveur crée `goo-goo-kart/sons/enregistrements/` au besoin. Les doublons prennent un suffixe (`-2`, `-3`…). Limite par fichier de 16 Mio.

**Session** montre les prises depuis l’ouverture de la page. **Dossier** liste les WAV et OGG du dossier choisi. Le crayon renomme le fichier sur disque et la corbeille le supprime après confirmation. Pense aux références dans Godot si tu as déjà utilisé un son.

Pour changer de destination, ajoute `--dossier ~/MesSons` à la commande. L’option `--sans-navigateur` désactive l’ouverture automatique.

## Si le vumètre reste immobile

- Utilise [localhost:8765](http://localhost:8765). À gauche de l’adresse, efface le blocage du micro dans Firefox ou autorise le microphone dans les paramètres du site dans Chromium. Recharge puis réessaie.
- Vérifie l’entrée et son niveau dans **Paramètres → Son**. Sous PipeWire, `wpctl status` indique la source sélectionnée. Choisis l’entrée analogique pour le micro intégré, évite « Monitor of… » qui capte la sortie du PC. Si le vumètre reste dans le rouge, baisse le niveau d’entrée.
- Avec Firefox Snap, vérifie `snap connections firefox`. Seulement si la prise `audio-record` est déconnectée (colonne Slot à `-`), la commande est `sudo snap connect firefox:audio-record`. Avec Chromium Snap, utilise `snap connections chromium` puis, uniquement si nécessaire, `sudo snap connect chromium:audio-record`.

## Déploiement

`TMPDIR=/var/tmp outils/deployer_pi.sh` installe aussi le service utilisateur `studio-sons.service` sur le Pi. Le vhost exige le fichier `/etc/nginx/.htpasswd-googookart-studio` (root:www-data, 0640). Pour changer le mot de passe sur le Pi, utiliser `sudo htpasswd -B /etc/nginx/.htpasswd-googookart-studio tom`. Les prises sont dans `~/.local/share/googookart/enregistrements/`, hors du code déployé.
