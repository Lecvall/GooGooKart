# Comptes facultatifs — validation locale, 15 décembre 2026

Le client propose connexion, inscription sans mail et déconnexion depuis l'accueil et les classements. Jouer en invité reste immédiat ; l'accueil et le choix du pilote précisent que les chronos Speedrun et la progression Bot or ne sont pas sauvegardés. Les parties solo locales signalent également leur absence de sauvegarde, même connecté.

Le pseudo du compte est verrouillé et seul le serveur désigne les résultats personnels. Le classement reste public sans Bearer ; aucun pseudo local n'est envoyé pour retrouver une identité. La déconnexion et l'expiration rétablissent « Pilote », retirent la peinture or et effacent la session native. Les repères et ajouts locaux Bot or préexistants sont conservés.

## Contrat final et stockage

Le contrat initial mémoire/24 h a été remplacé pendant l'intégration par celui des trois mois calendaires. `Compte` expose `pseudo`, `connecte()`, `ticket()`, `attendre_restauration()` et `jouer_hors_ligne()`. L'échéance Unix `expiration` provient du serveur ; le client ne calcule pas une durée arbitraire de trois mois. Une session potentielle non vérifiée n'est jamais transformée silencieusement en invité : l'interface expose la restauration, le nouvel essai et le choix hors ligne sans sauvegarde.

Sur Web même origine, les requêtes de compte portent `X-GGK-Web: 1` et le navigateur utilise le cookie HttpOnly du serveur. Aucun jeton Web n'est conservé par le code Godot ou dans localStorage. Un marqueur non secret « déconnexion demandée » empêche la restauration d'un cookie après une déconnexion effectuée sans réseau ; le client retente la révocation au prochain chargement.

En natif, le jeton et l'échéance sont stockés sous `user://sessions/<empreinte-origine>.json`, sans mot de passe. Sous Linux, le dossier est créé en 0700 avant l'écriture et le fichier en 0600. Aucune commande externe ne reçoit de secret. Le trousseau système n'est pas disponible dans cet environnement (`secret-tool` absent) : le fichier privé est le repli retenu. Le stockage est effacé après déconnexion ou 401, conservé après une panne réseau et isolé par origine.

Les secrets sont limités à `https://googookart.davidtom.ovh/api` exactement, avec loopback HTTP/HTTPS autorisé pour les tests. Les redirections sont désactivées en natif et refusées par `fetch` avec `redirect: 'error'` sur Web, avant tout renvoi du corps. Aucun secret n'est ajouté aux URL, journaux de diagnostic, préférences de pilote ou données de réplication.

## Vérifications

- `python3 outils/essai_compte_ui.py --captures captures/compte` : 8 processus Godot successifs, 95 contrôles au total, aucune erreur. Inscription, erreurs françaises, pseudo verrouillé, ticket, expiration 401, panne 503, redémarrage natif, stockage 0700/0600, conservation hors ligne et révocation sont vérifiés.
- Navigation commune : 198 contrôles, aucune erreur. Clavier, Tab, stick et boutons A/B, retour aux pages et focus après fermeture.
- Classements : 19 778 contrôles, aucune erreur, dont géométrie à 1152×648, 800×600 et 640×360 et véritable création du raccourci privé.
- Régression Bot or : 38 cas, 102 060 contrôles, aucune erreur ; dix humains préservés, ex æquo et références des cinq circuits.
- Captures natives des formulaires à 1152×648, 640×360 et 390×844, avec défilement jusqu'au choix invité et champs de 48 pixels de haut.
- Véritable export Web Godot 4.7.2 construit dans une copie temporaire du projet, puis exécuté dans le navigateur Orca sur une API HTTP locale. Connexion réelle au formulaire, rechargement avec restauration par cookie, panne de restauration, déconnexion pendant panne, reprise de révocation et refus d'une redirection HTTP 307 vérifiés. Le diagnostic local constate zéro Bearer Web, zéro requête de compte sans en-tête, zéro redirection suivie ; `document.cookie` est vide et aucune donnée de session n'est lisible dans localStorage.

Les journaux et captures de ce dossier documentent les résultats ; toutes les identités et tous les secrets d'essai sont fictifs. L'export est reproductible avec `python3 -u outils/essai_compte_web.py`.

## Limites

Aucun déploiement, accès aux comptes officiels, commit, push ni import du dépôt partagé n'a été effectué. Les cinq fichiers `.import` déjà modifiés ont été préservés. Les erreurs réseau sont simulées localement ; la production HTTPS et son paramétrage cookie sont à valider côté serveur. Les trois mois calendaires sont calculés par le serveur et non exercés pendant trois mois réels. Windows/macOS, les trousseaux système et le clavier virtuel sur appareil iOS/Android physique restent non validés ; l'interface adapte sa hauteur au clavier annoncé par Godot et gère le retour système.

Le lot suivant sur les trois fantômes possède son propre rapport et ses propres captures ; les résultats ci-dessus correspondent à la validation des comptes avant ce lot.
