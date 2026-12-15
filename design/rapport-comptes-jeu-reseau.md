# Jeu réseau et sauvegardes avec compte facultatif

Validation locale sur Godot 4.7.2, le 15 décembre 2026. Aucune commande de déploiement, import global, commit ou push exécutée. Les cinq fichiers `.import` préexistants et les changements de classement Bot or sont préservés.

## Comportement livré

- `ui/menu.gd` attend la restauration du compte avant de choisir invité ou connecté sur le serveur officiel, puis appelle `await Compte.ticket()`. La confiance est limitée à l'URL exacte `wss://googookart.davidtom.ovh/ws` et ses chemins de port numériques ; autres domaines, HTTP/WS, identifiants dans l'URL, paramètres et chemins détournés sont exclus. Un échec de restauration ou de ticket donne un message explicite et ne déclasse pas silencieusement une tentative connectée en invité. Le solo et les autres serveurs ne demandent aucun ticket.
- Le RPC `Partie.inscrire` accepte un cinquième argument facultatif `ticket`, après `pseudo`, `pilote`, `secret` et `kart_or`. Le serveur échange ce ticket avec `/interne/identite`, utilise le pseudo canonique et garde l'identité dans `Partie.identites`, exclusivement sur le serveur. Un ticket fourni mais invalide est refusé avec un message clair ; une inscription sans ticket reste jouable.
- Le kart or dépend de `debloque` fourni par l'identité serveur, jamais du pseudo demandé. Une demande `arene_prete` prématurée ne contourne pas l'échange en cours. Les identités et inscriptions en attente sont supprimées au départ du pair et les réponses HTTP tardives sont ignorées.
- Les références personnelles passent par `POST /interne/reference` avec `preuve`. Les records Speedrun et victoires Bot or passent par `POST /interne/speedrun` avec `preuve`, sans pseudo déclaré. L'annuaire revérifie la session lors de chaque appel.
- Aucune preuve n'entre dans les données de kart, pilotes de course, classement public, bilan ou RPC. Les requêtes internes restent sur loopback, sans redirection ; leur Bearer reste côté serveur. Les invités ne déclenchent aucun enregistrement et reçoivent un bilan explicite sans message de panne. Les sessions expirées ou révoquées restent signalées comme telles pendant les manches suivantes, puis leur état est nettoyé à la déconnexion.
- Les relances écartent les anciens résultats asynchrones et conservent l'identité du pair. La durée de session n'est pas codée dans le jeu : elle appartient au singleton et à l'annuaire, compatibles avec la nouvelle durée de trois mois.

## Vérifications

Toutes les commandes suivantes ont terminé avec le code 0, sans `ERROR:` Godot, en utilisant des annuaires HTTP loopback, bases SQLite, comptes et profils utilisateur temporaires :

| Commande | Couverture |
| --- | --- |
| `python3 outils/essai_compte_reseau.py` | Vrais pairs WebSocket et HTTP ; menu réel et restauration en cours ; échec temporaire et invité explicite ; ticket révoqué pendant sa demande ; nom canonique ; ticket à usage unique et ticket invalide ; invité demandant un kart or ; annulation pendant l'échange d'identité ; arrivée Speedrun et victoire Bot or pour connecté/invité ; expiration serveur avant référence ; révocation après entrée ; confidentialité des données répliquées ; relance ; nettoyage au départ. |
| `python3 outils/essai_speedrun.py` | Cinq pistes, records connectés et fins de course invités, HUD invité clair, absence de mutation de classement par les invités, référence personnelle authentifiée, classement public avec `personnel: null`, déconnexion, relance et création privée. |
| `python3 outils/essai_speedrun.py --or` | Cinq défis Bot or, progression authentifiée complète, déblocage du kart or et deux clients WebSocket recevant les mêmes résultats. |
| `python3 outils/essai_redemarrage_speedrun.py` | Solo Speedrun, course ordinaire, bataille et réseau ; raccourci et menu de relance, pause, répétitions, remappage, références et rejet de bilans HTTP tardifs. |
| `python3 -m py_compile outils/compte_essai.py outils/essai_compte_reseau.py outils/essai_speedrun.py outils/essai_redemarrage_speedrun.py` | Syntaxe Python des outils ajoutés ou adaptés. |
| `git diff --check` limité aux fichiers de cette tâche | Espacement et intégrité des modifications. |

Le banc réseau utilise le vrai `menu._connecte` et de vrais transports locaux ; son petit sous-type de menu remplace uniquement le retour graphique et la révélation de la partie. L'expiration de session est avancée uniquement dans la base temporaire du banc. Le mode de capture graphique existant est conservé mais n'a pas été relancé dans cette tâche.

## Point remonté au coordinateur

Lors de la validation, `comptes.echanger_ticket` limitait les preuves à 32 par session sans route de libération au départ des pairs. Cette limite aurait bloqué les reconnexions d'une session de trois mois ; elle a été signalée puis supprimée côté annuaire pendant l'intégration. Le jeu nettoie toutes ses références privées au départ, sans ajouter de route hors contrat ; aucun conflit de contrat ne reste ouvert dans cette tâche.
